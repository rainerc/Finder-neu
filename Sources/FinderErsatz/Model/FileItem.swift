import Foundation
import UniformTypeIdentifiers

struct FileItem: Identifiable, Hashable, Sendable {
    var id: URL { url }
    let url: URL
    let name: String
    let isDirectory: Bool
    let isPackage: Bool
    let isHidden: Bool
    /// Bei Ordnern 0, bis die Größe berechnet wurde (Einstellung „Ordnergrößen berechnen“).
    var size: Int64
    var folderSizeKnown = false
    /// Einrückung in der Liste, wenn das Objekt in einem aufgeklappten Ordner liegt (0 = oberste Ebene)
    var depth = 0
    /// Git-Status, wenn das Objekt in einem Git-Repository liegt (wird nach dem Laden ergänzt)
    var gitStatus: GitFileStatus?
    let modified: Date
    let kind: String
    let created: Date
    let accessed: Date
    let fileExtension: String
    let tags: String
    let tagList: [String]
    let permissions: String
    let owner: String
    /// Finder-Alias oder symbolischer Link
    let isAlias: Bool
    /// Bei einem Alias/Symlink auf einen Ordner: der aufgelöste Zielordner (sonst nil, auch bei defektem Alias)
    let linkedFolderURL: URL?

    /// Ordner, in die man hineinnavigiert (Pakete wie .app gelten als Datei).
    var isBrowsableFolder: Bool { isDirectory && !isPackage }

    /// Ordner, der beim Öffnen/Ablegen gemeint ist: der Ordner selbst oder das Ziel eines Alias/Symlinks.
    var folderTarget: URL? { isBrowsableFolder ? url : linkedFolderURL }
    var opensAsFolder: Bool { folderTarget != nil }

    /// Löst einen Finder-Alias oder Symlink auf, ohne Dialoge und ohne Volumes einzuhängen.
    /// Liefert nil, wenn das Original fehlt (defekter Alias).
    static func resolveAlias(_ url: URL) -> URL? {
        guard let target = try? URL(resolvingAliasFileAt: url, options: [.withoutUI, .withoutMounting]),
              FileManager.default.fileExists(atPath: target.path) else { return nil }
        return target.normalizedFileURL
    }

    /// Ziel eines Alias/Symlinks, wenn es ein Ordner ist, in den man hineinnavigiert (keine Pakete).
    static func resolvedFolder(ofAlias url: URL) -> URL? {
        guard let target = resolveAlias(url),
              let v = try? target.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey]),
              v.isDirectory == true, v.isPackage != true else { return nil }
        return target
    }

    static let resourceKeys: [URLResourceKey] = [
        .nameKey, .isDirectoryKey, .isPackageKey, .isHiddenKey,
        .fileSizeKey, .contentModificationDateKey, .localizedTypeDescriptionKey,
        .creationDateKey, .contentAccessDateKey, .tagNamesKey, .isAliasFileKey, .isSymbolicLinkKey,
    ]

    init?(url: URL) {
        guard let v = try? url.resourceValues(forKeys: Set(Self.resourceKeys)) else { return nil }
        self.url = url.normalizedFileURL
        self.name = v.name ?? url.lastPathComponent
        self.isDirectory = v.isDirectory ?? false
        self.isPackage = v.isPackage ?? false
        self.isHidden = v.isHidden ?? url.lastPathComponent.hasPrefix(".")
        self.size = Int64(v.fileSize ?? 0)
        self.modified = v.contentModificationDate ?? .distantPast
        self.kind = v.localizedTypeDescription ?? (isDirectory ? String(localized: "Ordner") : String(localized: "Dokument"))
        self.created = v.creationDate ?? .distantPast
        self.accessed = v.contentAccessDate ?? .distantPast
        self.fileExtension = (isDirectory && !isPackage) ? "" : url.pathExtension.lowercased()
        self.tagList = v.tagNames ?? []
        self.tags = tagList.joined(separator: ", ")
        let attributes = (try? FileManager.default.attributesOfItem(atPath: url.path)) ?? [:]
        let mode = (attributes[.posixPermissions] as? NSNumber)?.intValue ?? 0
        self.permissions = Self.permissionString(mode, isDirectory: isDirectory)
        self.owner = attributes[.ownerAccountName] as? String ?? ""
        // isAliasFile ist auch bei Symlinks gesetzt; aufgelöst wird nur bei Aliassen (billig, ohne Einhängen)
        self.isAlias = (v.isAliasFile ?? false) || (v.isSymbolicLink ?? false)
        self.linkedFolderURL = isAlias && !isDirectory ? Self.resolvedFolder(ofAlias: url) : nil
    }

    /// z. B. „drwxr-xr-x (755)“
    private static func permissionString(_ mode: Int, isDirectory: Bool) -> String {
        let symbols = ["r", "w", "x"]
        var text = isDirectory ? "d" : "-"
        for shift in stride(from: 8, through: 0, by: -1) {
            text += mode & (1 << shift) != 0 ? symbols[(8 - shift) % 3] : "-"
        }
        return "\(text) (\(String(mode & 0o777, radix: 8)))"
    }

    var sizeText: String {
        isDirectory && !folderSizeKnown ? "--" : size.formatted(.byteCount(style: .file))
    }
}

extension URL {
    /// Einheitliche Form ohne abschließenden Schrägstrich, damit Vergleiche/Auswahl zuverlässig sind.
    var normalizedFileURL: URL {
        URL(filePath: standardizedFileURL.path, directoryHint: .notDirectory)
    }
}

extension Array where Element == FileItem {
    /// Sortiert für die Anzeige: mit Einstellung „Ordner zuerst“ (Standard) Ordner vor Dateien,
    /// sonst Ordner und Dateien gemischt wie alle anderen Objekte
    func sortedForDisplay(using order: [KeyPathComparator<FileItem>]) -> [FileItem] {
        guard UserDefaults.standard.object(forKey: "foldersFirst") as? Bool ?? true else {
            return sorted(using: order)
        }
        return filter(\.isBrowsableFolder).sorted(using: order) + filter { !$0.isBrowsableFolder }.sorted(using: order)
    }
}
