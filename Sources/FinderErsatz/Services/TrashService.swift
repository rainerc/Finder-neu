import Foundation
import Observation

/// Papierkorb in der App (Path Finder P4): Orte der Papierkörbe, ursprünglicher Ort für „Zurücklegen“, Entleeren.
enum TrashService {
    /// Papierkorb des Benutzers (~/.Trash)
    static let userTrash: URL = {
        // In der Sandbox zeigt `.trashDirectory` in den Container – dort den echten ~/.Trash nehmen
        if Distribution.isSandboxed { return UserHome.folder(".Trash") }
        let url = (try? FileManager.default.url(for: .trashDirectory, in: .userDomainMask, appropriateFor: nil, create: false))
            ?? UserHome.folder(".Trash")
        return url.normalizedFileURL
    }()

    /// Alle vorhandenen Papierkörbe: Benutzer + je Volume `/Volumes/X/.Trashes/<uid>`
    static var allTrashes: [URL] {
        var result = [userTrash]
        let volumes = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: nil,
                                                            options: [.skipHiddenVolumes]) ?? []
        for volume in volumes where volume.path != "/" {
            let trash = volume.appending(path: ".Trashes/\(getuid())").normalizedFileURL
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: trash.path, isDirectory: &isDir), isDir.boolValue {
                result.append(trash)
            }
        }
        return result
    }

    /// Ist der Ordner selbst ein Papierkorb?
    static func isTrash(_ url: URL) -> Bool {
        let url = url.normalizedFileURL
        if url == userTrash { return true }
        let path = url.path
        return path.hasPrefix("/Volumes/") && url.deletingLastPathComponent().lastPathComponent == ".Trashes"
            && url.lastPathComponent == "\(getuid())"
    }

    /// Liegt das Objekt (irgendwo) in einem Papierkorb?
    static func isInsideTrash(_ url: URL) -> Bool {
        var current = url.normalizedFileURL
        while current.path != "/" {
            if isTrash(current) { return true }
            current = current.deletingLastPathComponent().normalizedFileURL
        }
        return false
    }

    // MARK: Ursprünglicher Ort

    private static let originsKey = "trashOrigins"

    /// Merkt sich, woher ein Objekt stammt, das TwinFolders in den Papierkorb gelegt hat.
    static func recordOrigin(original: URL, inTrash: URL) {
        var origins = UserDefaults.standard.dictionary(forKey: originsKey) as? [String: String] ?? [:]
        origins[inTrash.normalizedFileURL.path] = original.normalizedFileURL.path
        // Einträge für Objekte, die nicht mehr im Papierkorb liegen, entfernen
        if origins.count > 200 {
            origins = origins.filter { FileManager.default.fileExists(atPath: $0.key) }
        }
        UserDefaults.standard.set(origins, forKey: originsKey)
    }

    static func forgetOrigin(of inTrash: URL) {
        var origins = UserDefaults.standard.dictionary(forKey: originsKey) as? [String: String] ?? [:]
        origins.removeValue(forKey: inTrash.normalizedFileURL.path)
        UserDefaults.standard.set(origins, forKey: originsKey)
    }

    static func forgetAllOrigins() {
        UserDefaults.standard.removeObject(forKey: originsKey)
    }

    /// Ursprünglicher Ort (voller Pfad inkl. Name) eines Objekts im Papierkorb – aus eigenen Aufzeichnungen,
    /// sonst aus der .DS_Store des Papierkorbs (dort trägt der Finder „ptbL“/„ptbN“ ein).
    static func originalLocation(of item: URL) -> URL? {
        let item = item.normalizedFileURL
        let origins = UserDefaults.standard.dictionary(forKey: originsKey) as? [String: String] ?? [:]
        if let path = origins[item.path] { return URL(filePath: path).normalizedFileURL }

        let folder = item.deletingLastPathComponent()
        let info = DSStoreReader.putBackInfo(in: folder)
        guard let entry = info[item.lastPathComponent], let location = entry.location else { return nil }
        let name = entry.name ?? item.lastPathComponent
        let relative = location.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        // ptbL ist relativ zum Volume: zuerst ab „/“ (Startvolume, auch über Firmlinks), dann ab dem Volume des Objekts
        var candidates = [URL(filePath: "/" + relative)]
        if let volume = (try? item.resourceValues(forKeys: [.volumeURLKey]))?.volume {
            candidates.append(volume.appending(path: relative))
        }
        if item.path.hasPrefix("/Volumes/") {
            let parts = item.path.split(separator: "/")
            if parts.count >= 2 { candidates.append(URL(filePath: "/Volumes/\(parts[1])").appending(path: relative)) }
        }
        let parent = candidates.first { FileManager.default.fileExists(atPath: $0.path) } ?? candidates.last ?? candidates[0]
        return parent.appending(path: name).normalizedFileURL
    }

    // MARK: Inhalt, Größe

    /// Objekte in allen Papierkörben (ohne .DS_Store)
    static func allItems() -> [URL] {
        allTrashes.flatMap { trash in
            ((try? FileManager.default.contentsOfDirectory(at: trash, includingPropertiesForKeys: nil)) ?? [])
                .filter { $0.lastPathComponent != ".DS_Store" }
        }
    }

    /// Anzahl der Objekte im Benutzer-Papierkorb (für das Symbol in der Seitenleiste)
    static func userTrashCount() -> Int {
        ((try? FileManager.default.contentsOfDirectory(atPath: userTrash.path)) ?? [])
            .filter { $0 != ".DS_Store" }.count
    }

    /// Endgültig löschen – gesperrte Objekte (uchg) werden vorher entsperrt.
    static func removePermanently(_ url: URL) throws {
        let fm = FileManager.default
        do {
            try fm.removeItem(at: url)
        } catch {
            // Gesperrte Dateien/Ordner entsperren und noch einmal versuchen
            if let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: nil, options: [], errorHandler: { _, _ in true }) {
                for case let child as URL in enumerator {
                    try? fm.setAttributes([.immutable: false], ofItemAtPath: child.path)
                    try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: child.path)
                }
            }
            try? fm.setAttributes([.immutable: false], ofItemAtPath: url.path)
            if fm.fileExists(atPath: url.path) { try fm.removeItem(at: url) }
        }
    }
}

