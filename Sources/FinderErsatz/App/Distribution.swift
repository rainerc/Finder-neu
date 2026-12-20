import AppKit
import Observation
import os

/// Welche Ausgabe läuft: die direkt verteilte Vollversion (Developer ID) oder die Mac-App-Store-Version.
/// Die Store-Version wird vom Xcode-Ziel „TwinPanesAppStore“ mit dem Kompilierschalter `APPSTORE` gebaut
/// (siehe `project.yml`, `docs/APPSTORE.md`). Sie läuft in der App-Sandbox und blendet aus, was Apple dort
/// nicht erlaubt: Befehlszeile, Shell-Knöpfe, Terminal-/Finder-Steuerung, Administrator-Rechte.
enum Distribution {
    #if APPSTORE
    static let isAppStore = true
    #else
    static let isAppStore = false
    #endif

    /// Läuft die App in der Sandbox? (Store-Version immer; zur Sicherheit auch zur Laufzeit erkannt)
    static let isSandboxed: Bool = isAppStore || ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil

    /// Hinweis, wenn eine Funktion in der Store-Version fehlt
    static var unavailableMessage: String {
        String(localized: "Diese Funktion gibt es nur in der direkt geladenen Version von TwinPanes (nicht im App Store).")
    }
}

/// Der echte Benutzerordner (`/Users/<name>`).
/// In der Sandbox liefern `homeDirectoryForCurrentUser`, `NSHomeDirectory()` und `~`-Erweiterung den
/// Container (`~/Library/Containers/<Bundle-ID>/Data`) – für einen Dateimanager ist das der falsche Ort.
/// `getpwuid` liest den Eintrag aus der Benutzerdatenbank und ist auch in der Sandbox korrekt.
enum UserHome {
    static let url: URL = {
        if let entry = getpwuid(getuid()), let dir = entry.pointee.pw_dir {
            return URL(filePath: String(cString: dir), directoryHint: .isDirectory).normalizedFileURL
        }
        return FileManager.default.homeDirectoryForCurrentUser.normalizedFileURL
    }()

    static var path: String { url.path }

    /// Ordner direkt im Benutzerordner (Downloads, Desktop, Documents …)
    static func folder(_ name: String) -> URL {
        url.appending(path: name, directoryHint: .isDirectory).normalizedFileURL
    }

    /// `~` und `~/…` mit dem echten Benutzerordner erweitern (statt `NSString.expandingTildeInPath`)
    static func expandTilde(_ path: String) -> String {
        if path == "~" { return self.path }
        if path.hasPrefix("~/") { return self.path + String(path.dropFirst(1)) }
        return path
    }

    /// Pfad zur Anzeige mit `~` abkürzen (statt `NSString.abbreviatingWithTildeInPath`)
    static func abbreviate(_ path: String) -> String {
        let home = self.path
        if path == home { return "~" }
        if path.hasPrefix(home + "/") { return "~" + String(path.dropFirst(home.count)) }
        return path
    }
}

/// Freigaben für die Sandbox (nur Store-Version): Der Nutzer wählt einmal das Startvolume (oder andere Ordner/
/// Volumes) im Öffnen-Dialog; die Freigabe wird als Security-Scoped Bookmark gespeichert und bei jedem Start
/// wieder geöffnet. In der direkten Version passiert hier nichts.
@MainActor
@Observable
final class VolumeAccess {
    static let shared = VolumeAccess()
    private static let key = "volumeAccess.bookmarks"
    /// Nutzer hat den Begrüßungsdialog mit „Später“ geschlossen
    static let skippedKey = "volumeAccess.skippedWelcome"

    /// Aktuell freigegebene Orte (normalisiert)
    private(set) var grantedURLs: [URL] = []
    /// Begrüßungsdialog zeigen
    var showWelcome = false

    private static let log = Logger(subsystem: "de.clodius.twinfold", category: "VolumeAccess")

    private init() {}

