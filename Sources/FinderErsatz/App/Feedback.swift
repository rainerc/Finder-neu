import AppKit

/// Hilfe → „Feedback senden …“: öffnet im Mailprogramm eine neue Mail an `Beta.feedbackAddress`,
/// vorausgefüllt mit App-Version, macOS-Version, Mac-Modell und Architektur.
///
/// Die App sendet selbst nichts: Sie übergibt nur einen `mailto:`-Link an das Standard-Mailprogramm.
/// Was abgeschickt wird, sieht und entscheidet der Benutzer dort. Gibt es kein Mailprogramm,
/// kopiert sie Adresse und Angaben auf Wunsch in die Zwischenablage.
@MainActor
enum Feedback {
    static func compose() {
        let subject = String(localized: "Feedback zu TwinPanes \(Beta.displayVersion)")
        let body = String(localized: "(Bitte hier beschreiben, was dir aufgefallen ist. Bei Fehlern hilft: Was hast du gemacht, was ist passiert, was hättest du erwartet?)") + "\n\n\n\n-- \n" + systemInfo
        if let url = mailURL(subject: subject, body: body), NSWorkspace.shared.open(url) {
            return
        }
        // Kein Mailprogramm eingerichtet (oder Link zu lang): Angaben zum Kopieren anbieten
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = String(localized: "Kein Mailprogramm gefunden")
        alert.informativeText = String(localized: "Schick dein Feedback bitte an \(Beta.feedbackAddress). TwinPanes kann die Adresse und die Angaben zu App und Mac in die Zwischenablage kopieren.")
        alert.addButton(withTitle: String(localized: "Adresse und Angaben kopieren"))
        alert.addButton(withTitle: String(localized: "Abbrechen"))
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString("\(Beta.feedbackAddress)\n\n\(subject)\n\n\(systemInfo)", forType: .string)
        }
    }

    /// Technische Angaben für den Fuß der Mail
    static var systemInfo: String {
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        let commit = Bundle.main.object(forInfoDictionaryKey: "FEGitCommit") as? String
        var app = "TwinPanes \(Beta.displayVersion) (\(build)"
        if let commit, !commit.isEmpty { app += ", \(commit)" }
        app += ")"
        if Distribution.isAppStore { app += ", App Store" }

        let os = ProcessInfo.processInfo.operatingSystemVersion
        let osText = "macOS \(os.majorVersion).\(os.minorVersion).\(os.patchVersion)"
            + (sysctlString("kern.osversion").map { " (\($0))" } ?? "")

        var mac = sysctlString("hw.model") ?? "?"
        if let chip = sysctlString("machdep.cpu.brand_string") { mac += ", \(chip)" }

        let language = Locale.preferredLanguages.first ?? "?"

        return [
            String(localized: "App: \(app)"),
            String(localized: "System: \(osText)"),
            String(localized: "Mac: \(mac)"),
            String(localized: "Architektur: \(architecture)"),
            String(localized: "Sprache: \(language)"),
        ].joined(separator: "\n")
    }

    /// „Apple Silicon (arm64)“, „Intel (x86_64)“ oder „Apple Silicon, App läuft unter Rosetta (x86_64)“
    static var architecture: String {
        #if arch(arm64)
        return String(localized: "Apple Silicon (arm64)")
        #else
        if sysctlInt("sysctl.proc_translated") == 1 {
            return String(localized: "Apple Silicon, App läuft unter Rosetta (x86_64)")
        }
        return String(localized: "Intel (x86_64)")
        #endif
    }

    // MARK: Hilfsfunktionen

    /// mailto-Link; Betreff und Text streng prozentkodiert (sonst gehen „&“, „+“ oder „#“ verloren)
    static func mailURL(subject: String, body: String) -> URL? {
        var allowed = CharacterSet.alphanumerics.intersection(CharacterSet(charactersIn: Unicode.Scalar(0)...Unicode.Scalar(127)))
        allowed.insert(charactersIn: "-._~")
        func encode(_ text: String) -> String {
            text.replacingOccurrences(of: "\n", with: "\r\n")
                .addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
        }
        return URL(string: "mailto:\(Beta.feedbackAddress)?subject=\(encode(subject))&body=\(encode(body))")
    }

    private static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        let text = String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? nil : text
    }

    private static func sysctlInt(_ name: String) -> Int32? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
        return value
    }
}
