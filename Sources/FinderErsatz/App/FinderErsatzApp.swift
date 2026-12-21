import SwiftUI
import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var browser: BrowserState? {
        didSet {
            QuitController.shared.browser = browser
            openPendingURLs()
        }
    }
    private var keyMonitor: Any?
    /// Ordner/Dateien, die vor dem ersten Fenster ans Dock-Symbol übergeben wurden (siehe DockSupport.swift)
    var pendingOpenURLs: [URL] = []

    /// Links `twinpanes://license?key=…` (Seite twinpanes.com/lizenz) selbst annehmen, bevor SwiftUI
    /// sie bekommt – SwiftUI öffnet für eine fremde URL sonst womöglich ein neues Fenster.
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSAppleEventManager.shared().setEventHandler(self, andSelector: #selector(handleGetURL(_:withReply:)),
                                                     forEventClass: AEEventClass(kInternetEventClass),
                                                     andEventID: AEEventID(kAEGetURL))
    }

    @objc func handleGetURL(_ event: NSAppleEventDescriptor, withReply reply: NSAppleEventDescriptor) {
        guard let text = event.paramDescriptor(forKeyword: AEKeyword(keyDirectObject))?.stringValue,
              let url = URL(string: text) else { return }
        _ = LicenseWindowController.handle(url: url)
    }

    /// Ordner/Dateien bei laufender App („Öffnen mit“, Dock-Symbol) selbst annehmen: SwiftUI ruft zwar
    /// `application(_:open:)` auf, öffnet dazu aber jedes Mal ein weiteres Fenster. Beim Start (vor
    /// `applicationDidFinishLaunching`) läuft es weiter über `application(_:open:)`.
    @objc func handleOpenDocuments(_ event: NSAppleEventDescriptor, withReply reply: NSAppleEventDescriptor) {
        guard let list = event.paramDescriptor(forKeyword: AEKeyword(keyDirectObject))?.coerce(toDescriptorType: DescType(typeAEList)),
              list.numberOfItems > 0 else { return }
        let urls = (1...list.numberOfItems).compactMap { list.atIndex($0)?.fileURLValue }
        application(NSApp, open: urls)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSAppleEventManager.shared().setEventHandler(self, andSelector: #selector(handleOpenDocuments(_:withReply:)),
                                                     forEventClass: AEEventClass(kCoreEventClass),
                                                     andEventID: AEEventID(kAEOpenDocuments))
        MenuOrder.install()
        // ⌘W abfangen, bevor das Standardmenü „Fenster schließen“ greift:
        // schließt nur den aktiven Tab; beim letzten Tab passiert nichts (Beenden mit ⌘Q).
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let handled = MainActor.assumeIsolated { () -> Bool in
                guard let browser = self?.browser, NSApp.keyWindow?.attachedSheet == nil,
                      !StorePurchase.shared.isLocked,
                      // Im Hilfefenster schließt ⌘W das Fenster (normales Verhalten)
                      NSApp.keyWindow == nil || NSApp.keyWindow !== HelpCenter.shared.window else { return false }
                if flags == .command, event.charactersIgnoringModifiers?.lowercased() == "w" {
                    if !browser.closeTab() { NSSound.beep() }
                    return true
                }
                // Kürzel mit ⌥ (z. B. ⌥⌘C „Pfad kopieren“) erkennt das SwiftUI-Menü auf deutscher Tastatur
                // nicht zuverlässig (⌥C ergibt „ç“) – daher hier anhand der Taste ohne Modifier prüfen.
                if flags.contains(.option), let pressed = Shortcut(event: event),
                   pressed == browser.settings.shortcut(for: .copyPath) {
                    browser.copyPathsToPasteboard()
                    return true
                }
                return false
            }
            return handled ? nil : event
        }

        // Nötig, wenn die App per `swift run` ohne .app-Bundle startet.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        // Eigene Tabs statt macOS-Fenster-Tabs (sonst Konflikt mit ⌘T).
        NSWindow.allowsAutomaticWindowTabbing = false
        // TwinPanes-Symbol in der Menüleiste; richtet auch die schwebende Ablage (Sammelablage wie Yoink) ein
        MenuBarController.shared.appDelegate = self
        MenuBarController.shared.apply()
        // Updates (Sparkle): startet nur in der direkten Version mit Schlüssel und Feed im Info.plist
        AppUpdater.shared.start()
        // App-Store-Version: Testzeitraum und Kauf über StoreKit statt Paddle-Lizenz (StorePurchase)
        if Distribution.isAppStore {
            StorePurchase.shared.start()
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { StorePurchase.shared.remindIfNeeded() }
            NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { StorePurchase.shared.remindIfNeeded() }
            }
            return
        }
        if Beta.isBeta {
            // Beta: keine Lizenzprüfung (LicenseManager wird gar nicht erst angelegt, sonst begänne die Testzeit),
            // aber feste Laufzeit – nach dem letzten Tag Hinweis und Beenden
            DispatchQueue.main.async { Beta.checkExpiry() }
            NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { Beta.checkExpiry() }
            }
            return
        }
        // Lizenz: nach dem Testzeitraum Hinweis beim Start und höchstens einmal am Tag
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            LicenseManager.shared.remindIfNeeded()
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { LicenseManager.shared.remindIfNeeded() }
        }
    }

    /// Beenden nach dem letzten *Dateifenster* übernimmt `QuitController` (Einstellungen, Hilfe usw. zählen nicht mit)
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// Laufende Kopier-/Verschiebeaufträge nicht einfach abbrechen: nachfragen
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        QuitController.shared.shouldTerminate()
    }

    func applicationWillTerminate(_ notification: Notification) {
        // Fenster und Tabs für den nächsten Start merken
        browser?.saveLastSession()
        // Temporär entpackte Archive aufräumen.
        try? FileManager.default.removeItem(at: ArchiveService.browseRoot)
    }
}

