import Foundation
import CryptoKit
import Observation

// Lizenz der direkten Version (Verkauf über Paddle, Schlüssel vom Lizenz-Worker, siehe docs/VERKAUF.md).
// Die Prüfung läuft vollständig offline: Ed25519-Signatur gegen den eingebauten öffentlichen Schlüssel.
// Die App-Store-Version braucht keine Lizenz (Apple verkauft sie).
//
// Format 1: "-----BEGIN TWINPANES LICENSE-----", dann base64url(JSON) "." base64url(Signatur über die JSON-Bytes)
// in 64er-Zeilen, "-----END TWINPANES LICENSE-----".
// JSON: v Format, id Paddle-Transaktion (= Lizenz-ID), e E-Mail, n Name (optional), d Kaufdatum JJJJ-MM-TT, m Hauptversion.

struct License: Codable, Equatable {
    let v: Int
    let id: String
    let e: String
    let n: String?
    let d: String
    let m: Int

    /// Hauptversion der App. Eine Lizenz gilt für ihre Hauptversion und alle früheren (0.x zählt zu 1).
    static let currentMajor = 1

    var email: String { e }
    var name: String? { n.flatMap { $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 } }

    var purchaseDate: Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: d)
    }
}

/// Öffentliche Schlüssel (Ed25519, 32 Byte roh, Base64). Die privaten liegen im Schlüsselbund bzw. als Cloudflare-Secret.
enum LicenseKeys {
    /// Live-Schlüssel: beim Wechsel auf Paddle live erzeugen und hier eintragen (Checkliste in docs/VERKAUF.md).
    static let live: [String] = []
    /// Sandbox-Schlüssel (Testkäufe). `release.sh` baut mit `LIVE_LICENSE_ONLY`, dann gilt er nicht.
    static let sandbox: [String] = ["fwWOyalADGvPmUJl8Q9HbHZu4EE75Nz3HKCrSZlYSwE="]

    static var trusted: [(key: String, isSandbox: Bool)] {
        #if LIVE_LICENSE_ONLY
        live.map { ($0, false) }
        #else
        live.map { ($0, false) } + sandbox.map { ($0, true) }
        #endif
    }
}

/// Lizenz-IDs erstatteter Käufe (Hinweis-Mail des Lizenz-Workers). Wird mit neuen Versionen ausgeliefert.
enum LicenseBlocklist {
    static let revoked: Set<String> = []
}

enum LicenseError: LocalizedError, Equatable {
    case empty, malformed, badSignature, unsupportedFormat, olderMajor(Int), revoked

    var errorDescription: String? {
        switch self {
        case .empty:
            String(localized: "Bitte den Lizenzschlüssel einfügen.")
        case .malformed:
            String(localized: "Das ist kein vollständiger TwinPanes-Lizenzschlüssel. Bitte den ganzen Block aus der E-Mail kopieren, einschließlich der Zeilen mit BEGIN und END.")
        case .badSignature:
            String(localized: "Der Lizenzschlüssel ist ungültig oder beim Kopieren verändert worden.")
        case .unsupportedFormat:
            String(localized: "Dieser Lizenzschlüssel braucht eine neuere Version von TwinPanes.")
        case .olderMajor(let major):
            String(localized: "Dieser Lizenzschlüssel gilt für TwinPanes \(major). Für diese Version brauchst du eine neue Lizenz.")
        case .revoked:
            String(localized: "Dieser Lizenzschlüssel wurde nach einer Rückerstattung gesperrt.")
        }
    }
}

enum LicenseVerifier {
    /// Prüft einen eingefügten Schlüssel. Akzeptiert den Block aus der E-Mail, die Form ohne Zeilen,
    /// den Link aus der E-Mail (…/lizenz#…) und `twinpanes://license?key=…`.
    static func verify(_ input: String) throws -> (license: License, isSandbox: Bool) {
        let compact = compactKey(from: input)
        guard !compact.isEmpty else { throw LicenseError.empty }
        let parts = compact.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 2,
              let payload = base64URLDecode(String(parts[0])),
              let signature = base64URLDecode(String(parts[1])),
              signature.count == 64 else { throw LicenseError.malformed }

        var trustedKey: (key: String, isSandbox: Bool)?
        for candidate in LicenseKeys.trusted {
            guard let raw = Data(base64Encoded: candidate.key),
                  let publicKey = try? Curve25519.Signing.PublicKey(rawRepresentation: raw) else { continue }
            if publicKey.isValidSignature(signature, for: payload) {
                trustedKey = candidate
                break
            }
        }
        guard let trustedKey else { throw LicenseError.badSignature }

        guard let license = try? JSONDecoder().decode(License.self, from: payload) else { throw LicenseError.malformed }
        guard license.v == 1 else { throw LicenseError.unsupportedFormat }
        guard license.m >= License.currentMajor else { throw LicenseError.olderMajor(license.m) }
        guard !LicenseBlocklist.revoked.contains(license.id) else { throw LicenseError.revoked }
        return (license, trustedKey.isSandbox)
    }

