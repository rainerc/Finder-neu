import Foundation

/// Kapselt alle Zugriffe auf das Dateisystem.
enum FileService {
    static func contents(of directory: URL, includeHidden: Bool) throws -> [FileItem] {
        var options: FileManager.DirectoryEnumerationOptions = []
        if !includeHidden { options.insert(.skipsHiddenFiles) }
        let urls = try FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: FileItem.resourceKeys,
            options: options
        )
        return urls.compactMap(FileItem.init(url:))
    }

    /// Zweigansicht: alle Dateien aus dem Ordner und allen Unterordnern (ohne die Ordner selbst, Pakete als Datei).
    /// Läuft im Hintergrund; höchstens `limit` Objekte.
    static func branchContents(of directory: URL, includeHidden: Bool, limit: Int = 20_000) -> [FileItem] {
        var options: FileManager.DirectoryEnumerationOptions = [.skipsPackageDescendants]
        if !includeHidden { options.insert(.skipsHiddenFiles) }
        guard let enumerator = FileManager.default.enumerator(
            at: directory, includingPropertiesForKeys: FileItem.resourceKeys, options: options,
            errorHandler: { _, _ in true }
        ) else { return [] }
        var result: [FileItem] = []
        while let url = enumerator.nextObject() as? URL {
            if Task.isCancelled || result.count >= limit { break }
            guard let item = FileItem(url: url), !item.isBrowsableFolder else { continue }
            result.append(item)
        }
        return result
    }

    static func copy(_ source: URL, into directory: URL) throws {
        let target = uniqueURL(for: source.lastPathComponent, in: directory)
        try FileManager.default.copyItem(at: source, to: target)
    }

    static func move(_ source: URL, into directory: URL) throws {
        let target = uniqueURL(for: source.lastPathComponent, in: directory)
        try FileManager.default.moveItem(at: source, to: target)
    }

    /// Legt in den Papierkorb und liefert den neuen Ort (für „Widerrufen“).
    @discardableResult
    static func trash(_ url: URL) throws -> URL? {
        var result: NSURL?
        try FileManager.default.trashItem(at: url, resultingItemURL: &result)
        // Für „Zurücklegen“ im Papierkorb der App merken, woher das Objekt kam
        if let inTrash = result as URL? { TrashService.recordOrigin(original: url, inTrash: inTrash) }
        return result as URL?
    }

    /// Ist der Fehler von `trash` darauf zurückzuführen, dass das Volume keinen Papierkorb hat
    /// (z. B. SMB-Freigabe einer Fritzbox)? Dann bietet die App sofortiges Löschen an.
    static func isNoTrashError(_ error: Error, for url: URL) -> Bool {
        let ns = error as NSError
        if ns.domain == NSCocoaErrorDomain, ns.code == NSFeatureUnsupportedError { return true }
        // Andere Fehlercodes je nach macOS-Version: auf Netzwerkvolumes ebenfalls so behandeln,
        // solange das Objekt noch da ist (sonst war es ein anderer Fehler, z. B. „nicht gefunden“).
        let isLocal = (try? url.resourceValues(forKeys: [.volumeIsLocalKey]).volumeIsLocal) ?? true
        return !isLocal && FileManager.default.fileExists(atPath: url.path)
    }

    /// Geschützte Objekte über den Finder in den Papierkorb legen. Der Finder fragt dabei selbst nach
    /// dem Administrator-Passwort und merkt sich den Ursprungsort für „Zurücklegen“.
    /// Nur direkte Version: Die Sandbox darf den Finder nicht steuern (siehe `BrowserState.offerFinderForProtected`).
    /// Rückgabe: Fehlermeldung oder nil; `cancelled` bei abgebrochener Passwortabfrage.
    static func trashViaFinder(_ urls: [URL]) -> (message: String?, cancelled: Bool) {
        guard !urls.isEmpty else { return (nil, false) }
        func quote(_ text: String) -> String {
            "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
        }
        let items = urls.map { "(POSIX file \(quote($0.path)) as alias)" }.joined(separator: ", ")
        let source = """
        set theItems to {\(items)}
        with timeout of 600 seconds
            tell application "Finder" to delete theItems
        end timeout
        """
        var error: NSDictionary?
        _ = NSAppleScript(source: source)?.executeAndReturnError(&error)
        guard let error else { return (nil, false) }
        if (error[NSAppleScript.errorNumber] as? Int) == -128 { return (nil, true) }
        return (error[NSAppleScript.errorMessage] as? String
                ?? String(localized: "Der Finder konnte die Objekte nicht in den Papierkorb legen."), false)
    }

    /// Wie der Finder: „Name Kopie.ext“, „Name Kopie 2.ext“ …
    static func duplicate(_ url: URL) throws -> URL {
        let ext = url.pathExtension
        let base = url.deletingPathExtension().lastPathComponent
        let copyBase = String(localized: "\(base) Kopie")
        let name = ext.isEmpty ? copyBase : "\(copyBase).\(ext)"
        let target = uniqueURL(for: name, in: url.deletingLastPathComponent())
        try FileManager.default.copyItem(at: url, to: target)
        return target
    }

    /// Finder-Alias („Name Alias“) im selben Ordner.
    static func makeAlias(_ url: URL) throws -> URL {
        let target = uniqueURL(for: "\(url.lastPathComponent) Alias", in: url.deletingLastPathComponent())
        let data = try url.bookmarkData(options: .suitableForBookmarkFile, includingResourceValuesForKeys: nil, relativeTo: nil)
        try URL.writeBookmarkData(data, to: target)
        return target
    }

    /// Finder-Tags setzen (ersetzt alle Tags der Datei).
    static func setTags(_ tags: [String], for url: URL) throws {
        try (url as NSURL).setResourceValue(tags, forKey: .tagNamesKey)
    }

    /// Fehlende Schreibrechte (auch OSStatus -5000 „Zugriff verweigert“, z. B. bei /Users)?
    static func isPermissionError(_ error: Error) -> Bool {
        let nsError = error as NSError
        if nsError.domain == NSOSStatusErrorDomain, nsError.code == -5000 { return true }
        if nsError.domain == NSCocoaErrorDomain, [NSFileWriteNoPermissionError, NSFileReadNoPermissionError].contains(nsError.code) {
            return true
        }
        let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? NSError
        if nsError.domain == NSPOSIXErrorDomain, [Int(EPERM), Int(EACCES)].contains(nsError.code) { return true }
        if let underlying { return isPermissionError(underlying) }
        return false
    }

    /// Eine App, die dem Benutzer selbst gehört: Scheitert das Löschen, fehlt TwinPanes die Erlaubnis
    /// „App-Verwaltung“ (Datenschutz & Sicherheit), kein Administrator-Passwort. Apps aus dem App Store
    /// gehören root, dort hilft die Erlaubnis nicht. Geschützte (gesperrte) Apps zählen nicht dazu.
    static func needsAppManagement(_ url: URL) -> Bool {
        guard url.pathExtension.lowercased() == "app" else { return false }
        var info = stat()
        guard lstat(url.path, &info) == 0, info.st_uid == getuid(),
              info.st_flags & UInt32(UF_IMMUTABLE | SF_IMMUTABLE) == 0 else { return false }
        return access(url.deletingLastPathComponent().path, W_OK) == 0
    }

    /// Farbnummern der Finder-Tags im gespeicherten Format „Name\nNummer“
    private static let tagColorNumbers: [FinderTag: Int] = [
        .gray: 1, .green: 2, .purple: 3, .blue: 4, .yellow: 5, .red: 6, .orange: 7,
    ]

    /// Schreibt Tags mit Administrator-Rechten (macOS fragt nach dem Passwort) direkt als erweitertes Attribut.
    /// Liefert eine Fehlermeldung oder nil.
    @MainActor
    static func setTagsAsAdministrator(_ changes: [(url: URL, tags: [String])]) -> String? {
        // Store-Version: Administrator-Rechte sind laut App-Store-Richtlinie 2.4.5(vi) nicht erlaubt
        guard !Distribution.isAppStore else {
            return String(localized: "Keine Berechtigung, die Tags zu ändern. Administrator-Rechte gibt es in der App-Store-Version nicht.")
        }
        func shellQuote(_ text: String) -> String { "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'" }
        var commands: [String] = []
        for change in changes {
            let path = shellQuote(change.url.path)
            if change.tags.isEmpty {
                commands.append("/usr/bin/xattr -d com.apple.metadata:_kMDItemUserTags \(path) 2>/dev/null; true")
                continue
            }
            let stored = change.tags.map { name -> String in
                let tag = FinderTag(rawValue: name) ?? FinderTag.allCases.first { $0.englishName == name }
                guard let tag, let number = tagColorNumbers[tag] else { return name }
                return "\(name)\n\(number)"
            }
            guard let data = try? PropertyListSerialization.data(fromPropertyList: stored, format: .binary, options: 0) else { continue }
            let hex = data.map { String(format: "%02x", $0) }.joined()
            commands.append("/usr/bin/xattr -wx com.apple.metadata:_kMDItemUserTags \(hex) \(path)")
        }
        guard !commands.isEmpty else { return nil }
        let shell = commands.joined(separator: " && ")
        let escaped = shell.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        var error: NSDictionary?
        _ = NSAppleScript(source: "do shell script \"\(escaped)\" with administrator privileges")?.executeAndReturnError(&error)
        guard let error else { return nil }
        // -128 = vom Benutzer abgebrochen
        if (error[NSAppleScript.errorNumber] as? Int) == -128 { return nil }
        return error[NSAppleScript.errorMessage] as? String ?? String(localized: "Tags konnten nicht gesetzt werden.")
    }

    /// Eigentümer/Gruppe per `chown` mit Administrator-Passwort setzen (Path Finder P5).
    /// Liefert eine Fehlermeldung oder nil bei Erfolg.
    @MainActor
    static func changeOwnerAsAdministrator(_ urls: [URL], owner: String?, group: String?, recursive: Bool) -> String? {
        // Store-Version: Administrator-Rechte sind laut App-Store-Richtlinie 2.4.5(vi) nicht erlaubt
        guard !Distribution.isAppStore else {
            return String(localized: "Eigentümer oder Gruppe lassen sich nur mit Administrator-Rechten ändern. Die gibt es in der App-Store-Version nicht – dafür die direkt geladene Version verwenden.")
        }
        func shellQuote(_ text: String) -> String { "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'" }
        guard owner != nil || group != nil, !urls.isEmpty else { return nil }
        let spec = (owner ?? "") + (group.map { ":" + $0 } ?? "")
        let paths = urls.map { shellQuote($0.path) }.joined(separator: " ")
        let shell = "/usr/sbin/chown \(recursive ? "-R " : "")\(shellQuote(spec)) \(paths)"
        let escaped = shell.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        var error: NSDictionary?
        _ = NSAppleScript(source: "do shell script \"\(escaped)\" with administrator privileges")?.executeAndReturnError(&error)
        guard let error else { return nil }
        if (error[NSAppleScript.errorNumber] as? Int) == -128 {
            return String(localized: "Eigentümer/Gruppe nicht geändert: Passwortabfrage abgebrochen.")
        }
        return error[NSAppleScript.errorMessage] as? String ?? String(localized: "Eigentümer/Gruppe ließen sich nicht ändern.")
    }

    @discardableResult
    static func createFolder(in directory: URL) throws -> URL {
        let url = uniqueURL(for: "Neuer Ordner", in: directory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        return url
    }

    /// Neue (meist leere) Datei mit eindeutigem Namen anlegen.
    static func createFile(_ type: NewFileType, in directory: URL) throws -> URL {
        let url = uniqueURL(for: type.fileName, in: directory)
        guard FileManager.default.createFile(atPath: url.path, contents: type.contents) else {
            throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: url.path])
        }
        return url
    }

    /// Neue Datei bzw. neuen Ordner als Kopie einer Vorlage anlegen. Rechte und Inhalt bleiben erhalten,
    /// Erstellungs- und Änderungsdatum werden (auch für alles in Ordnervorlagen) auf jetzt gesetzt.
    static func createFromTemplate(_ template: URL, in directory: URL) throws -> URL {
        let fm = FileManager.default
        let url = uniqueURL(for: template.lastPathComponent, in: directory)
        try fm.copyItem(at: template, to: url)
        let now = Date()
        var targets = [url]
        if let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: nil) {
            for case let inner as URL in enumerator { targets.append(inner) }
        }
        for target in targets {
            try? fm.setAttributes([.creationDate: now, .modificationDate: now], ofItemAtPath: target.path)
        }
        return url
    }

    static func rename(_ url: URL, to newName: String) throws -> URL {
        let target = url.deletingLastPathComponent().appending(path: newName)
        try FileManager.default.moveItem(at: url, to: target)
        return target
    }

    static func sameVolume(_ a: URL, _ b: URL) -> Bool {
        let key: Set<URLResourceKey> = [.volumeIdentifierKey]
        guard let va = try? a.resourceValues(forKeys: key).volumeIdentifier,
              let vb = try? b.resourceValues(forKeys: key).volumeIdentifier else { return false }
        return va.isEqual(vb)
    }

    /// Liefert „Name“, „Name 2“, „Name 3“ … – je nachdem, was im Ziel noch frei ist.
    static func uniqueURL(for name: String, in directory: URL) -> URL {
        let fm = FileManager.default
        var candidate = directory.appending(path: name)
        guard fm.fileExists(atPath: candidate.path) else { return candidate }
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        var counter = 2
        repeat {
            let newName = ext.isEmpty ? "\(base) \(counter)" : "\(base) \(counter).\(ext)"
            candidate = directory.appending(path: newName)
            counter += 1
        } while fm.fileExists(atPath: candidate.path)
        return candidate
    }
}

