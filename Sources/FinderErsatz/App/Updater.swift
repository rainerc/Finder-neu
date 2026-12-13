import AppKit
import SwiftUI
#if canImport(Sparkle) && !APPSTORE
import Sparkle
#endif

/// Updates der direkten Version über Sparkle (https://sparkle-project.org).
///
/// Die einzige Netzverbindung, die TwinPanes von sich aus aufbaut: Abruf der Versionsliste (Appcast)
/// von twinpanes.com und, wenn der Nutzer zustimmt, Laden der neuen DMG.
///
/// - Feed: Betas (Schalter `BETA`) lesen `appcast-beta.xml`, 1.0 und später `appcast.xml`.
///   `build-app.sh` trägt `SUFeedURL` passend ins Info.plist ein. Der letzte Eintrag des Beta-Feeds
///   ist 1.0, damit Tester automatisch auf die Vollversion wechseln.
/// - Abschaltbar: Einstellungen → Updates. Sparkle fragt beim zweiten Start selbst, ob automatisch
///   geprüft werden soll (`SUEnableAutomaticChecks` ist bewusst nicht gesetzt). Ohne Zustimmung
///   wird nur geprüft, wenn der Nutzer „Nach Updates suchen …“ wählt.
/// - Kein Systemprofil (`SUEnableSystemProfiling` aus): übertragen werden nur IP-Adresse und der
///   User-Agent „TwinPanes/<Version> Sparkle/<Version>“.
/// - Ohne `SUPublicEDKey` im Info.plist (Schlüssel noch nicht erzeugt) startet Sparkle nicht,
///   und Menü wie Einstellungen blenden die Updates aus.
/// - App-Store-Version: kein Sparkle, Updates kommen über den App Store.
@MainActor
@Observable
final class AppUpdater {
    static let shared = AppUpdater()

    /// Updates stehen zur Verfügung (direkte Version, Schlüssel und Feed im Info.plist)
    private(set) var isAvailable = false
    /// „Nach Updates suchen …“ ist gerade möglich (nicht während einer laufenden Prüfung)
    private(set) var canCheck = false

    #if canImport(Sparkle) && !APPSTORE
    private var controller: SPUStandardUpdaterController?
    private var observation: NSKeyValueObservation?
    #endif

    private init() {}

    /// Feed-Adresse aus dem Info.plist (von build-app.sh gesetzt)
    static var feedURL: String? {
        Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String
    }

    private static var hasPublicKey: Bool {
        let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String ?? ""
        return !key.isEmpty
    }

    /// Beim Start aufrufen (AppDelegate). Startet Sparkle, wenn alles da ist.
    func start() {
        #if canImport(Sparkle) && !APPSTORE
        guard controller == nil, !Distribution.isAppStore,
              Self.hasPublicKey, Self.feedURL != nil,
              Bundle.main.bundleURL.pathExtension == "app"   // nicht bei `swift run` ohne Bundle
        else { return }
        let controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        self.controller = controller
        isAvailable = true
        canCheck = controller.updater.canCheckForUpdates
        // Sparkle ändert canCheckForUpdates auf dem Hauptthread
        observation = controller.updater.observe(\.canCheckForUpdates, options: [.new]) { [weak self] _, change in
            let value = change.newValue ?? false
            Task { @MainActor in self?.canCheck = value }
        }
        #endif
    }

    /// Menü „Nach Updates suchen …“: zeigt immer ein Ergebnis (auch „Du hast die neueste Version“)
    func checkForUpdates() {
        #if canImport(Sparkle) && !APPSTORE
        controller?.checkForUpdates(nil)
        #endif
    }

    /// Einstellung „Automatisch nach Updates suchen“
    var automaticallyChecks: Bool {
        get {
            access(keyPath: \.automaticallyChecks)
            #if canImport(Sparkle) && !APPSTORE
            return controller?.updater.automaticallyChecksForUpdates ?? false
            #else
            return false
            #endif
        }
        set {
            withMutation(keyPath: \.automaticallyChecks) {
                #if canImport(Sparkle) && !APPSTORE
                controller?.updater.automaticallyChecksForUpdates = newValue
                #endif
            }
        }
    }

    /// Updates auch automatisch laden und beim Beenden installieren (Sparkle fragt sonst vorher)
    var automaticallyDownloads: Bool {
        get {
            access(keyPath: \.automaticallyDownloads)
            #if canImport(Sparkle) && !APPSTORE
            return controller?.updater.automaticallyDownloadsUpdates ?? false
            #else
            return false
            #endif
        }
        set {
            withMutation(keyPath: \.automaticallyDownloads) {
                #if canImport(Sparkle) && !APPSTORE
                controller?.updater.automaticallyDownloadsUpdates = newValue
                #endif
            }
        }
    }

    /// Zeitpunkt der letzten Prüfung (für die Einstellungen)
    var lastCheck: Date? {
        #if canImport(Sparkle) && !APPSTORE
        return controller?.updater.lastUpdateCheckDate
        #else
        return nil
        #endif
    }
}

/// Einstellungen → Updates
struct UpdateSettings: View {
    @State private var updater = AppUpdater.shared

    var body: some View {
        Form {
            Section {
                Toggle("Automatisch nach Updates suchen (einmal am Tag)", isOn: $updater.automaticallyChecks)
                Toggle("Updates automatisch laden und beim Beenden installieren", isOn: $updater.automaticallyDownloads)
                    .disabled(!updater.automaticallyChecks)
                    .padding(.leading, 20)
                HStack {
                    Button("Jetzt nach Updates suchen") { updater.checkForUpdates() }
                        .disabled(!updater.canCheck)
                    Spacer()
                    if let last = updater.lastCheck {
                        Text("Zuletzt geprüft: \(last.formatted(date: .abbreviated, time: .shortened))")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Section {
                Text("TwinPanes arbeitet lokal und sendet keine Daten. Die Update-Prüfung ist die einzige Ausnahme: Die App lädt die Versionsliste von twinpanes.com. Dabei erfährt der Server deine IP-Adresse und die Version von TwinPanes, aber nichts über deine Dateien oder deinen Mac.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if Beta.isBeta {
                    Text("Als Beta-Tester bekommst du neue Beta-Versionen und am Ende Version 1.0.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }
}
