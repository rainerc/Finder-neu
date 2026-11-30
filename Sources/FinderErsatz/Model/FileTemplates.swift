import Foundation
import AppKit
import UniformTypeIdentifiers
import Observation

/// Eine Vorlage für „Neue Datei“: eine Datei oder ein ganzer Ordner im Vorlagenordner.
/// Der Name der Vorlage ist zugleich der Name der neuen Datei („Python-Skript.py“ → „Python-Skript.py“, „Python-Skript 2.py“ …).
/// Rechte, Inhalt und (bei Ordnern) alle enthaltenen Dateien werden beim Anlegen 1:1 übernommen.
struct FileTemplate: Identifiable, Hashable {
    let url: URL
    let isFolder: Bool
    var id: URL { url }
    var name: String { url.lastPathComponent }

    /// Reine Textdatei, die sich im eingebauten Editor bearbeiten lässt (bis 1 MB, gültiges UTF-8)
    var isEditableText: Bool {
        guard !isFolder else { return false }
        let values = try? url.resourceValues(forKeys: [.contentTypeKey, .fileSizeKey])
        if let size = values?.fileSize, size > 1_000_000 { return false }
        if let type = values?.contentType, type.conforms(to: .text) || type.conforms(to: .sourceCode) || type.conforms(to: .script) {
            return true
        }
        // Unbekannte Endungen (z. B. .env, Makefile): Text, wenn der Inhalt gültiges UTF-8 ohne Nullbytes ist
        guard let data = try? Data(contentsOf: url) else { return false }
        if data.isEmpty { return true }
        return !data.contains(0) && String(data: data, encoding: .utf8) != nil
    }
}

/// Verwaltet den Vorlagenordner (~/Library/Application Support/TwinFolders/Vorlagen).
/// Vorlagen sind gewöhnliche Dateien/Ordner – man kann sie auch im Finder oder in TwinFolders selbst bearbeiten.
@MainActor @Observable
final class TemplateStore {
    static let shared = TemplateStore()

    private(set) var templates: [FileTemplate] = []
    /// Name der Vorlage für ⌃⇧⌘N (sonst die erste .txt-Vorlage)
    var defaultTemplateName: String? {
        didSet { UserDefaults.standard.set(defaultTemplateName, forKey: "templates.default") }
    }
    /// Bevorzugter externer Editor (Pfad einer .app); nil = Standard-App des Dateityps
    var editorAppPath: String? {
        didSet { UserDefaults.standard.set(editorAppPath, forKey: "templates.editor") }
    }

    let folder: URL
    @ObservationIgnored private var watcher: DirectoryWatcher?

    private init() {
        // ActionLog zuerst: er verschiebt beim ersten Start „Application Support/Twinfold“ bzw. „…/Finder-Ersatz“ nach „…/TwinFolders“
        let base = ActionLog.shared.fileURL.deletingLastPathComponent()
        folder = base.appending(path: "Vorlagen", directoryHint: .isDirectory)
        defaultTemplateName = UserDefaults.standard.string(forKey: "templates.default")
        editorAppPath = UserDefaults.standard.string(forKey: "templates.editor")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        seedIfNeeded()
        reload()
        watcher = DirectoryWatcher(url: folder) {
            Task { @MainActor in TemplateStore.shared.reload() }
        }
    }

