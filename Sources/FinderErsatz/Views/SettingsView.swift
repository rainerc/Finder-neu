import SwiftUI
import AppKit

/// Einstellungen (⌘,): Darstellung und Tastenkürzel.
struct SettingsView: View {
    var body: some View {
        TabView {
            AppearanceSettings()
                .tabItem { Label("Darstellung", systemImage: "paintpalette") }
            ShortcutSettings()
                .tabItem { Label("Tastenkürzel", systemImage: "keyboard") }
            if AppUpdater.shared.isAvailable {
                UpdateSettings()
                    .tabItem { Label("Updates", systemImage: "arrow.down.circle") }
            }
            if Distribution.isSandboxed {
                // Store-Version: freigegebene Orte (Security-Scoped Bookmarks)
                VolumeAccessSettings()
                    .tabItem { Label("Zugriff", systemImage: "lock.open") }
            }
        }
        .frame(width: 560, height: 520)
    }
}

private struct AppearanceSettings: View {
    @AppStorage(DropShelfController.enabledKey) private var shelfEnabled = false
    @AppStorage(MenuBarController.enabledKey) private var menuBarEnabled = true
    @AppStorage(QuitController.enabledKey) private var quitAfterLastWindow = true
    @AppStorage(DropShelfController.triggerKey) private var shelfTrigger = DropShelfController.Trigger.shake.rawValue
    @Environment(AppSettings.self) private var settings
    @State private var language = AppLanguage.stored
    @State private var askRestart = false

