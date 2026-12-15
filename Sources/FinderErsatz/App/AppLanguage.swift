import AppKit

/// Sprache der App (rainerc/twinpanes-issues#21): wie das System, Deutsch oder Englisch.
///
/// Technik: `AppleLanguages` in der eigenen Domain der App setzen bzw. löschen – genau das, was
/// Systemeinstellungen → Sprache & Region → Apps auch tut. Wirkt erst nach einem Neustart,
/// weil Bundle und SwiftUI die Sprache beim Start festlegen.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system, german, english

    var id: String { rawValue }

    /// Wert für `AppleLanguages` (nil = Eintrag löschen, System gilt)
    private var code: String? {
        switch self {
        case .system: nil
        case .german: "de"
        case .english: "en"
        }
    }

    /// Anzeige im Picker; Sprachnamen in ihrer eigenen Sprache, wie bei macOS üblich
    var title: String {
        switch self {
        case .system: String(localized: "Wie das System")
        case .german: "Deutsch"
        case .english: "English"
        }
    }

    private static let key = "AppleLanguages"

    /// Gespeicherte Wahl – nur die Domain der App, nicht die globale Systemsprache
    static var stored: AppLanguage {
        let domain = Bundle.main.bundleIdentifier.flatMap { UserDefaults.standard.persistentDomain(forName: $0) }
        guard let languages = domain?[key] as? [String], let first = languages.first else { return .system }
        if first.hasPrefix("en") { return .english }
        if first.hasPrefix("de") { return .german }
        return .system
    }

    /// Sprache, in der die App gerade läuft
    static var running: AppLanguage {
        Bundle.main.preferredLocalizations.first?.hasPrefix("en") == true ? .english : .german
    }

    func store() {
        if let code {
            UserDefaults.standard.set([code], forKey: Self.key)
        } else {
            UserDefaults.standard.removeObject(forKey: Self.key)
        }
    }

    /// Beendet TwinPanes und startet es neu. Ein kleines Shell-Skript wartet, bis dieser Prozess
    /// beendet ist (höchstens 30 s), und öffnet dann die App – so speichert `applicationWillTerminate`
    /// den letzten Stand, bevor die neue Instanz ihn liest.
    @MainActor
    static func relaunch() {
        let bundlePath = Bundle.main.bundleURL.path
        guard Bundle.main.bundleURL.pathExtension == "app" else { NSApp.terminate(nil); return }
        let pid = ProcessInfo.processInfo.processIdentifier
        let script = """
            i=0
            while kill -0 \(pid) 2>/dev/null; do
              sleep 0.2; i=$((i+1))
              [ $i -ge 150 ] && exit 0
            done
            /usr/bin/open "$0"
            """
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", script, bundlePath]
        do {
            try process.run()
        } catch {
            let alert = NSAlert()
            alert.messageText = String(localized: "TwinPanes konnte sich nicht neu starten")
            alert.informativeText = String(localized: "Bitte beende TwinPanes und öffne es wieder.")
            alert.runModal()
            return
        }
        NSApp.terminate(nil)
    }
}
