import SwiftUI
import AppKit

/// Kauffenster der App-Store-Version (TwinPanes → „TwinPanes kaufen …“, Erinnerung kurz vor Testende).
/// Ist die App gesperrt (vor dem Test, nach dem Test), zeigt `ContentView` dieselbe Ansicht statt der Fenster.
@MainActor
final class StorePurchaseWindowController {
    static let shared = StorePurchaseWindowController()
    private var window: NSWindow?

    func show() {
        if window == nil {
            let hosting = NSHostingController(rootView: StorePurchaseView(inWindow: true))
            hosting.sizingOptions = [.preferredContentSize]
            let window = NSWindow(contentViewController: hosting)
            window.styleMask = [.titled, .closable]
            window.title = String(localized: "TwinPanes kaufen")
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
}

struct StorePurchaseView: View {
    /// true: eigenes Fenster (Schließen), false: anstelle der Dateifenster (Beenden)
    let inWindow: Bool
    @Bindable private var store = StorePurchase.shared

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

            if store.status == .loading {
                ProgressView().controlSize(.small)
            } else {
                Text(explanation)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let message = store.message {
                Text(verbatim: message)
                    .foregroundStyle(.red)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }

            buttons
                .disabled(store.busy || store.status == .loading)
        }
        .padding(24)
        .frame(width: 520)
        .background {
            if !inWindow {
                RoundedRectangle(cornerRadius: 14)
                    .fill(.background)
                    .shadow(color: .black.opacity(0.15), radius: 12, y: 4)
            }
        }
    }

    private var statusLine: String {
        switch store.status {
        case .loading: return String(localized: "Kauf wird geprüft …")
        case .notStarted: return String(localized: "30 Tage kostenlos testen")
        case .trial:
            let days = store.trialDaysLeft ?? 0
            return days == 1 ? String(localized: "Testzeitraum: noch 1 Tag")
                             : String(localized: "Testzeitraum: noch \(days) Tage")
        case .expired: return String(localized: "Der Testzeitraum ist abgelaufen")
        case .purchased: return String(localized: "Freigeschaltet")
        }
    }

    private var explanation: String {
        switch store.status {
        case .loading:
            return ""
        case .notStarted:
            return String(localized: "Teste TwinPanes \(StorePurchase.trialDays) Tage lang kostenlos und ohne Einschränkung. Der Test kostet nichts und endet von selbst. Danach schaltest du die App mit einem einmaligen Kauf dauerhaft frei; ohne Kauf startet TwinPanes nur noch mit diesem Fenster.")
        case .trial:
            return String(localized: "Mit einem einmaligen Kauf schaltest du TwinPanes dauerhaft frei. Ohne Kauf startet die App nach dem Testzeitraum nur noch mit diesem Fenster; deine Einstellungen bleiben erhalten.")
        case .expired:
            return String(localized: "Mit einem einmaligen Kauf schaltest du TwinPanes dauerhaft frei. Deine Einstellungen, Favoriten und Arbeitsbereiche bleiben erhalten.")
        case .purchased:
            return String(localized: "Danke! TwinPanes ist auf allen Macs mit deiner Apple-ID dauerhaft freigeschaltet.")
        }
    }

    private var buyTitle: String {
        if let price = store.unlockProduct?.displayPrice {
            return String(localized: "Kaufen (\(price))")
        }
        return String(localized: "Kaufen")
    }

    @ViewBuilder
    private var buttons: some View {
        // Hauptaktionen groß und rechts, darunter Wiederherstellen und Schließen/Beenden
        HStack(spacing: 10) {
            Spacer()
            switch store.status {
            case .notStarted:
                Button(buyTitle) { Task { await store.buyUnlock() } }
                    .fixedSize()
                Button("\(StorePurchase.trialDays) Tage kostenlos testen") { Task { await store.startTrial() } }
                    .keyboardShortcut(.defaultAction)
                    .fixedSize()
            case .trial, .expired:
                Button(buyTitle) { Task { await store.buyUnlock() } }
                    .keyboardShortcut(.defaultAction)
                    .fixedSize()
            case .loading, .purchased:
                EmptyView()
            }
        }
        .controlSize(.large)
        HStack {
            if store.status != .purchased {
                Button("Kauf wiederherstellen") { Task { await store.restore() } }
                    .buttonStyle(.link)
            }
            Spacer()
            if inWindow {
                Button(store.status == .purchased ? String(localized: "Fertig") : String(localized: "Schließen")) {
                    StorePurchaseWindowController.shared.close()
                }
            } else {
                Button("Beenden") { NSApp.terminate(nil) }
            }
        }
    }
}