    var body: some View {
        @Bindable var settings = settings
        Form {
            Picker("Sprache", selection: $language) {
                ForEach(AppLanguage.allCases) { Text(verbatim: $0.title).tag($0) }
            }
            .help("Gilt nur für TwinPanes. Wirkt nach einem Neustart der App.")
            .onChange(of: language) {
                language.store()
                // Neustart nur anbieten, wenn sich die laufende Sprache dadurch ändert
                let target: AppLanguage = language == .system
                    ? (Locale.preferredLanguages.first?.hasPrefix("en") == true ? .english : .german)
                    : language
                askRestart = target != AppLanguage.running
            }
            .alert(QuitController.shared.hasActiveJobs
                   ? Text("Die Sprache wechselt beim nächsten Start")
                   : Text("TwinPanes neu starten?"),
                   isPresented: $askRestart) {
                if QuitController.shared.hasActiveJobs {
                    Button("OK") {}
                } else {
                    Button("Jetzt neu starten") { AppLanguage.relaunch() }
                    Button("Später", role: .cancel) {}
                }
            } message: {
                if QuitController.shared.hasActiveJobs {
                    Text("Es laufen noch Aufträge. Beende TwinPanes, wenn sie fertig sind, und öffne es wieder.")
                } else {
                    Text("Die neue Sprache gilt erst nach einem Neustart.")
                }
            }
            Picker("Erscheinungsbild", selection: $settings.appearance) {
                ForEach(AppSettings.Appearance.allCases) { Text($0.title).tag($0) }
            }
            Picker("Schriftgröße der Listen", selection: $settings.listSize) {
                ForEach(AppSettings.ListSize.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            Picker("Layout", selection: $settings.compactLayout) {
                Text("Klassisch (Leisten je Fenster)").tag(false)
                Text("Ruhig (eine Symbolleiste)").tag(true)
            }
            .help("Ruhig: Zurück/Vorwärts, Ansicht und Suche oben in der Fensterleiste für das aktive Fenster; schmale Fensterköpfe")
            Toggle("Funktionstasten-Leiste unten zeigen (F2, F3, F5 …)", isOn: $settings.showActionBar)
            Toggle("Ordnername über jedem Fenster zeigen", isOn: $settings.showPaneTitles)
            Toggle("Knopfleiste für Programme und Skripte zeigen", isOn: $settings.showButtonBar)
            if !Distribution.isAppStore {
                Toggle("Befehlszeile unter den Fenstern zeigen", isOn: $settings.showCommandLine)
            }
            Toggle("Sammelablage unter den Fenstern zeigen", isOn: $settings.showDropStack)
            Toggle("Beim Schließen des letzten Fensters TwinPanes beenden", isOn: $quitAfterLastWindow)
                .help("Zählt nur Fenster mit Dateien, nicht Einstellungen oder Hilfe. Laufen noch Aufträge, fragt TwinPanes vorher. Menüleisten-Symbol und schwebende Ablage verschwinden mit der App – wer sie ohne Fenster nutzen will, schaltet das hier ab.")
            Toggle("TwinPanes-Symbol in der Menüleiste", isOn: $menuBarEnabled)
                .onChange(of: menuBarEnabled) { MenuBarController.shared.apply() }
                .help("Menü mit TwinPanes zeigen, Neuer Tab, Downloads, Favoriten und zuletzt besuchten Ordnern, solange die App läuft.")
            Toggle("Schwebende Ablage (wie Yoink, auch ohne App-Fenster)", isOn: $shelfEnabled)
                .onChange(of: shelfEnabled) { DropShelfController.shared.apply() }
            Picker("Ablage automatisch zeigen:", selection: $shelfTrigger) {
                ForEach(DropShelfController.Trigger.allCases, id: \.self) { trigger in
                    Text(trigger.title).tag(trigger.rawValue)
                }
            }
            .disabled(!shelfEnabled)
            .padding(.leading, 20)
            Toggle("Abwechselnde Zeilenfarben", isOn: $settings.alternatingRows)
            Toggle("Unsichtbare Dateien abgeblendet zeigen", isOn: $settings.showHiddenDimmed)
            Toggle("Leertaste auf Ordnern: Quick Look statt schneller Vorschau", isOn: $settings.folderPreviewUsesQuickLook)
                .help("Quick-Look-Erweiterungen wie XRay durchsuchen den ganzen Ordnerbaum – bei großen Ordnern dauert das. ⇧-Leertaste oder ⌘Y öffnen Quick Look immer.")
            Toggle("Ordner vor den Dateien anzeigen (sonst gemischt einsortiert)", isOn: $settings.foldersFirst)
            Toggle("Von Git ignorierte Objekte ausblenden", isOn: $settings.hideGitIgnored)
                .help("In Git-Projekten: Objekte, die die .gitignore ausschließt (z. B. __pycache__), nicht anzeigen. Sonst erscheinen sie kursiv mit „I“. Unabhängig von unsichtbaren Dateien.")
            Toggle("Beim Start Fenster und Tabs wie beim Beenden wiederherstellen", isOn: $settings.restoreLastSession)
            Toggle("Ordnergrößen berechnen", isOn: $settings.calculateFolderSizes)
                .help("Größe von Ordnern in der Liste anzeigen (im Hintergrund, nur auf lokalen Laufwerken)")

            Section("Farben") {
                HStack {
                    ColorPicker("Markierung des aktiven Fensters", selection: $settings.activeColor, supportsOpacity: false)
                    Button("Standard") { settings.activeColorHex = "" }
                        .disabled(settings.activeColorHex.isEmpty)
                }
                HStack {
                    ColorPicker("Farbe der Ordnernamen", selection: $settings.folderColorBinding, supportsOpacity: false)
                    Button("Standard") { settings.folderColorHex = "" }
                        .disabled(settings.folderColorHex.isEmpty)
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct ShortcutSettings: View {
    @Environment(AppSettings.self) private var settings
    @State private var recording: ShortcutAction?

    var body: some View {
        VStack(spacing: 0) {
            List(ShortcutAction.available) { action in
                HStack {
                    Text(action.title)
                    Spacer()
                    ShortcutRecorder(action: action, recording: $recording)
                    Button("Zurücksetzen", systemImage: "arrow.uturn.backward") { settings.resetShortcut(action) }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .opacity(settings.isCustom(action) ? 1 : 0)
                        .disabled(!settings.isCustom(action))
                        .help("Standard wiederherstellen")
                }
            }
            Divider()
            HStack {
                Text("Feld anklicken und neue Tastenkombination drücken. ⌫ entfernt das Kürzel, Esc bricht ab.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Alle zurücksetzen") { settings.resetAllShortcuts() }
                HelpButton(topic: "tastenkuerzel")
            }
            .padding(10)
        }
    }
}

/// Zeigt das Kürzel; nach Klick wird die nächste Tastenkombination aufgenommen.
private struct ShortcutRecorder: View {
    @Environment(AppSettings.self) private var settings
    let action: ShortcutAction
    @Binding var recording: ShortcutAction?
    @State private var monitor: Any?

    private var isRecording: Bool { recording == action }

    var body: some View {
        Button {
            isRecording ? stop() : start()
        } label: {
            Text(isRecording ? String(localized: "Taste drücken …") : (settings.shortcut(for: action)?.display ?? "–"))
                .monospaced()
                .frame(minWidth: 110)
        }
        .buttonStyle(.bordered)
        .tint(isRecording ? Color.accentColor : nil)
        .onChange(of: recording) { _, new in
            if new != action { removeMonitor() }
        }
        .onDisappear { removeMonitor() }
    }

    private func start() {
        recording = action
        removeMonitor()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let keyCode = event.keyCode
            let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
            let shortcut = Shortcut(event: event)
            MainActor.assumeIsolated {
                if keyCode == 53 {                      // Esc: abbrechen
                    stop()
                } else if (keyCode == 51 || keyCode == 117) && flags.isEmpty {   // ⌫ / Entf: Kürzel entfernen
                    settings.setShortcut(nil, for: action)
                    stop()
                } else if let shortcut {
                    settings.setShortcut(shortcut, for: action)
                    stop()
                }
            }
            return nil   // Taste nicht weiterreichen, solange aufgenommen wird
        }
    }

    private func stop() {
        removeMonitor()
        if recording == action { recording = nil }
    }

    private func removeMonitor() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
