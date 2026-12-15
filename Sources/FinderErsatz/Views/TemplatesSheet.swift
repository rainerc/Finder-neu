import SwiftUI
import AppKit
import UniformTypeIdentifiers
import Combine

/// Vorlagen für „Neue Datei“ verwalten: links die Vorlagen, rechts Editor (Text), Vorschau (andere Dateien)
/// oder Inhalt (Ordnervorlagen) und darunter die Rechte (POSIX) der Vorlage bzw. eines Objekts darin.
struct TemplatesSheet: View {
    @Environment(BrowserState.self) private var browser
    @Environment(\.dismiss) private var dismiss
    @State private var store = TemplateStore.shared
    @State private var selection: URL?
    @State private var errorText: String?

    private var selected: FileTemplate? { store.templates.first { $0.url == selection } }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                sidebar.frame(width: 240)
                Divider()
                detail.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Divider()
            HStack {
                Text("Neue Dateien übernehmen Inhalt und Rechte der Vorlage, Ordnervorlagen auch alle enthaltenen Dateien.")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Fertig") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            .padding(10)
        }
        .frame(minWidth: 820, idealWidth: 900, minHeight: 540, idealHeight: 620)
        .onAppear {
            store.reload()
            if selection == nil { selection = store.templates.first?.url }
        }
        .alert("Vorlagen", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
            Button("OK") { errorText = nil }
        } message: {
            Text(verbatim: errorText ?? "")
        }
    }

    // MARK: Liste

    private var sidebar: some View {
        VStack(spacing: 0) {
            List(selection: $selection) {
                ForEach(store.templates) { template in
                    HStack(spacing: 6) {
                        Image(nsImage: IconCache.icon(for: template.url))
                            .resizable().frame(width: 18, height: 18)
                        Text(verbatim: template.name).lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 4)
                        if template.url == store.defaultTemplate?.url {
                            Image(systemName: "star.fill").font(.caption).foregroundStyle(.yellow)
                                .help("Standardvorlage für ⌃⇧⌘N")
                        }
                    }
                    .tag(template.url)
                    .contextMenu { templateMenu(template) }
                }
            }
            .dropDestination(for: URL.self) { urls, _ in
                importItems(urls)
                return true
            }
            Divider()
            HStack(spacing: 6) {
                Menu {
                    Button("Neue Textvorlage") { perform { try store.newTextTemplate() } }
                    Button("Neue Ordnervorlage") { perform { try store.newFolderTemplate() } }
                    Divider()
                    Button("Dateien oder Ordner übernehmen …") { importWithPanel() }
                    Button("Auswahl im aktiven Fenster übernehmen") {
                        importItems(browser.activePane.selectedItems.map(\.url))
                    }
                    .disabled(browser.activePane.selectedItems.isEmpty)
                } label: {
                    Image(systemName: "plus")
                }
                .menuStyle(.button).buttonStyle(.borderless).menuIndicator(.hidden).fixedSize()
                .help("Vorlage hinzufügen – oder Dateien und Ordner in die Liste ziehen")
                Button {
                    if let selected { delete(selected) }
                } label: {
                    Image(systemName: "minus")
                }
                .buttonStyle(.borderless)
                .disabled(selected == nil)
                .help("Vorlage in den Papierkorb legen")
                Spacer()
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([store.folder])
                } label: {
                    Image(systemName: "folder")
                }
                .buttonStyle(.borderless)
                .help("Vorlagenordner im Finder zeigen")
            }
            .padding(6)
        }
    }

    @ViewBuilder
    private func templateMenu(_ template: FileTemplate) -> some View {
        Button("Im aktiven Fenster anlegen") { createHere(template) }
        Divider()
        Button(store.openInEditorTitle) {
            store.openInEditor(template.url)
        }
        Button("Öffnen mit …") { store.chooseEditorAndOpen(template.url) }
        Button("Im Finder zeigen") { NSWorkspace.shared.activateFileViewerSelecting([template.url]) }
        Divider()
        Button("Als Standardvorlage (⌃⇧⌘N)") { store.defaultTemplateName = template.name }
        Button("Duplizieren") { perform { try store.duplicate(template) } }
        Button("In den Papierkorb", role: .destructive) { delete(template) }
    }

    // MARK: Rechte Seite

    @ViewBuilder
    private var detail: some View {
        if let template = selected {
            TemplateDetail(template: template, store: store, selection: $selection,
                           onCreate: { createHere(template) },
                           onError: { errorText = $0 })
                .id(template.url)
        } else {
            ContentUnavailableView {
                Label("Keine Vorlage ausgewählt", systemImage: "doc.badge.plus")
            } description: {
                Text("Lege mit + eine Vorlage an oder ziehe Dateien und Ordner in die Liste.")
            }
        }
    }

    // MARK: Aktionen

    private func perform(_ action: () throws -> FileTemplate) {
        do { selection = try action().url } catch { errorText = error.localizedDescription }
    }

    private func importItems(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        do {
            let added = try store.importItems(urls)
            if let first = added.first { selection = first.url }
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func importWithPanel() {
        let panel = NSOpenPanel()
        panel.title = String(localized: "Als Vorlagen übernehmen")
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.directoryURL = browser.activePane.currentURL
        guard panel.runModal() == .OK else { return }
        importItems(panel.urls)
    }

    private func delete(_ template: FileTemplate) {
        let index = store.templates.firstIndex(of: template)
        do {
            try store.delete(template)
            let remaining = store.templates
            if let index, !remaining.isEmpty {
                selection = remaining[min(index, remaining.count - 1)].url
            } else {
                selection = nil
            }
        } catch {
            errorText = error.localizedDescription
        }
    }

    /// Schließt den Dialog und legt dann die Datei an. Verzögert, weil danach das Umbenennen-Fenster
    /// erscheint – SwiftUI verwirft ein Sheet, solange das vorige noch schließt.
    private func createHere(_ template: FileTemplate) {
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            browser.newFile(from: template)
        }
    }
}