/// Dateitypen für „Neue Datei“ (Ablage-Menü, Kontextmenü)
enum NewFileType: String, CaseIterable, Identifiable {
    case text, markdown, rtf, html, csv, json, empty

    var id: String { rawValue }

    var title: String {
        switch self {
        case .text: String(localized: "Textdatei (.txt)")
        case .markdown: String(localized: "Markdown (.md)")
        case .rtf: String(localized: "RTF-Dokument (.rtf)")
        case .html: String(localized: "HTML-Datei (.html)")
        case .csv: String(localized: "CSV-Tabelle (.csv)")
        case .json: String(localized: "JSON-Datei (.json)")
        case .empty: String(localized: "Leere Datei ohne Endung")
        }
    }

    var fileName: String {
        switch self {
        case .text: String(localized: "Neue Textdatei.txt")
        case .markdown: String(localized: "Neue Datei.md")
        case .rtf: String(localized: "Neues Dokument.rtf")
        case .html: String(localized: "Neue Seite.html")
        case .csv: String(localized: "Neue Tabelle.csv")
        case .json: String(localized: "Neue Datei.json")
        case .empty: String(localized: "Neue Datei")
        }
    }

    /// Minimaler gültiger Inhalt (RTF/HTML/JSON öffnen sonst je nach App mit Fehler)
    var contents: Data {
        switch self {
        case .rtf: Data("{\\rtf1\\ansi\\deff0 }".utf8)
        case .html: Data("<!DOCTYPE html>\n<html lang=\"de\">\n<head><meta charset=\"utf-8\"><title></title></head>\n<body>\n</body>\n</html>\n".utf8)
        case .json: Data("{}\n".utf8)
        default: Data()
        }
    }
}
