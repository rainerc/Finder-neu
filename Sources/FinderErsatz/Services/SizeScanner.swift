import Foundation

/// Ein Objekt im Größen-Browser: Datei oder Ordner mit Gesamtgröße und (bei Ordnern) Kindern, größte zuerst.
/// Wird im Hintergrund aufgebaut und danach nur noch auf dem Main-Thread verändert.
final class SizeNode: Identifiable, @unchecked Sendable {
    let id = UUID()
    let url: URL
    let name: String
    let isDirectory: Bool
    let isPackage: Bool
    /// Sammeleintrag „N weitere Dateien“ (sehr volle Ordner werden gekürzt)
    let isAggregate: Bool
    var size: Int64
    /// Anzahl der Dateien darin (bei Dateien 1)
    var fileCount: Int
    var children: [SizeNode] = []
    weak var parent: SizeNode?

    init(url: URL, name: String, isDirectory: Bool, isPackage: Bool, isAggregate: Bool = false, size: Int64, fileCount: Int) {
        self.url = url
        self.name = name
        self.isDirectory = isDirectory
        self.isPackage = isPackage
        self.isAggregate = isAggregate
        self.size = size
        self.fileCount = fileCount
    }

    var canOpen: Bool { isDirectory && !children.isEmpty }

    /// Pfad von der Wurzel bis hierher
    var ancestry: [SizeNode] {
        var chain: [SizeNode] = [self]
        var node = parent
        while let current = node { chain.insert(current, at: 0); node = current.parent }
        return chain
    }

    /// Entfernt das Objekt (z. B. nach dem Löschen) und zieht Größe/Anzahl bei allen Ordnern darüber ab.
    func removeFromParent() {
        guard let parent else { return }
        parent.children.removeAll { $0 === self }
        var node: SizeNode? = parent
        while let current = node {
            current.size -= size
            current.fileCount -= fileCount
            node = current.parent
        }
        self.parent = nil
    }
}

/// Durchsucht einen Ordnerbaum und summiert die Größen (Path Finder: „Size Browser“).
enum SizeScanner {
    /// Fortschritt, wird vom Hintergrund geschrieben und von der Oberfläche gelesen.
    final class Progress: @unchecked Sendable {
        private let lock = NSLock()
        private var _files = 0
        private var _bytes: Int64 = 0
        private var _folder = ""
        private var _unreadable = 0

        var snapshot: (files: Int, bytes: Int64, folder: String, unreadable: Int) {
            lock.lock(); defer { lock.unlock() }
            return (_files, _bytes, _folder, _unreadable)
        }

        fileprivate func add(files: Int, bytes: Int64, folder: String) {
            lock.lock()
            _files += files
            _bytes += bytes
            _folder = folder
            lock.unlock()
        }

        fileprivate func unreadable() {
            lock.lock(); _unreadable += 1; lock.unlock()
        }
    }

    /// Dateien je Ordner, die einzeln aufgeführt werden; der Rest wird zusammengefasst.
    static let filesPerFolder = 150

    private static let keys: Set<URLResourceKey> = [
        .isDirectoryKey, .isSymbolicLinkKey, .isPackageKey, .isVolumeKey, .fileSizeKey, .totalFileSizeKey, .nameKey,
    ]

    /// Liefert nil, wenn abgebrochen wurde.
    static func scan(_ root: URL, progress: Progress) -> SizeNode? {
        let root = root.normalizedFileURL
        let values = try? root.resourceValues(forKeys: keys)
        let node = SizeNode(url: root, name: FileManager.default.displayName(atPath: root.path),
                            isDirectory: true, isPackage: values?.isPackage ?? false, size: 0, fileCount: 0)
        // Beim Startvolume nicht zusätzlich über /System/Volumes (Firmlinks) und /Volumes zählen
        let skip: Set<String> = root.path == "/" ? ["/System/Volumes", "/Volumes", "/dev", "/private/var/vm"] : []
        guard fill(node, progress: progress, skip: skip) else { return nil }
        return node
    }

    /// Füllt einen Ordner rekursiv. `false` = abgebrochen.
    private static func fill(_ folder: SizeNode, progress: Progress, skip: Set<String>) -> Bool {
        if Task.isCancelled { return false }
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: folder.url, includingPropertiesForKeys: Array(keys), options: []
        ) else {
            progress.unreadable()
            return true
        }
        var files: [SizeNode] = []
        var folders: [SizeNode] = []
        var directBytes: Int64 = 0
        for url in urls {
            guard let values = try? url.resourceValues(forKeys: keys) else { continue }
            let name = values.name ?? url.lastPathComponent
            if values.isDirectory == true, values.isSymbolicLink != true {
                // Eingehängte Volumes (Mountpoints) und ausgeschlossene Pfade überspringen
                if values.isVolume == true || skip.contains(url.path) { continue }
                let child = SizeNode(url: url.normalizedFileURL, name: name, isDirectory: true,
                                     isPackage: values.isPackage ?? false, size: 0, fileCount: 0)
                child.parent = folder
                guard fill(child, progress: progress, skip: skip) else { return false }
                folders.append(child)
            } else {
                let size = Int64(values.totalFileSize ?? values.fileSize ?? 0)
                directBytes += size
                files.append(SizeNode(url: url.normalizedFileURL, name: name, isDirectory: false,
                                      isPackage: false, size: size, fileCount: 1))
            }
        }
        progress.add(files: files.count, bytes: directBytes, folder: folder.url.path)

        files.sort { $0.size > $1.size }
        if files.count > filesPerFolder {
            let rest = files[filesPerFolder...]
            let aggregate = SizeNode(url: folder.url, name: String(localized: "\(rest.count) weitere Dateien"),
                                     isDirectory: false, isPackage: false, isAggregate: true,
                                     size: rest.reduce(0) { $0 + $1.size }, fileCount: rest.count)
            files = Array(files[..<filesPerFolder]) + [aggregate]
        }
        for file in files { file.parent = folder }
        folder.children = (folders + files).sorted { $0.size > $1.size }
        folder.size = folder.children.reduce(0) { $0 + $1.size }
        folder.fileCount = folder.children.reduce(0) { $0 + $1.fileCount }
        return true
    }
}