@main
struct FinderErsatzApp: App {
    /// Muss die erste Eigenschaft bleiben: übernimmt alte Einstellungen, bevor irgendetwas UserDefaults liest.
    private let defaultsMigration: Void = DefaultsMigration.run()
    /// Store-Version (Sandbox): gespeicherte Freigaben öffnen, bevor die Fenster Ordner laden
    private let volumeAccess: Void = VolumeAccess.shared.restore()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var browser = BrowserState()

    var body: some Scene {
        WindowGroup("TwinPanes") {
            ContentView()
                .environment(browser)
                .onAppear { appDelegate.browser = browser }
        }
        .defaultSize(width: 1200, height: 720)
        // Die eigentliche Mindestbreite setzt MainSplitViewController (Seitenleiste + Inhalt + Vorschau-Spalte).
        .windowResizability(.contentMinSize)
        .commands { BrowserCommands(browser: browser, settings: browser.settings) }

        Settings {
            SettingsView()
                .environment(browser.settings)
        }

        // Hilfe (Hilfe → TwinPanes-Hilfe, ⌘?) – Inhalte in Support/Help/<Sprache>/*.md
        Window("TwinPanes-Hilfe", id: HelpCenter.windowID) {
            HelpView()
                .environment(browser.settings)
        }
        .defaultSize(width: 940, height: 660)
        .commandsRemoved()
    }
}

/// Menübefehle. Tastenkürzel kommen aus den Einstellungen (änderbar unter ⌘, → Tastenkürzel).
@MainActor
struct BrowserCommands: Commands {
    let browser: BrowserState
    let settings: AppSettings
    @Environment(\.openWindow) private var openWindow

    /// Hilfefenster öffnen, optional bei einem Thema oder mit Suchbegriff
    private func openHelp(topic: String? = nil, search: String? = nil) {
        HelpCenter.shared.show(topic: topic, search: search)
        openWindow(id: HelpCenter.windowID)
    }

    /// Steht der Cursor in einem Textfeld (z. B. Suche, Umbenennen)?
    private var textEditing: Bool {
        NSApp.keyWindow?.firstResponder is NSText
    }

