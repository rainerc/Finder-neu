import Foundation

/// Benutzer und Gruppen des Macs (für „Eigentümer/Gruppe ändern“, Path Finder P5)
enum Accounts {
    struct Entry: Hashable, Identifiable {
        var name: String
        var number: UInt32
        var id: String { name }
        /// Systemkonten wie „_www“, „daemon“, „nobody“ (root, staff, admin, wheel bleiben sichtbar)
        var isSystem: Bool {
            if ["root", "staff", "admin", "wheel", "everyone"].contains(name) { return false }
            return name.hasPrefix("_") || number < 500
        }
    }

    static func users() -> [Entry] {
        var result: [Entry] = []
        var seen = Set<String>()
        setpwent()
        while let entry = getpwent() {
            let name = String(cString: entry.pointee.pw_name)
            if seen.insert(name).inserted { result.append(Entry(name: name, number: entry.pointee.pw_uid)) }
        }
        endpwent()
        return result.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    static func groups() -> [Entry] {
        var result: [Entry] = []
        var seen = Set<String>()
        setgrent()
        while let entry = getgrent() {
            let name = String(cString: entry.pointee.gr_name)
            if seen.insert(name).inserted { result.append(Entry(name: name, number: entry.pointee.gr_gid)) }
        }
        endgrent()
        return result.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
