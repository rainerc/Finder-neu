import AppKit

/// Beenden nach dem letzten Dateifenster (rainerc/twinpanes-issues#6) und Schutz laufender Aufträge.
///
/// - Nur Dateifenster (mit `MainSplitViewController`) zählen. Einstellungen, Hilfe, Über-, Lizenz- und
///   Update-Fenster sowie die schwebende Ablage halten die App nicht am Leben.
/// - Einstellung `quitAfterLastWindow` (Standard an), unabhängig von Menüleisten-Symbol und schwebender Ablage
///   (die verschwinden mit der App; wer sie ohne Fenster nutzen will, schaltet die Einstellung ab).
/// - Laufen noch Kopier-/Verschiebeaufträge, fragt `applicationShouldTerminate` nach (gilt auch für ⌘Q).
@MainActor
final class QuitController {
    static let shared = QuitController()
    static let enabledKey = "quitAfterLastWindow"
    static var isEnabled: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }

    weak var browser: BrowserState?

    /// Fenster mit Dateibereichen (meldet `MainSplitViewController` an)
    private let browserWindows = NSHashTable<NSWindow>.weakObjects()
    /// Nachfrage beantwortet: beim nächsten `terminate` nicht noch einmal fragen
    private var confirmed = false
    /// Wartet auf das Ende der Aufträge, um danach zu beenden
    private var waitTimer: Timer?

    private init() {
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: .main) { note in
            let window = note.object as? NSWindow
            MainActor.assumeIsolated { QuitController.shared.windowWillClose(window) }
        }
    }

    func register(_ window: NSWindow) {
        browserWindows.add(window)
        // Neues Fenster während des Wartens: Beenden abblasen
        if waitTimer != nil { stopWaiting() }
    }

    private func windowWillClose(_ window: NSWindow?) {
        guard let window, browserWindows.contains(window) else { return }
        browserWindows.remove(window)
        let remaining = browserWindows.allObjects.filter { $0.isVisible || $0.isMiniaturized }
        guard remaining.isEmpty, Self.isEnabled else { return }
        // Erst nach dem Schließen beenden, damit eine Rückfrage zu laufenden Aufträgen nicht am schließenden Fenster hängt
        DispatchQueue.main.async { NSApp.terminate(nil) }
    }

    private var activeJobs: [FileJob] { browser?.operations.jobs ?? [] }
    var hasActiveJobs: Bool { !activeJobs.isEmpty }

    func shouldTerminate() -> NSApplication.TerminateReply {
        if confirmed { return .terminateNow }
        let jobs = activeJobs
        guard !jobs.isEmpty else { return .terminateNow }

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = jobs.count == 1
            ? String(localized: "Ein Auftrag läuft noch")
            : String(localized: "Es laufen noch \(jobs.count) Aufträge")
        alert.informativeText = jobs.map { "• \($0.title)" }.joined(separator: "\n")
            + "\n\n" + String(localized: "Wird TwinPanes jetzt beendet, bleiben Dateien womöglich unvollständig.")
        alert.addButton(withTitle: String(localized: "Nach Abschluss beenden"))
        alert.addButton(withTitle: String(localized: "Weiterlaufen lassen"))
        alert.addButton(withTitle: String(localized: "Abbrechen und beenden"))
        NSApp.activate()
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            waitThenQuit()
        case .alertThirdButtonReturn:
            jobs.forEach { $0.cancel() }
            waitThenQuit()
        default:
            break
        }
        return .terminateCancel
    }

    /// Prüft zweimal pro Sekunde, ob die Warteschlange leer ist, und beendet dann
    private func waitThenQuit() {
        stopWaiting()
        waitTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            MainActor.assumeIsolated {
                let controller = QuitController.shared
                guard controller.activeJobs.isEmpty else { return }
                controller.stopWaiting()
                controller.confirmed = true
                NSApp.terminate(nil)
            }
        }
    }

    private func stopWaiting() {
        waitTimer?.invalidate()
        waitTimer = nil
    }
}