    /// Store-Version ohne Test/Kauf: Dateibefehle gesperrt (die Fenster zeigen dann nur das Kauffenster)
    private var locked: Bool { StorePurchase.shared.isLocked }

    private func item(_ action: ShortcutAction, _ perform: @escaping () -> Void) -> some View {
        Button(action.title, action: perform)
            .keyboardShortcut(settings.keyboardShortcut(for: action))
            .disabled(locked && !action.worksWhileLocked)
    }

    /// Ein-/Aus-Befehl mit Häkchen im Menü.
    private func toggle(_ action: ShortcutAction, isOn: Binding<Bool>) -> some View {
        Toggle(action.title, isOn: isOn)
            .keyboardShortcut(settings.keyboardShortcut(for: action))
            .disabled(locked)
    }

    var body: some Commands {
        CommandGroup(after: .newItem) {
            item(.newTab) { browser.newTab() }
            // ⌘W wird im AppDelegate abgefangen (sonst schließt das Standardmenü das Fenster).
            Button("Tab schließen (⌘W)") { _ = browser.closeTab() }
            Divider()
            item(.newFolder) { browser.newFolder() }
            item(.newFile) { browser.newFile() }
            Menu("Neu aus Vorlage") {
                ForEach(TemplateStore.shared.templates) { template in
                    Button {
                        browser.newFile(from: template)
                    } label: {
                        Label { Text(verbatim: template.name) } icon: { Image(nsImage: MenuEntry.icon(forFile: template.url.path)) }
                    }
                }
                Divider()
                item(.manageTemplates) { browser.showTemplates = true }
            }
            item(.saveAsTemplate) { browser.saveSelectionAsTemplates() }
        }
        // Bearbeiten-Menü: in Textfeldern normales Text-Verhalten, sonst Dateien (wie im Finder).
        CommandGroup(replacing: .undoRedo) {
            Button(browser.undoTitle ?? String(localized: "Widerrufen")) {
                if textEditing { NSApp.sendAction(Selector(("undo:")), to: nil, from: nil) } else { browser.undo() }
            }
            .keyboardShortcut(settings.keyboardShortcut(for: .undo))
            Button("Wiederholen") { NSApp.sendAction(Selector(("redo:")), to: nil, from: nil) }
                .keyboardShortcut("z", modifiers: [.command, .shift])
        }
        CommandGroup(replacing: .pasteboard) {
            Button("Ausschneiden") { NSApp.sendAction(#selector(NSText.cut(_:)), to: nil, from: nil) }
                .keyboardShortcut("x", modifiers: .command)
            Button(ShortcutAction.copyFiles.title) {
                if textEditing { NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: nil) } else { browser.copySelectionToPasteboard() }
            }
            .keyboardShortcut(settings.keyboardShortcut(for: .copyFiles))
            Button(ShortcutAction.pasteFiles.title) {
                if textEditing { NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: nil) } else { browser.pasteFromPasteboard(move: false) }
            }
            .keyboardShortcut(settings.keyboardShortcut(for: .pasteFiles))
            item(.moveFilesHere) { browser.pasteFromPasteboard(move: true) }
            Divider()
            Button(ShortcutAction.selectAll.title) {
                if textEditing { NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil) } else { browser.selectAll() }
            }
            .keyboardShortcut(settings.keyboardShortcut(for: .selectAll))
            item(.deselectAll) { browser.deselectAll() }
            item(.selectPattern) { browser.showSelectPattern(select: true) }
            item(.deselectPattern) { browser.showSelectPattern(select: false) }
            item(.invertSelection) { browser.invertSelection() }
            item(.selectSameExtension) { browser.selectSameExtension() }
            item(.restoreSelection) { browser.restoreSelection() }
            Divider()
            item(.copyPath) { browser.copyPathsToPasteboard() }
            item(.copyNames) { browser.copyNamesToPasteboard() }
        }
        CommandGroup(after: .textEditing) {
            item(.search) { browser.showSearch() }
            item(.newSmartFolder) { browser.newFinderSearch() }
            item(.saveSearch) { browser.requestSaveSearch() }
        }
        // Ablage: alles, was mit den markierten Objekten geschieht (wie im Finder)
        CommandGroup(after: .newItem) {
            Divider()
            item(.quickLook) { browser.toggleQuickLook() }
            item(.systemQuickLook) { browser.toggleQuickLook(forceSystemPreview: true) }
            item(.viewer) { browser.showViewer() }
            item(.packageContents) { browser.showSelectedPackageContents() }
            Divider()
            item(.copy) { browser.copyToOtherPane() }
            item(.move) { browser.moveToOtherPane() }
            item(.rename) { browser.beginRename() }
            item(.renameInEditor) { browser.showRenameEditor() }
            item(.duplicate) { browser.duplicateSelection() }
            item(.makeAlias) { browser.makeAliasForSelection() }
            item(.addToDropStack) { browser.addSelectionToDropStack() }
            Divider()
            Menu("Archiv") {
                item(.compress) { browser.compressSelection() }
                item(.packArchive) { browser.showPack() }
                item(.listArchive) { browser.listSelectedArchive() }
                item(.extractHere) { browser.extractSelection(toOtherPane: false) }
                item(.extractToOther) { browser.extractSelection(toOtherPane: true) }
            }
            item(.splitFile) { browser.showSplit() }
            item(.joinFiles) { browser.joinSelectedParts() }
            Divider()
            item(.getInfo) { browser.showInfo() }
            item(.changeAttributes) { browser.showAttributes() }
            item(.reveal) { browser.revealInFinder() }
            item(.terminal) { browser.openTerminal() }
            Divider()
            item(.trash) { browser.trashOrPutBack() }
            item(.deleteImmediately) { browser.deleteSelectionImmediately() }
            if !Distribution.isAppStore {   // Store: kein Papierkorb in der App (siehe SidebarView)
                item(.putBack) { browser.putBackSelection() }
                item(.emptyTrash) { browser.emptyTrash() }
            }
        }
        // Werkzeuge: untersuchen, vergleichen, abgleichen
        CommandMenu("Werkzeuge") {
            item(.compareFolders) { browser.showCompare() }
            item(.markDifferences) { browser.markDifferences() }
            item(.compareFiles) { browser.showFileCompare() }
            item(.findDuplicates) { browser.showDuplicates() }
            item(.sizeBrowser) { browser.showSizeBrowser() }
            item(.checksums) { browser.showChecksums() }
            Divider()
            item(.actionLog) { browser.showActionLog = true }
        }
        CommandMenu("Gehe zu") {
            item(.recents) { browser.showRecents() }
            if !Distribution.isAppStore {   // Store: kein Papierkorb in der App (siehe SidebarView)
                item(.showTrash) { browser.showTrash() }
            }
            item(.goToFolder) { browser.showGoToFolder() }
            item(.connectServer) {
                NotificationCenter.default.post(name: .connectToServer, object: nil)
            }
            item(.connectRemote) { browser.showRemoteConnections = true }
            Divider()
            item(.back) { browser.activePane.goBack() }
            item(.forward) { browser.activePane.goForward() }
            item(.up) { browser.activePane.goUp() }
            Divider()
            item(.switchPane) { browser.toggleActivePane() }
            item(.nextTab) { browser.nextTab() }
            item(.previousTab) { browser.previousTab() }
            item(.syncPanes) { browser.syncOtherPane() }
            toggle(.syncBrowsing, isOn: Binding(get: { browser.syncBrowsing },
                                                set: { _ in browser.toggleSyncBrowsing() }))
            item(.swapPanes) { browser.swapPanes() }
            Divider()
            item(.favoritesMenu) { browser.showFavoritesMenu() }
            item(.addFavorite) { browser.addSelectionToFavorites() }
        }
        CommandGroup(after: .toolbar) {
            item(.viewList) { browser.setViewMode(.list) }
            item(.viewBrief) { browser.setViewMode(.brief) }
            item(.viewIcons) { browser.setViewMode(.icons) }
            item(.viewColumns) { browser.setViewMode(.columns) }
            item(.viewGallery) { browser.setViewMode(.gallery) }
            item(.viewTree) { browser.setViewMode(.tree) }
            Divider()
            item(.toggleSidebar) { MainSplitViewController.current?.toggleSidebarFromMenu() }
            toggle(.toggleInspector, isOn: Bindable(browser).showInspector)
            toggle(.togglePanePreview, isOn: Bindable(browser).showPanePreview)
            Divider()
            item(.toggleHidden) { browser.activePane.toggleHidden() }
            toggle(.foldersFirst, isOn: Bindable(browser.settings).foldersFirst)
            toggle(.hideGitIgnored, isOn: Bindable(browser.settings).hideGitIgnored)
            item(.quickFilter) {
                let pane = browser.activePane
                if pane.isQuickFilterVisible { pane.closeQuickFilter() } else { pane.isQuickFilterVisible = true }
            }
            item(.branchView) { browser.activePane.toggleBranchView() }
            item(.showOnlySelected) { browser.toggleShowOnlySelected() }
            Divider()
            toggle(.toggleButtonBar, isOn: Bindable(browser.settings).showButtonBar)
            toggle(.toggleDropStack, isOn: Bindable(browser.settings).showDropStack)
            item(.toggleDropShelf) {
                if !DropShelfController.isEnabled {
                    UserDefaults.standard.set(true, forKey: DropShelfController.enabledKey)
                    DropShelfController.shared.apply()
                }
                DropShelfController.shared.toggle()
            }
            if !Distribution.isAppStore {
                item(.commandLine) { browser.focusCommandLine() }
            }
            item(.reload) { browser.reloadAll() }
        }
        // Fenster-Menü: Arbeitsbereiche (beide Fenster mit Tabs sichern und laden), die ersten neun mit ⌃⌘1–9
        CommandGroup(after: .windowArrangement) {
            Divider()
            Menu("Arbeitsbereiche") {
                ForEach(Array(WorkspaceStore.shared.items.enumerated()), id: \.element.id) { index, workspace in
                    if index < 9 {
                        Button(workspace.name) { browser.loadWorkspace(workspace) }
                            .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: [.control, .command])
                    } else {
                        Button(workspace.name) { browser.loadWorkspace(workspace) }
                    }
                }
                if !WorkspaceStore.shared.items.isEmpty { Divider() }
                item(.saveWorkspace) { browser.requestSaveWorkspace() }
                item(.manageWorkspaces) { browser.showWorkspaces = true }
            }
        }
        // Über TwinPanes: in der Beta mit „Version 1.0 Beta 1“ und Laufzeit (sonst Standardfenster)
        CommandGroup(replacing: .appInfo) {
            Button("Über TwinPanes") { Beta.showAboutPanel() }
        }
        // App-Menü: Lizenz (nur direkte Version, die App-Store-Version verkauft Apple; nicht in der Beta)
        CommandGroup(after: .appInfo) {
            if !Distribution.isAppStore && !Beta.isBeta {
                item(.license) { LicenseWindowController.shared.show() }
            }
            // App-Store-Version: Test und Kauf (StoreKit); nach dem Kauf nicht mehr nötig
            if StorePurchase.applies && !StorePurchase.shared.isPurchased {
                Button("TwinPanes kaufen …") { StorePurchaseWindowController.shared.show() }
            }
            // Updates über Sparkle (nur direkte Version, nur mit Schlüssel im Info.plist)
            if AppUpdater.shared.isAvailable {
                item(.checkForUpdates) { AppUpdater.shared.checkForUpdates() }
                    .disabled(!AppUpdater.shared.canCheck)
            }
        }
        // Ersetzt den Standardeintrag („Hilfe für TwinPanes ist nicht verfügbar“)
        CommandGroup(replacing: .help) {
            item(.help) { openHelp() }
            Button("Tastenkürzel-Übersicht") { openHelp(topic: "tastenkuerzel") }
            Button("Erste Schritte") { openHelp(topic: "erste-schritte") }
            Button("Probleme lösen") { openHelp(topic: "probleme") }
            // Beide Ausgaben; die Store-Version zeigt nur ihre eigenen Einträge (`@nur store` im Hilfethema)
            Button("Versionsverlauf") { openHelp(topic: "versionsverlauf") }
            Divider()
            item(.feedback) { Feedback.compose() }
            item(.problemReport) { ProblemReportWindowController.shared.show() }
            Divider()
            if ShortcutAction.website.isAvailable {
                item(.website) { WebLinks.open(WebLinks.website) }
                item(.blog) { WebLinks.open(WebLinks.blog) }
            }
            item(.forum) { WebLinks.open(WebLinks.forum) }
            Divider()
            Menu("Diagnose") {
                diagnosticItems
            }
        }
    }

    /// Diagnose-Werkzeuge für Fehlerberichte (Ausgabe in die Zwischenablage)
    @ViewBuilder
    private var diagnosticItems: some View {
        Menu("Layout-Test (Teile abschalten)") {
            Toggle("Fensterkopf aus", isOn: Bindable(browser).debugHideHeader)
            Toggle("Pfadleiste aus", isOn: Bindable(browser).debugHidePathBar)
            Toggle("Ansicht-Auswahl aus", isOn: Bindable(browser).debugHideViewPicker)
            Toggle("Statuszeile aus", isOn: Bindable(browser).debugHideStatus)
            Toggle("Aktionsleiste/Aufträge aus", isOn: Bindable(browser).debugHideBottomBars)
            Toggle("HStack statt HSplitView", isOn: Bindable(browser).debugPlainPaneStack)
            Toggle("Ohne VSplitView (Vorschau unten aus)", isOn: Bindable(browser).debugNoVSplit)
        }
        Button("Such-Diagnose kopieren") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(browser.searchDiagnosticReport(), forType: .string)
            browser.flash("Such-Diagnose in der Zwischenablage")
        }
        Button("Kopier-Diagnose kopieren") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(TransferLog.shared.report, forType: .string)
            browser.flash("Kopier-Diagnose in der Zwischenablage")
        }
        Button("Layout-Diagnose kopieren") {
            let report = MainSplitViewController.diagnosticReport()
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(report, forType: .string)
            browser.flash("Layout-Diagnose in der Zwischenablage")
        }
    }
}