// MARK: - Detail einer Vorlage

private struct TemplateDetail: View {
    let template: FileTemplate
    let store: TemplateStore
    @Binding var selection: URL?
    let onCreate: () -> Void
    let onError: (String) -> Void

    @State private var name = ""
    @State private var isText = false
    @State private var text = ""
    @State private var savedText = ""
    /// Ziel der Rechte-Bearbeitung: die Vorlage selbst oder (bei Ordnern) ein Objekt darin
    @State private var permissionTarget: URL?
    @State private var folderItems: [FolderItem] = []

    struct FolderItem: Identifiable, Hashable {
        let url: URL
        let relativePath: String
        let isDirectory: Bool
        let mode: Int
        var id: URL { url }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            let target = permissionTarget ?? template.url
            PermissionEditor(url: target, isDirectory: isDirectory(target), onError: onError) {
                loadFolderItems()
            }
        }
        .padding(12)
        .onAppear {
            name = template.name
            isText = template.isEditableText
            loadText()
            loadFolderItems()
        }
        .onDisappear { saveText() }
        .task(id: text) {
            // Automatisch sichern, kurz nachdem das Tippen aufhört
            guard text != savedText else { return }
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            saveText()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            // Im externen Editor geändert? Dann neu einlesen (nur wenn hier nichts ungesichert ist)
            if text == savedText { loadText() }
            loadFolderItems()
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(nsImage: IconCache.icon(for: template.url)).resizable().frame(width: 32, height: 32)
            TextField("Name", text: $name)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
                .onSubmit(rename)
                .help("Name der Vorlage = Name der neuen Datei (mit Endung)")
            Button("Umbenennen", action: rename).disabled(name == template.name || name.isEmpty)
            Spacer(minLength: 8)
            Button {
                store.openInEditor(template.url)
            } label: {
                Label(store.openInEditorTitle,
                      systemImage: "square.and.pencil")
            }
            Menu {
                Button("Editor wählen …") { store.chooseEditorAndOpen(nil) }
                if store.editorAppPath != nil {
                    Button("Standard-App des Dateityps verwenden") { store.editorAppPath = nil }
                }
                Divider()
                Button("Im Finder zeigen") { NSWorkspace.shared.activateFileViewerSelecting([template.url]) }
                Button("Als Standardvorlage (⌃⇧⌘N)") { store.defaultTemplateName = template.name }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.button).buttonStyle(.borderless).menuIndicator(.hidden).fixedSize()
            Button("Im aktiven Fenster anlegen", action: onCreate)
                .buttonStyle(.borderedProminent)
        }
    }

    @ViewBuilder
    private var content: some View {
        if template.isFolder {
            folderContent
        } else if isText {
            VStack(alignment: .leading, spacing: 4) {
                TextEditor(text: $text)
                    .font(.system(.body, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .padding(4)
                    .background(Color(nsColor: .textBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(.separator))
                Text(text == savedText ? String(localized: "Gesichert") : String(localized: "Wird gesichert …"))
                    .font(.caption).foregroundStyle(.secondary)
            }
        } else {
            VStack(spacing: 6) {
                QuickLookPreview(url: template.url)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                Text("Keine reine Textdatei – zum Bearbeiten im Editor öffnen.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var folderContent: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Inhalt der Ordnervorlage").font(.headline)
                Spacer()
                Button("Dateien hinzufügen …", action: addFilesToFolder)
                Button("Neue Textdatei") { newTextFileInFolder() }
                Button("Im Finder öffnen") { NSWorkspace.shared.open(template.url) }
            }
            if folderItems.isEmpty {
                ContentUnavailableView {
                    Label("Ordner ist leer", systemImage: "folder")
                } description: {
                    Text("Füge Dateien hinzu oder ziehe sie hierher. Beim Anlegen wird der ganze Ordner kopiert.")
                }
            } else {
                List(selection: $permissionTarget) {
                    ForEach(folderItems) { item in
                        HStack(spacing: 6) {
                            Image(nsImage: IconCache.icon(for: item.url)).resizable().frame(width: 16, height: 16)
                            Text(verbatim: item.relativePath).lineLimit(1).truncationMode(.middle)
                            Spacer()
                            Text(verbatim: PosixPermissions.lsString(item.mode, isDirectory: item.isDirectory))
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        .tag(item.url)
                    }
                }
                .contextMenu(forSelectionType: URL.self) { urls in
                    if let url = urls.first {
                        Button(store.openInEditorTitle) { store.openInEditor(url) }
                        Button("Im Finder zeigen") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                        Button("In den Papierkorb", role: .destructive) {
                            try? FileManager.default.trashItem(at: url, resultingItemURL: nil)
                            if permissionTarget == url { permissionTarget = nil }
                            loadFolderItems()
                        }
                    }
                } primaryAction: { urls in
                    if let url = urls.first { store.openInEditor(url) }
                }
                Text("Objekt auswählen, um seine Rechte unten zu ändern. Ohne Auswahl gelten sie für den Ordner selbst. Doppelklick öffnet im Editor.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            copyIntoFolder(urls)
            return true
        }
    }

    // MARK: Laden und Sichern

    private func isDirectory(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
    }

    private func loadText() {
        guard isText, let data = try? Data(contentsOf: template.url) else { return }
        let content = String(decoding: data, as: UTF8.self)
        text = content
        savedText = content
    }

    private func saveText() {
        guard isText, text != savedText,
              FileManager.default.fileExists(atPath: template.url.path) else { return }
        do {
            // Nicht atomar schreiben: atomares Schreiben legt eine neue Datei an und verliert dabei die Rechte
            try Data(text.utf8).write(to: template.url)
            savedText = text
        } catch {
            onError(error.localizedDescription)
        }
    }

    private func loadFolderItems() {
        guard template.isFolder else { return }
        let root = template.url.standardizedFileURL.path
        var items: [FolderItem] = []
        let enumerator = FileManager.default.enumerator(at: template.url, includingPropertiesForKeys: [.isDirectoryKey],
                                                        options: [.skipsPackageDescendants])
        while let url = enumerator?.nextObject() as? URL {
            var relative = url.standardizedFileURL.path
            if relative.hasPrefix(root) { relative.removeFirst(root.count) }
            if relative.hasPrefix("/") { relative.removeFirst() }
            items.append(FolderItem(url: url, relativePath: relative, isDirectory: isDirectory(url),
                                    mode: PosixPermissions.read(url)))
            if items.count >= 2000 { break }
        }
        items.sort { $0.relativePath.localizedStandardCompare($1.relativePath) == .orderedAscending }
        if items != folderItems { folderItems = items }
    }

    private func rename() {
        saveText()
        do {
            let renamed = try store.rename(template, to: name)
            selection = renamed.url
        } catch {
            name = template.name
            onError(error.localizedDescription)
        }
    }

    /// Zielordner innerhalb der Ordnervorlage: ein ausgewählter Unterordner, sonst die Vorlage selbst
    private var insertionFolder: URL {
        if let target = permissionTarget, isDirectory(target) { return target }
        return template.url
    }

    private func copyIntoFolder(_ urls: [URL]) {
        for url in urls {
            let target = FileService.uniqueURL(for: url.lastPathComponent, in: insertionFolder)
            do { try FileManager.default.copyItem(at: url, to: target) } catch { onError(error.localizedDescription) }
        }
        loadFolderItems()
    }

    private func addFilesToFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        copyIntoFolder(panel.urls)
    }

    private func newTextFileInFolder() {
        let url = FileService.uniqueURL(for: String(localized: "Neue Datei.txt"), in: insertionFolder)
        _ = FileManager.default.createFile(atPath: url.path, contents: Data(), attributes: [.posixPermissions: 0o644])
        loadFolderItems()
        permissionTarget = url
        store.openInEditor(url)
    }
}

// MARK: - Rechte

/// Rechte einer Datei als Tabelle (Besitzer/Gruppe/Andere × Lesen/Schreiben/Ausführen) wie in `ls -l`,
/// mit Voreinstellungen. Änderungen werden sofort gespeichert.
struct PermissionEditor: View {
    let url: URL
    let isDirectory: Bool
    let onError: (String) -> Void
    var onChange: () -> Void = {}

    @State private var mode = 0o644
    private let rows: [LocalizedStringKey] = ["Besitzer", "Gruppe", "Alle anderen"]

    var body: some View {
        HStack(alignment: .top, spacing: 24) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Rechte").font(.headline)
                Text(verbatim: url.lastPathComponent)
                    .font(.caption).foregroundStyle(.secondary)
                    .lineLimit(1).truncationMode(.middle)
                Text(verbatim: PosixPermissions.lsString(mode, isDirectory: isDirectory) + "  " + PosixPermissions.octal(mode))
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                Menu("Voreinstellung") {
                    ForEach(PosixPermissions.presets) { preset in
                        Button(preset.title) { apply(preset.mode) }
                    }
                }
                .fixedSize()
            }
            .frame(width: 220, alignment: .leading)
            Grid(alignment: .center, horizontalSpacing: 18, verticalSpacing: 4) {
                GridRow {
                    Text("")
                    Text("Lesen").font(.caption)
                    Text("Schreiben").font(.caption)
                    Text("Ausführen").font(.caption)
                }
                ForEach(0..<3, id: \.self) { row in
                    GridRow {
                        Text(rows[row]).gridColumnAlignment(.leading)
                        ForEach(0..<3, id: \.self) { column in
                            Toggle("", isOn: bit(row * 3 + column))
                                .labelsHidden()
                                .toggleStyle(.checkbox)
                        }
                    }
                }
            }
            Spacer()
        }
        .onAppear { mode = PosixPermissions.read(url) }
        .onChange(of: url) { mode = PosixPermissions.read(url) }
    }

    private func bit(_ index: Int) -> Binding<Bool> {
        let mask = 0o400 >> index
        return Binding(get: { mode & mask != 0 },
                       set: { on in apply(on ? mode | mask : mode & ~mask) })
    }

    private func apply(_ newMode: Int) {
        do {
            try PosixPermissions.write(newMode, to: url)
            mode = newMode
            onChange()
        } catch {
            onError(error.localizedDescription)
        }
    }
}