    func reload() {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isPackageKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys,
                                                                 options: [.skipsHiddenFiles])) ?? []
        let list = urls.map { url -> FileTemplate in
            let values = try? url.resourceValues(forKeys: Set(keys))
            let isFolder = (values?.isDirectory ?? false) && !(values?.isPackage ?? false)
            return FileTemplate(url: url, isFolder: isFolder)
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        if list != templates { templates = list }
    }

    var defaultTemplate: FileTemplate? {
        templates.first { $0.name == defaultTemplateName }
            ?? templates.first { !$0.isFolder && $0.url.pathExtension == "txt" }
            ?? templates.first
    }

    // MARK: Vorlagen anlegen und ändern

    @discardableResult
    func newTextTemplate() throws -> FileTemplate {
        let url = FileService.uniqueURL(for: String(localized: "Neue Vorlage.txt"), in: folder)
        guard FileManager.default.createFile(atPath: url.path, contents: Data(), attributes: [.posixPermissions: 0o644]) else {
            throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: url.path])
        }
        reload()
        return FileTemplate(url: url, isFolder: false)
    }

    @discardableResult
    func newFolderTemplate() throws -> FileTemplate {
        let url = FileService.uniqueURL(for: String(localized: "Neue Ordnervorlage"), in: folder)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        reload()
        return FileTemplate(url: url, isFolder: true)
    }

    /// Dateien oder Ordner als Vorlagen übernehmen (Kopie, das Original bleibt unverändert)
    @discardableResult
    func importItems(_ urls: [URL]) throws -> [FileTemplate] {
        var added: [URL] = []
        for url in urls {
            let target = FileService.uniqueURL(for: url.lastPathComponent, in: folder)
            try FileManager.default.copyItem(at: url, to: target)
            added.append(target)
        }
        reload()
        return templates.filter { added.map(\.normalizedFileURL).contains($0.url.normalizedFileURL) }
    }

    @discardableResult
    func rename(_ template: FileTemplate, to newName: String) throws -> FileTemplate {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !name.contains("/"), name != template.name else { return template }
        let target = folder.appending(path: name)
        try FileManager.default.moveItem(at: template.url, to: target)
        if defaultTemplateName == template.name { defaultTemplateName = name }
        reload()
        return FileTemplate(url: target, isFolder: template.isFolder)
    }

    @discardableResult
    func duplicate(_ template: FileTemplate) throws -> FileTemplate {
        let target = FileService.uniqueURL(for: template.name, in: folder)
        try FileManager.default.copyItem(at: template.url, to: target)
        reload()
        return FileTemplate(url: target, isFolder: template.isFolder)
    }

    func delete(_ template: FileTemplate) throws {
        try FileManager.default.trashItem(at: template.url, resultingItemURL: nil)
        if defaultTemplateName == template.name { defaultTemplateName = nil }
        reload()
    }

    // MARK: Externer Editor

    func openInEditor(_ url: URL) {
        if let path = editorAppPath, FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.open([url], withApplicationAt: URL(fileURLWithPath: path),
                                    configuration: NSWorkspace.OpenConfiguration())
        } else {
            NSWorkspace.shared.open(url)
        }
    }

    /// Fragt nach einer App, öffnet die Vorlage damit und merkt sie sich als bevorzugten Editor.
    func chooseEditorAndOpen(_ url: URL?) {
        let panel = NSOpenPanel()
        panel.title = String(localized: "Editor für Vorlagen wählen")
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let app = panel.url else { return }
        editorAppPath = app.path
        if let url { openInEditor(url) }
    }

    var openInEditorTitle: String {
        if let editorName { return String(localized: "In \(editorName) öffnen") }
        return String(localized: "Im Editor öffnen")
    }

    var editorName: String? {
        guard let path = editorAppPath else { return nil }
        return FileManager.default.displayName(atPath: path).replacingOccurrences(of: ".app", with: "")
    }

    // MARK: Startvorlagen

    private func seedIfNeeded() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: "templates.seeded") else { return }
        defaults.set(true, forKey: "templates.seeded")
        let existing = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        guard existing.filter({ !$0.hasPrefix(".") }).isEmpty else { return }
        var seeds: [(name: String, contents: String, mode: Int)] = NewFileType.allCases.map {
            (name: $0.fileName, contents: String(decoding: $0.contents, as: UTF8.self), mode: 0o644)
        }
        seeds.append((String(localized: "Python-Skript.py"), "#!/usr/bin/env python3\n\n", 0o755))
        seeds.append((String(localized: "Shell-Skript.sh"), "#!/bin/zsh\n\n", 0o755))
        for seed in seeds {
            let url = folder.appending(path: seed.name)
            _ = FileManager.default.createFile(atPath: url.path, contents: Data(seed.contents.utf8),
                                           attributes: [.posixPermissions: seed.mode])
        }
    }
}

// MARK: Rechte (POSIX)

/// Rechte als 9 Bits (rwx für Besitzer, Gruppe, Andere) mit Darstellung wie bei `ls -l`
enum PosixPermissions {
    static func read(_ url: URL) -> Int {
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        return ((attributes?[.posixPermissions] as? NSNumber)?.intValue ?? 0o644) & 0o777
    }

    static func write(_ mode: Int, to url: URL) throws {
        try FileManager.default.setAttributes([.posixPermissions: mode & 0o777], ofItemAtPath: url.path)
    }

    /// „rwxr-xr-x“, mit vorangestelltem „d“ bzw. „-“ wie bei `ls -l`
    static func lsString(_ mode: Int, isDirectory: Bool) -> String {
        let letters: [Character] = ["r", "w", "x"]
        var result = isDirectory ? "d" : "-"
        for bit in 0..<9 {
            result.append(mode & (0o400 >> bit) != 0 ? letters[bit % 3] : "-")
        }
        return result
    }

    static func octal(_ mode: Int) -> String { String(mode & 0o777, radix: 8) }

    struct Preset: Identifiable {
        let mode: Int
        let title: String
        var id: Int { mode }
    }

    static let presets: [Preset] = [
        Preset(mode: 0o644, title: String(localized: "Normal – alle lesen, ich schreibe (644)")),
        Preset(mode: 0o755, title: String(localized: "Ausführbar – Skripte, Programme (755)")),
        Preset(mode: 0o600, title: String(localized: "Privat – nur ich (600)")),
        Preset(mode: 0o700, title: String(localized: "Privat ausführbar – nur ich (700)")),
        Preset(mode: 0o664, title: String(localized: "Gruppe schreibt mit (664)")),
        Preset(mode: 0o775, title: String(localized: "Gruppe schreibt mit, ausführbar (775)")),
        Preset(mode: 0o444, title: String(localized: "Nur lesen (444)")),
    ]
}