    /// Beim Start aufrufen (vor dem ersten Laden eines Ordners): gespeicherte Freigaben öffnen.
    func restore() {
        guard Distribution.isSandboxed else { return }
        let stored = UserDefaults.standard.array(forKey: Self.key) as? [Data] ?? []
        var refreshed: [Data] = []
        for data in stored {
            var stale = false
            guard let url = try? URL(resolvingBookmarkData: data, options: [.withSecurityScope],
                                     relativeTo: nil, bookmarkDataIsStale: &stale) else { continue }
            let normalized = url.normalizedFileURL
            guard !grantedURLs.contains(normalized), url.startAccessingSecurityScopedResource() else { continue }
            grantedURLs.append(normalized)
            if stale, let fresh = try? url.bookmarkData(options: [.withSecurityScope],
                                                        includingResourceValuesForKeys: nil, relativeTo: nil) {
                refreshed.append(fresh)
            } else {
                refreshed.append(data)
            }
        }
        UserDefaults.standard.set(refreshed, forKey: Self.key)
        let skipped = UserDefaults.standard.bool(forKey: Self.skippedKey)
        showWelcome = grantedURLs.isEmpty && !skipped
        // Diagnose (Konsole, Kategorie VolumeAccess): nur Anzahlen, keine Pfade
        Self.log.notice("Freigaben: \(self.grantedURLs.count, privacy: .public) von \(stored.count, privacy: .public) gespeicherten, „Später“: \(skipped, privacy: .public), Begrüßung: \(self.showWelcome, privacy: .public)")
    }

    /// Ist der Ort durch eine Freigabe abgedeckt? (In der direkten Version immer.)
    func covers(_ url: URL) -> Bool {
        guard Distribution.isSandboxed else { return true }
        let path = url.normalizedFileURL.path
        return grantedURLs.contains { granted in
            granted.path == "/" || path == granted.path || path.hasPrefix(granted.path + "/")
        }
    }

    /// Öffnen-Dialog zum Freigeben. `suggesting`: Ordner, der vorausgewählt wird (Standard: Startvolume „/“).
    /// Liefert den freigegebenen Ort oder nil (abgebrochen).
    @discardableResult
    func requestAccess(suggesting folder: URL? = nil, message: String? = nil) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.showsHiddenFiles = false
        panel.directoryURL = folder ?? URL(filePath: "/", directoryHint: .isDirectory)
        panel.prompt = String(localized: "Zugriff erlauben")
        panel.message = message ?? String(localized: "Wähle „Macintosh HD“ (oder einen anderen Ordner bzw. ein Laufwerk), damit TwinPanes darin Dateien zeigen und bearbeiten darf. Ohne Auswahl wird der angezeigte Ordner freigegeben.")
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        add(url)
        return url
    }

    /// Freigabe speichern und sofort öffnen
    func add(_ url: URL) {
        guard Distribution.isSandboxed else { return }
        guard let data = try? url.bookmarkData(options: [.withSecurityScope],
                                               includingResourceValuesForKeys: nil, relativeTo: nil) else { return }
        _ = url.startAccessingSecurityScopedResource()
        let normalized = url.normalizedFileURL
        var stored = UserDefaults.standard.array(forKey: Self.key) as? [Data] ?? []
        if let index = grantedURLs.firstIndex(of: normalized) {
            if index < stored.count { stored[index] = data }
        } else {
            grantedURLs.append(normalized)
            stored.append(data)
        }
        UserDefaults.standard.set(stored, forKey: Self.key)
        showWelcome = false
    }

    /// Freigabe entfernen (wirkt vollständig erst nach einem Neustart)
    func remove(_ url: URL) {
        guard let index = grantedURLs.firstIndex(of: url.normalizedFileURL) else { return }
        var stored = UserDefaults.standard.array(forKey: Self.key) as? [Data] ?? []
        grantedURLs.remove(at: index)
        if index < stored.count { stored.remove(at: index) }
        UserDefaults.standard.set(stored, forKey: Self.key)
        url.stopAccessingSecurityScopedResource()
    }
}