/// Beobachtet den Papierkorb des Benutzers (volles/leeres Symbol in der Seitenleiste).
@MainActor
@Observable
final class TrashMonitor {
    static let shared = TrashMonitor()
    private(set) var count = 0
    @ObservationIgnored private var watcher: DirectoryWatcher?

    private init() {
        refresh()
        watcher = DirectoryWatcher(url: TrashService.userTrash) {
            Task { @MainActor in TrashMonitor.shared.refresh() }
        }
    }

    func refresh() {
        let value = TrashService.userTrashCount()
        if value != count { count = value }
    }
}

/// Liest die vom Finder in `.DS_Store` gespeicherten „Zurücklegen“-Angaben (ptbL = Ordner, ptbN = Name).
/// Format: Buddy-Allocator mit B-Baum („Bud1“/„DSDB“), alle Zahlen big-endian.
enum DSStoreReader {
    struct PutBack { var location: String?; var name: String? }

    private struct Cache: @unchecked Sendable {
        var entries: [String: (modified: Date, info: [String: PutBack])] = [:]
    }
    nonisolated(unsafe) private static var cache = Cache()
    private static let lock = NSLock()

    static func putBackInfo(in folder: URL) -> [String: PutBack] {
        let file = folder.appending(path: ".DS_Store")
        let modified = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
        lock.lock()
        if let cached = cache.entries[file.path], cached.modified == modified {
            lock.unlock()
            return cached.info
        }
        lock.unlock()
        guard let data = try? Data(contentsOf: file) else { return [:] }
        let info = parse([UInt8](data))
        lock.lock()
        cache.entries[file.path] = (modified, info)
        lock.unlock()
        return info
    }

    static func parse(_ bytes: [UInt8]) -> [String: PutBack] {
        var parser = Parser(bytes: bytes)
        return (try? parser.run()) ?? [:]
    }

    private struct ParseError: Error {}

