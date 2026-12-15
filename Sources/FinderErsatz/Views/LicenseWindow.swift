import SwiftUI
import AppKit

/// Eigenes NSWindow, damit es von überall geöffnet werden kann (Menü, Hinweis nach dem Testzeitraum,
/// Link `twinpanes://license?key=…` von der Seite twinpanes.com/lizenz), auch bevor das Hauptfenster da ist.
@MainActor
final class LicenseWindowController {
    static let shared = LicenseWindowController()
    private var window: NSWindow?

    /// - Parameter key: Schlüssel aus einem Link; wird eingesetzt und sofort geprüft.
    func show(key: String? = nil) {
        let manager = LicenseManager.shared
        if let key {
            manager.input = key
            manager.submitInput()
        } else {
            manager.justInstalled = false
        }
        if window == nil {
            let hosting = NSHostingController(rootView: LicenseView())
            hosting.sizingOptions = [.preferredContentSize]
            let window = NSWindow(contentViewController: hosting)
            window.styleMask = [.titled, .closable]
            window.title = String(localized: "TwinPanes-Lizenz")
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    func close() {
        window?.close()
    }

    /// Link `twinpanes://license?key=…`
    static func handle(url: URL) -> Bool {
        guard url.scheme?.lowercased() == "twinpanes" else { return false }
        let key = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "key" })?.value
        if url.host?.lowercased() == "license", let key, !key.isEmpty {
            shared.show(key: key)
        } else {
            shared.show()
        }
        return true
    }
}

struct LicenseView: View {
    @Bindable private var manager = LicenseManager.shared
    @State private var confirmRemove = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text("TwinPanes").font(.title2.bold())
                    Text(statusLine).foregroundStyle(.secondary)
                }
            }

            if let license = manager.license {
                licensedSection(license)
            } else {
                entrySection
            }
        }
        .padding(24)
        .frame(width: 500)
        .confirmationDialog("Lizenz von diesem Mac entfernen?", isPresented: $confirmRemove) {
            Button("Entfernen", role: .destructive) { manager.removeLicense() }
        } message: {
            Text("Den Schlüssel kannst du jederzeit wieder eintragen, er steht in deiner Kauf-E-Mail.")
        }
    }

    private var statusLine: String {
        if manager.license != nil {
            return String(localized: "Lizenziert")
        }
        if manager.trialExpired {
            return String(localized: "Der Testzeitraum ist abgelaufen")
        }
        let days = manager.trialDaysLeft
        return days == 1 ? String(localized: "Testzeitraum: noch 1 Tag")
                         : String(localized: "Testzeitraum: noch \(days) Tage")
    }

    @ViewBuilder
    private func licensedSection(_ license: License) -> some View {
        if manager.justInstalled {
            Label("Danke! Die Lizenz ist eingetragen.", systemImage: "checkmark.seal.fill")
                .foregroundStyle(.green)
                .font(.headline)
        }
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
            if let name = license.name {
                GridRow { Text("Name").foregroundStyle(.secondary); Text(verbatim: name).textSelection(.enabled) }
            }
            GridRow { Text("E-Mail").foregroundStyle(.secondary); Text(verbatim: license.email).textSelection(.enabled) }
            GridRow { Text("Lizenz-ID").foregroundStyle(.secondary); Text(verbatim: license.id).textSelection(.enabled) }
            if let date = license.purchaseDate {
                GridRow { Text("Kaufdatum").foregroundStyle(.secondary); Text(date, format: .dateTime.day().month(.wide).year()) }
            }
            GridRow { Text("Gültig für").foregroundStyle(.secondary); Text("TwinPanes \(license.m).x") }
        }
        if manager.isSandboxLicense {
            Text("Testlizenz aus der Paddle-Sandbox, gilt nicht in veröffentlichten Versionen.")
                .font(.callout)
                .foregroundStyle(.orange)
        }
        HStack {
            Button("Lizenz entfernen …") { confirmRemove = true }
            Spacer()
            Button("Fertig") { LicenseWindowController.shared.close() }
                .keyboardShortcut(.defaultAction)
        }
    }

    @ViewBuilder
    private var entrySection: some View {
        Text(manager.trialExpired
             ? String(localized: "TwinPanes funktioniert weiter. Wenn dir die App gefällt, kauf bitte eine Lizenz; dann erscheint dieser Hinweis nicht mehr.")
             : String(localized: "Du kannst TwinPanes \(LicenseManager.trialDays) Tage lang ohne Einschränkung ausprobieren. Danach funktioniert die App weiter, erinnert aber einmal am Tag an den Kauf."))
            .fixedSize(horizontal: false, vertical: true)

        if let problem = manager.storedKeyProblem {
            Text(verbatim: problem).foregroundStyle(.red).font(.callout)
        }

        VStack(alignment: .leading, spacing: 6) {
            Text("Lizenzschlüssel aus der Kauf-E-Mail:").font(.headline)
            TextEditor(text: $manager.input)
                .font(.system(size: 11, design: .monospaced))
                .frame(height: 120)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.secondary.opacity(0.4)))
            if let error = manager.errorMessage {
                Text(verbatim: error)
                    .foregroundStyle(.red)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("Der Schlüssel wird nur auf diesem Mac geprüft; dabei wird nichts gesendet.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }

        HStack {
            Button("Kaufen …") { NSWorkspace.shared.open(LicenseManager.buyURL) }
            Button("Aus Zwischenablage einfügen") {
                if let text = NSPasteboard.general.string(forType: .string) {
                    manager.input = text
                    manager.submitInput()
                }
            }
            Spacer()
            Button("Später") { LicenseWindowController.shared.close() }
            Button("Eintragen") { manager.submitInput() }
                .keyboardShortcut(.defaultAction)
                .disabled(manager.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        Text("Keine E-Mail bekommen? Sieh im Werbung- oder Spam-Ordner nach, Absender ist lizenz@twinpanes.com. Schlüssel verloren? Schreib an support@twinpanes.com, mit der E-Mail-Adresse, die du beim Kauf angegeben hast.")
            .font(.caption)
            .foregroundStyle(.secondary)
            .textSelection(.enabled)
    }
}
