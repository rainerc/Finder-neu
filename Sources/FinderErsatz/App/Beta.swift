import AppKit

/// Beta-Ausgabe (Januar bis März 2027).
///
/// Eingeschaltet über den Kompilierschalter `BETA`. Den setzt `scripts/build-app.sh` automatisch,
/// wenn `MARKETING_VERSION` in `project.yml` eine Beta-Version ist (`1.0b1`, `1.0b2` …).
/// Für 1.0 dort nur `1.0` eintragen: dann fällt alles hier weg, Lizenz und Testzeit greifen wieder.
///
/// In der Beta:
/// - „Beta“ im Fenstertitel und im Über-Dialog
/// - feste Laufzeit bis einschließlich `lastDay`; danach Hinweis beim Start und Beenden
/// - keine Lizenzprüfung, kein Lizenzmenü, und der Testzeitraum wird nicht gestartet
///   (die 30 Tage beginnen erst mit der ersten Nicht-Beta-Version, siehe `LicenseManager`)
@MainActor
enum Beta {
    #if BETA && !APPSTORE
    static let isBeta = true
    #else
    static let isBeta = false
    #endif

    /// Letzter Tag, an dem die Beta läuft (einschließlich, Ortszeit des Macs)
    static let lastDay = DateComponents(year: 2027, month: 3, day: 31)

    /// Beginn des ersten Tages nach `lastDay`
    static var expiryDate: Date {
        let calendar = Calendar.current
        let last = calendar.date(from: lastDay) ?? .distantFuture
        return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: last)) ?? .distantFuture
    }

    static var isExpired: Bool { isBeta && Date() >= expiryDate }

    /// „31. März 2027“ bzw. „March 31, 2027“
    static var lastDayText: String {
        let date = Calendar.current.date(from: lastDay) ?? Date()
        return date.formatted(date: .long, time: .omitted)
    }

    /// Version aus dem Info.plist, z. B. „1.0b1“
    static var rawVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    }

    /// Lesbare Version: „1.0b1“ → „1.0 Beta 1“; ohne Beta unverändert
    static var displayVersion: String {
        let raw = rawVersion
        if let match = raw.wholeMatch(of: /(.+?)\s*(?:b|beta)\s*(\d+)/.ignoresCase()) {
            return String(localized: "\(String(match.1)) Beta \(String(match.2))")
        }
        return isBeta ? String(localized: "\(raw) Beta") : raw
    }

    /// Zusatz für den Fenstertitel
    static func windowTitle(_ title: String) -> String {
        isBeta ? String(localized: "\(title) (Beta)") : title
    }

    static let feedbackAddress = "support@twinpanes.com"

    static var websiteURL: URL {
        let german = Locale.preferredLanguages.first?.hasPrefix("de") ?? false
        return URL(string: german ? "https://twinpanes.com/de/" : "https://twinpanes.com/")!
    }

    // MARK: Über-Dialog

    /// Standard-Über-Fenster, in der Beta mit „Version 1.0 Beta 1“ und Hinweis zur Laufzeit
    static func showAboutPanel() {
        guard isBeta else {
            NSApp.orderFrontStandardAboutPanel(nil)
            NSApp.activate()
            return
        }
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        let text = String(localized: "Beta-Version, läuft bis zum \(lastDayText).\nRückmeldungen bitte an \(feedbackAddress).")
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let credits = NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
            .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: paragraph,
        ])
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "TwinPanes Beta",
            .applicationVersion: displayVersion,
            .version: build,
            .credits: credits,
        ])
        NSApp.activate()
    }

    // MARK: Ablauf

    private static var expiryShown = false

    /// Nach dem 31.03.2027: freundlicher Hinweis, Website öffnen anbieten, dann beenden.
    /// Gerufen beim Start und bei jeder Aktivierung der App (falls sie über den Stichtag läuft).
    static func checkExpiry() {
        guard isExpired, !expiryShown else { return }
        expiryShown = true
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = String(localized: "Diese Beta von TwinPanes ist abgelaufen")
        alert.informativeText = String(localized: "Die Beta-Version \(displayVersion) lief bis zum \(lastDayText). Danke fürs Testen! Die aktuelle Version gibt es auf twinpanes.com.")
        alert.addButton(withTitle: String(localized: "Website öffnen"))
        alert.addButton(withTitle: String(localized: "Beenden"))
        // Mit Sparkle: neue Version direkt laden (der Beta-Feed endet mit 1.0). Die App bleibt dafür
        // in dieser Sitzung offen; beim nächsten Start erscheint der Hinweis wieder.
        if AppUpdater.shared.isAvailable {
            alert.addButton(withTitle: String(localized: "Nach Update suchen"))
        }
        NSApp.activate()
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            NSWorkspace.shared.open(websiteURL)
        case .alertThirdButtonReturn:
            AppUpdater.shared.checkForUpdates()
            return
        default:
            break
        }
        NSApp.terminate(nil)
    }
}