    private struct Parser {
        let bytes: [UInt8]
        var addresses: [UInt32] = []
        var result: [String: PutBack] = [:]
        var visited = Set<UInt32>()

        init(bytes: [UInt8]) { self.bytes = bytes }

        func u8(_ p: Int) throws -> UInt8 {
            guard p >= 0, p < bytes.count else { throw ParseError() }
            return bytes[p]
        }

        func u32(_ p: Int) throws -> UInt32 {
            guard p >= 0, p + 4 <= bytes.count else { throw ParseError() }
            return UInt32(bytes[p]) << 24 | UInt32(bytes[p + 1]) << 16 | UInt32(bytes[p + 2]) << 8 | UInt32(bytes[p + 3])
        }

        func ascii(_ p: Int, _ length: Int) throws -> String {
            guard p >= 0, p + length <= bytes.count else { throw ParseError() }
            return String(decoding: bytes[p..<(p + length)], as: UTF8.self)
        }

        func utf16(_ p: Int, chars: Int) throws -> String {
            guard p >= 0, chars >= 0, p + chars * 2 <= bytes.count else { throw ParseError() }
            var units: [UInt16] = []
            units.reserveCapacity(chars)
            for i in 0..<chars { units.append(UInt16(bytes[p + 2 * i]) << 8 | UInt16(bytes[p + 2 * i + 1])) }
            return String(decoding: units, as: UTF16.self)
        }

        /// Position eines Blocks in der Datei (Adressen zählen ab Byte 4)
        func blockPosition(_ number: UInt32) throws -> Int {
            guard Int(number) < addresses.count else { throw ParseError() }
            return Int(addresses[Int(number)] & ~UInt32(0x1f)) + 4
        }

        mutating func run() throws -> [String: PutBack] {
            guard bytes.count > 36, try ascii(4, 4) == "Bud1" else { throw ParseError() }
            let root = Int(try u32(8)) + 4
            let count = Int(try u32(root))
            guard count < 1_000_000 else { throw ParseError() }
            var p = root + 8
            for i in 0..<count { addresses.append(try u32(p + 4 * i)) }
            p += ((count + 255) / 256) * 256 * 4
            let directories = Int(try u32(p))
            p += 4
            var dsdb: UInt32?
            for _ in 0..<min(directories, 64) {
                let length = Int(try u8(p))
                let name = try ascii(p + 1, length)
                let block = try u32(p + 1 + length)
                p += 1 + length + 4
                if name == "DSDB" { dsdb = block }
            }
            guard let dsdb else { throw ParseError() }
            let master = try blockPosition(dsdb)
            try readNode(try u32(master), depth: 0)
            return result
        }

        mutating func readNode(_ number: UInt32, depth: Int) throws {
            guard depth < 32, visited.insert(number).inserted else { throw ParseError() }
            let start = try blockPosition(number)
            let rightmost = try u32(start)
            let count = Int(try u32(start + 4))
            guard count < 100_000 else { throw ParseError() }
            var p = start + 8
            for _ in 0..<count {
                if rightmost != 0 {
                    try readNode(try u32(p), depth: depth + 1)
                    p += 4
                }
                p = try readRecord(at: p)
            }
            if rightmost != 0 { try readNode(rightmost, depth: depth + 1) }
        }

        /// Liest einen Eintrag und liefert die Position dahinter.
        mutating func readRecord(at start: Int) throws -> Int {
            var p = start
            let nameLength = Int(try u32(p))
            p += 4
            let name = try utf16(p, chars: nameLength)
            p += nameLength * 2
            let code = try ascii(p, 4)
            let type = try ascii(p + 4, 4)
            p += 8
            switch type {
            case "bool": p += 1
            case "long", "shor", "type": p += 4
            case "comp", "dutc": p += 8
            case "blob": p += 4 + Int(try u32(p))
            case "ustr":
                let chars = Int(try u32(p))
                let value = try utf16(p + 4, chars: chars)
                p += 4 + chars * 2
                if code == "ptbL" { result[name, default: PutBack()].location = value }
                if code == "ptbN" { result[name, default: PutBack()].name = value }
            default:
                throw ParseError()
            }
            return p
        }
    }
}