    static func compactKey(from input: String) -> String {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if let begin = text.range(of: "-----BEGIN TWINPANES LICENSE-----") {
            text = String(text[begin.upperBound...])
            if let end = text.range(of: "-----END TWINPANES LICENSE-----") {
                text = String(text[..<end.lowerBound])
            }
        } else if let hash = text.lastIndex(of: "#") {
            text = String(text[text.index(after: hash)...])
        } else if let components = URLComponents(string: text),
                  let key = components.queryItems?.first(where: { $0.name == "key" })?.value {
            text = key
        }
        // Mail-Programme brechen Zeilen um oder setzen „>“ für Zitate davor
        return text.filter { !$0.isWhitespace && $0 != ">" }
    }

    static func base64URLDecode(_ string: String) -> Data? {
        guard !string.isEmpty,
              string.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else { return nil }
        var base64 = string.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        return Data(base64Encoded: base64)
    }
}

/// Lizenzstatus und Testzeitraum. Nach Ablauf der 30 Tage funktioniert alles weiter;
/// beim Start und danach höchstens einmal am Tag erscheint das Lizenzfenster als Hinweis.
@MainActor
@Observable
final class LicenseManager {
    static let shared = LicenseManager()

    static let trialDays = 30
    private static let keyDefaults = "license.key"
    private static let trialStartDefaults = "license.trialStart"
    private static let lastReminderDefaults = "license.lastReminder"

    private(set) var license: License?
    private(set) var isSandboxLicense = false
    /// Gespeicherter Schlüssel, der (nicht mehr) gültig ist, z. B. gesperrt nach Rückerstattung
    private(set) var storedKeyProblem: String?
    private(set) var trialStart: Date

    // Zustand des Lizenzfensters
    var input = ""
    var errorMessage: String?
    var justInstalled = false

    private var remindedThisLaunch = false

    private init() {
        let defaults = UserDefaults.standard
        if let start = defaults.object(forKey: Self.trialStartDefaults) as? Date {
            trialStart = start
        } else {
            trialStart = Date()
            // Die Beta startet den Testzeitraum nicht: die 30 Tage beginnen erst mit der ersten Version ab 1.0
            if !Beta.isBeta { defaults.set(trialStart, forKey: Self.trialStartDefaults) }
        }
        if let stored = defaults.string(forKey: Self.keyDefaults) {
            do {
                let result = try LicenseVerifier.verify(stored)
                license = result.license
                isSandboxLicense = result.isSandbox
            } catch {
                storedKeyProblem = error.localizedDescription
            }
        }
    }

    /// Store-Version verkauft Apple; die Beta ist kostenlos (Lizenz und Testzeit erst ab 1.0)
    var needsLicense: Bool { !Distribution.isAppStore && !Beta.isBeta }
    var isLicensed: Bool { !needsLicense || license != nil }

    var trialDaysLeft: Int {
        let elapsed = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: trialStart),
                                                      to: Calendar.current.startOfDay(for: Date())).day ?? 0
        return max(0, Self.trialDays - elapsed)
    }

    var trialExpired: Bool { trialDaysLeft == 0 }

    /// Prüft `input` und speichert den Schlüssel, wenn er gültig ist.
    @discardableResult
    func submitInput() -> Bool {
        do {
            let result = try LicenseVerifier.verify(input)
            UserDefaults.standard.set(LicenseVerifier.compactKey(from: input), forKey: Self.keyDefaults)
            license = result.license
            isSandboxLicense = result.isSandbox
            storedKeyProblem = nil
            errorMessage = nil
            input = ""
            justInstalled = true
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func removeLicense() {
        UserDefaults.standard.removeObject(forKey: Self.keyDefaults)
        license = nil
        isSandboxLicense = false
        storedKeyProblem = nil
        justInstalled = false
    }

    /// Hinweis nach Ablauf des Testzeitraums: einmal pro Start, sonst höchstens alle 24 Stunden.
    func remindIfNeeded() {
        guard needsLicense, license == nil, trialExpired else { return }
        let last = UserDefaults.standard.object(forKey: Self.lastReminderDefaults) as? Date ?? .distantPast
        guard !remindedThisLaunch || Date().timeIntervalSince(last) >= 24 * 3600 else { return }
        remindedThisLaunch = true
        UserDefaults.standard.set(Date(), forKey: Self.lastReminderDefaults)
        LicenseWindowController.shared.show()
    }

    /// Seite mit dem Kaufen-Knopf
    static var buyURL: URL {
        let german = Locale.preferredLanguages.first?.hasPrefix("de") ?? false
        return URL(string: german ? "https://twinpanes.com/de/#laden" : "https://twinpanes.com/#laden")!
    }
}