extension Notification.Name {
    /// Öffnet den Dialog „Mit Server verbinden“ in der Seitenleiste.
    static let connectToServer = Notification.Name("connectToServer")
}

// MARK: AppleScript (für Hookmark: „selected paths“, „current folder“)
// Direkt an NSApplication, damit Cocoa Scripting die Werte per KVC findet
// (der von SwiftUI eingesetzte App-Delegate ist ein Proxy und leitet KVC nicht zuverlässig weiter).
extension NSApplication {
    /// Ausgewählte Objekte im aktiven Fenster; ohne Auswahl der aktuelle Ordner.
    @objc var selectedPaths: [String] {
        guard let browser = BrowserState.current else { return [] }
        let selected = browser.activePane.selectedItems.map(\.url.path)
        return selected.isEmpty ? [browser.activePane.currentURL.path] : selected
    }

    @objc var currentFolderPath: String {
        BrowserState.current?.activePane.currentURL.path ?? ""
    }

    /// Diagnose: `osascript -e 'tell application "/Applications/TwinPanes.app" to get debug info'`
    @objc var scriptingDebugInfo: String {
        guard let browser = BrowserState.current else { return "BrowserState.current = nil (Fenster noch nicht erschienen?)" }
        let pane = browser.activePane
        return "aktiv: \(browser.activeSide == .left ? "links" : "rechts"), Ordner: \(pane.currentURL.path), "
            + "Objekte: \(pane.items.count), ausgewählt: \(pane.selection.count), Fenster: \(NSApp.windows.count)"
    }
}
