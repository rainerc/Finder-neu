import Foundation
import AppKit
import Observation
import UniformTypeIdentifiers

enum PaneSide: Hashable { case left, right }

/// Dialog vor dem Kopieren/Verschieben (F5/F6): Ziel und ggf. neuer Name sind änderbar.
struct BatchRenameRequest: Identifiable {
    let id = UUID()
    let items: [FileItem]
}

/// „Dateien nach Inhalt vergleichen“
struct FileCompareRequest: Identifiable {
    let id = UUID()
    let left: URL
    let right: URL
}

/// „Doppelte Dateien suchen“: Startordner
struct DuplicatesRequest: Identifiable {
    let id = UUID()
    let folders: [URL]
}

/// „Verzeichnisse vergleichen“: die beiden Ordner der Fenster
struct CompareRequest: Identifiable {
    let id = UUID()
    let left: URL
    let right: URL
}

struct TransferRequest: Identifiable {
    let id = UUID()
    let sources: [URL]
    let move: Bool
    var destinationPath: String
    var newName: String

    var isSingle: Bool { sources.count == 1 }
}

/// Rückfrage, wenn im Ziel schon Objekte mit gleichem Namen liegen.
struct ConflictRequest: Identifiable {
    let id = UUID()
    let title: String
    let items: [TransferItem]
    let conflictNames: [String]
}

enum ConflictResolution: Hashable { case replace, skip, keepBoth }

/// Gesamtzustand: zwei Seiten mit Tabs, eine davon aktiv.
@MainActor
@Observable
final class BrowserState {
    var left: PaneGroup
    var right: PaneGroup
    var activeSide: PaneSide = .left
    let favorites = FavoritesStore()
    let smartFolders = SmartFolderStore()
    let operations = FileOperationQueue()
    let network = NetworkBrowser()
    let settings = AppSettings()

    /// Fehlermeldung für einen Alert im Hauptfenster.
    var alertMessage: String?

    /// Umbenennen-Dialog
    var renameTarget: FileItem?
    /// Gerade per „Neue Datei“ angelegt und im Umbenennen-Dialog: „Abbrechen“ entfernt sie wieder
    @ObservationIgnored var freshlyCreatedURL: URL?
    var renameText = ""

        /// Stapel-Umbenennen (mehrere Objekte)
    var batchRenameRequest: BatchRenameRequest?

    /// Kopieren/Verschieben-Dialog und Konfliktabfrage und Konfliktabfrage
    var transferRequest: TransferRequest?
    var conflictRequest: ConflictRequest?

    /// Widerrufen (⌘Z)
    private(set) var undoStack: [UndoableAction] = []
    var undoTitle: String? { undoStack.last.map { "Widerrufen: \($0.title)" } }

    /// „Gehe zu Ordner“ (⇧⌘G)
    var goToFolderVisible = false
    var goToFolderPath = ""

    /// Informationsfenster (⌘I)
    var infoItem: FileItem?

    /// Kurze Rückmeldung in der Aktionsleiste, z. B. „Pfad kopiert“.
    private(set) var flashMessage: String?
    @ObservationIgnored private var flashToken = UUID()

    // Layout-Test (Hilfe → Layout-Test): Teile abschalten, um Ruckeln beim Verkleinern einzugrenzen. Nicht gespeichert.
    var debugHideHeader = false
    var debugHidePathBar = false
    var debugHideViewPicker = false
    var debugHideStatus = false
    var debugHideBottomBars = false
    var debugPlainPaneStack = false
    var debugNoVSplit = false

    var debugFlagsDescription: String {
        let flags: [(Bool, String)] = [
            (debugHideHeader, "Fensterkopf aus"), (debugHidePathBar, "Pfadleiste aus"),
            (debugHideViewPicker, "Ansicht-Auswahl aus"), (debugHideStatus, "Statuszeile aus"),
            (debugHideBottomBars, "Aktionsleiste/Aufträge aus"), (debugPlainPaneStack, "HStack statt HSplitView"),
            (debugNoVSplit, "ohne VSplitView"),
        ]
        let active = flags.filter { $0.0 }.map { $0.1 }
        return active.isEmpty ? String(localized: "keine") : active.joined(separator: ", ")
    }

    /// Mindestbreite des Fensterinhalts (Seitenleiste + 500 + Vorschau-Spalte), gesetzt von `MainSplitViewController`.
    /// Läuft über SwiftUI (`ContentView.frame(minWidth:)`), weil SwiftUI `contentMinSize` sonst mit eigenem Wert überschreibt.
    var layoutMinWidth: CGFloat = 660

    /// Vorschau-Spalte rechts (⇧⌘P), zeigt das ausgewählte Objekt des aktiven Fensters.
    var showInspector = UserDefaults.standard.bool(forKey: "showInspector") {
        didSet { UserDefaults.standard.set(showInspector, forKey: "showInspector") }
    }

    /// Vorschaubereich unten in beiden Dateifenstern (⌃⌘P).
    var showPanePreview = UserDefaults.standard.bool(forKey: "showPanePreview") {
        didSet { UserDefaults.standard.set(showPanePreview, forKey: "showPanePreview") }
    }


    /// Für AppleScript: das im Fenster angezeigte BrowserState. Wird in `ContentView.onAppear` gesetzt –
    /// nicht im init, weil SwiftUI den `@State`-Startwert mehrfach erzeugen kann (die Extra-Instanzen verschwinden wieder).
    static weak var current: BrowserState?

    init() {
        let home = UserHome.url
        left = PaneGroup(url: home)
        right = PaneGroup(url: home.appending(path: "Downloads"))
        settings.onFolderSizeSettingChanged = { [weak self] in self?.reloadAll() }
        settings.onSortSettingChanged = { [weak self] in
            guard let self else { return }
            for pane in left.tabs + right.tabs { pane.resort() }
        }
        operations.onFinish = { [weak self] error in
            TransferLog.shared.add("Auftrag beendet: \(error ?? "ohne Fehler")")
            if let error { ActionLog.shared.add("Fehler", details: [error], isError: true) }
            if let error { self?.alertMessage = error }
            self?.reloadAll()
        }
        // Fenster und Tabs vom letzten Beenden (Einstellung, Standard an)
        restoreLastSessionIfWanted()
    }

    func group(_ side: PaneSide) -> PaneGroup { side == .left ? left : right }
    func pane(_ side: PaneSide) -> PaneState { group(side).current }

    /// Erstes ausgewähltes Objekt im aktiven Fenster, sonst dessen Ordner.
    /// Wird dem Fenster als „Dokument“ gemeldet (representedURL → AXDocument),
    /// damit Hookmark & Co. es ohne eigenes Skript erkennen.
    var focusedItemURL: URL {
        activePane.selectedItems.first?.url ?? activePane.currentURL
    }

    var activeGroup: PaneGroup { group(activeSide) }
    var activePane: PaneState { activeGroup.current }
    var otherPane: PaneState { group(activeSide == .left ? .right : .left).current }

    func toggleActivePane() { activeSide = activeSide == .left ? .right : .left }

    func syncOtherPane() { otherPane.navigate(to: activePane.currentURL) }

    func swapPanes() {
        let oldLeft = left
        left = right
        right = oldLeft
    }

    func reloadAll() {
        left.current.reload()
        right.current.reload()
    }

    // MARK: Tabs

    func newTab() { activeGroup.newTab() }

    /// Schließt den aktiven Tab. Der letzte Tab einer Seite bleibt offen (Rückgabe `false`).
    @discardableResult
    func closeTab() -> Bool {
        activeGroup.close(activeGroup.selectedID)
    }

    func nextTab() { activeGroup.selectNext() }
    func previousTab() { activeGroup.selectPrevious() }

    /// Öffnet einen Ordner in einem neuen Tab der aktiven Seite.
    func openInNewTab(_ url: URL) { activeGroup.newTab(url: url) }

    // MARK: Öffnen, Schnellansicht, Terminal

    func open(_ item: FileItem, in pane: PaneState) {
        if item.isBrowsableFolder {
            pane.navigate(to: item.url)
        } else if item.isAlias {
            openAlias(item, in: pane)
        } else if ArchiveService.isArchive(item.url) {
            // Wie im Finder: Doppelklick entpackt neben das Archiv (Durchsehen über das Kontextmenü)
            extractArchives([item.url], toOtherPane: false)
        } else {
            NSWorkspace.shared.open(item.url)
        }
    }

    /// Alias/Symlink: Ordner im selben Fenster öffnen (wie im Finder), Dateien mit ihrer App.
    /// Neu aufgelöst, weil das Original seit dem Laden verschoben oder gelöscht sein kann.
    private func openAlias(_ item: FileItem, in pane: PaneState) {
        if let folder = FileItem.resolvedFolder(ofAlias: item.url) {
            pane.navigate(to: folder)
        } else if FileItem.resolveAlias(item.url) != nil {
            NSWorkspace.shared.open(item.url)
        } else {
            let alert = NSAlert()
            alert.messageText = String(localized: "Das Original von „\(item.name)“ wurde nicht gefunden.")
            alert.informativeText = String(localized: "Es wurde vielleicht gelöscht oder verschoben, oder es liegt auf einem Volume, das gerade nicht verbunden ist.")
            alert.addButton(withTitle: String(localized: "OK"))
            alert.addButton(withTitle: String(localized: "Im Finder öffnen"))
            if alert.runModal() == .alertSecondButtonReturn {
                // Der Finder kann Volumes einhängen und bietet „Neues Original wählen“ an
                NSWorkspace.shared.open(item.url)
            }
        }
    }

    /// Öffnet eine Datei mit der Standard-App (auch Archive, statt sie zu durchsuchen).
    func openWithDefaultApp(_ urls: [URL]) {
        urls.forEach { NSWorkspace.shared.open($0) }
    }

    // MARK: Suche, Ansicht

    func showSearch() {
        activePane.isSearchBarVisible = true
    }

    func setViewMode(_ mode: ViewMode) {
        activePane.viewMode = mode
    }

    // MARK: Archive

    /// Komprimiert die Auswahl als ZIP in den aktuellen Ordner.
    func compressSelection() {
        activePane.rememberSelection()
        let pane = activePane
        let sources = pane.selectedItems.map(\.url)
        guard !sources.isEmpty else { return }
        let name = sources.count == 1 ? "\(sources[0].lastPathComponent).zip" : String(localized: "Archiv") + ".zip"
        // Neben die Objekte, auch wenn sie in einem aufgeklappten Unterordner liegen (wie ⌃F5 „Packen“)
        let parents = Set(sources.map { $0.deletingLastPathComponent().normalizedFileURL })
        let folder = parents.count == 1 ? parents.first! : pane.currentURL
        let archive = FileService.uniqueURL(for: name, in: folder)
        operations.enqueue(title: String(localized: "Komprimieren: \(archive.lastPathComponent)"), onSuccess: {
            pane.reload()
            pane.selection = [archive.normalizedFileURL]
        }) { _ in
            try ArchiveService.compress(sources, to: archive)
        }
    }

    /// Entpackt ausgewählte Archive in je einen eigenen Ordner – hier oder im anderen Fenster.
    func extractSelection(toOtherPane: Bool) {
        let archives = activePane.selectedItems.map(\.url).filter(ArchiveService.isArchive)
        guard !archives.isEmpty else {
            alertMessage = String(localized: "Bitte ein Archiv auswählen (zip, tar.gz, 7z, rar …).")
            return
        }
        extractArchives(archives, toOtherPane: toOtherPane)
    }

    func extractArchives(_ archives: [URL], toOtherPane: Bool) {
        for archive in archives {
            // „Hier“ = neben dem Archiv, auch in einem aufgeklappten Unterordner
            let target = toOtherPane ? otherPane.currentURL : archive.deletingLastPathComponent()
            var password: String?
            if ArchiveService.isEncryptedZip(archive) {
                guard let entered = Self.askArchivePassword(for: archive) else { continue }
                password = entered
            }
            let folder = FileService.uniqueURL(for: ArchiveService.baseName(of: archive), in: target)
            let archivePassword = password
            operations.enqueue(title: String(localized: "Entpacken: \(archive.lastPathComponent)")) { _ in
                try ArchiveService.extract(archive, to: folder, password: archivePassword)
            }
        }
    }

    /// Passwort für eine verschlüsselte ZIP-Datei; nil = abgebrochen
    static func askArchivePassword(for archive: URL) -> String? {
        let alert = NSAlert()
        alert.messageText = String(localized: "Passwort für „\(archive.lastPathComponent)“")
        alert.informativeText = String(localized: "Das Archiv ist mit einem Passwort geschützt.")
        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        alert.accessoryView = field
        alert.addButton(withTitle: String(localized: "Entpacken"))
        alert.addButton(withTitle: String(localized: "Abbrechen"))
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn, !field.stringValue.isEmpty else { return nil }
        return field.stringValue
    }

    /// „Archiv wie Ordner öffnen“: entpackt eine temporäre Kopie und zeigt sie an.
    func browseArchive(_ archive: URL, in pane: PaneState) {
        var password: String?
        if ArchiveService.isEncryptedZip(archive) {
            guard let entered = Self.askArchivePassword(for: archive) else { return }
            password = entered
        }
        let folder = ArchiveService.browseFolder(for: archive)
        let archivePassword = password
        operations.enqueue(title: String(localized: "Öffne Archiv: \(archive.lastPathComponent)"), onSuccess: {
            pane.navigate(to: folder)
        }) { _ in
            try ArchiveService.extract(archive, to: folder, password: archivePassword)
        }
    }

    /// Leertaste: bei genau einem Ordner die eigene, schnelle Ordnervorschau (XRay & Co. durchsuchen den ganzen Baum
    /// und brauchen bei großen Ordnern sehr lange), sonst Quick Look. `forceSystemPreview` (⇧-Leertaste, ⌘Y) = immer Quick Look.
    func toggleQuickLook(forceSystemPreview: Bool = false) {
        if folderPreviewURL != nil { folderPreviewURL = nil; return }
        let selected = activePane.selectedItems
        if !forceSystemPreview, !settings.folderPreviewUsesQuickLook, !QuickLookController.shared.isVisible,
           selected.count == 1, selected[0].isBrowsableFolder {
            folderPreviewURL = selected[0].url
            return
        }
        QuickLookController.shared.toggle(selected.map(\.url))
    }

    /// Eigene Ordnervorschau (Leertaste auf Ordner).
    var folderPreviewURL: URL?

    func openTerminal() {
        let folder = activePane.selectedItems.lazy.compactMap(\.folderTarget).first ?? activePane.currentURL
        AppLauncher.openTerminal(at: folder)
    }

    // MARK: Kopieren / Verschieben

    func copyToOtherPane() { prepareTransfer(move: false) }
    func moveToOtherPane() { prepareTransfer(move: true) }

    private func prepareTransfer(move: Bool) {
        if remoteTransfer(move: move) { return }
        activePane.rememberSelection()
        let urls = activePane.selectedItems.map(\.url)
        guard !urls.isEmpty else { return }
        transferRequest = TransferRequest(
            sources: urls,
            move: move,
            destinationPath: otherPane.currentURL.path,
            newName: urls.count == 1 ? urls[0].lastPathComponent : ""
        )
    }

    /// Bestätigung aus dem F5/F6-Dialog.
    func confirmTransfer(_ request: TransferRequest) {
        transferRequest = nil
        let path = UserHome.expandTilde(request.destinationPath)
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else {
            alertMessage = String(localized: "Der Zielordner „\(path)“ existiert nicht.")
            return
        }
        let folder = URL(filePath: path).normalizedFileURL
        let name = request.newName.trimmingCharacters(in: .whitespaces)
        let items = request.sources.map { source in
            let targetName = request.isSingle && !name.isEmpty ? name : source.lastPathComponent
            return TransferItem(source: source, destination: folder.appending(path: targetName), move: request.move)
        }
        if items.contains(where: { $0.source.normalizedFileURL == $0.destination.normalizedFileURL }) {
            alertMessage = String(localized: "Quelle und Ziel sind identisch.")
            return
        }
        let verb = request.move ? String(localized: "Verschieben") : String(localized: "Kopieren")
        // Der F5/F6-Dialog schließt gerade noch – ein sofort danach gesetztes zweites Sheet
        // (Überschreiben-Dialog) zeigt SwiftUI sonst nicht an.
        enqueue(title: String(localized: "\(verb) nach „\(folder.lastPathComponent)“"), items: items, afterSheet: true)
    }

    /// Quellen, die sich sinnvoll in `folder` ablegen lassen: nicht schon darin, nicht der Ordner selbst
    /// und kein Ordner, der `folder` enthält.
    static func droppableSources(_ urls: [URL], into folder: URL) -> [URL] {
        let folder = folder.normalizedFileURL
        return urls.map(\.normalizedFileURL).filter { source in
            source.deletingLastPathComponent().normalizedFileURL != folder
                && source != folder
                && !folder.path.hasPrefix(source.path + "/")
        }
    }

    /// Ob beim Ablegen verschoben wird – wie im Finder: ⌥ kopiert, ⌘ verschiebt,
    /// sonst gleiches Volume → verschieben, anderes Volume → kopieren.
    static func dropMoves(_ source: URL, to folder: URL, modifiers: NSEvent.ModifierFlags = NSEvent.modifierFlags) -> Bool {
        if modifiers.contains(.option) { return false }
        if modifiers.contains(.command) { return true }
        return FileService.sameVolume(source, folder)
    }

    /// Drag & Drop in einen bestimmten Ordner (aktueller Ordner oder Ordnerzeile/Alias in der Liste).
    /// `copyOnly`: die Quelle erlaubt nur Kopieren.
    @discardableResult
    func drop(_ urls: [URL], intoFolder folder: URL, copyOnly: Bool = false) -> Bool {
        let folder = folder.normalizedFileURL
        let sources = Self.droppableSources(urls, into: folder)
        guard !sources.isEmpty else { return false }
        let modifiers = NSEvent.modifierFlags
        let items = sources.map {
            TransferItem(source: $0, destination: folder.appending(path: $0.lastPathComponent),
                         move: !copyOnly && Self.dropMoves($0, to: folder, modifiers: modifiers))
        }
        enqueue(title: String(localized: "Ablegen in „\(folder.lastPathComponent)“"), items: items)
        return true
    }

    /// Prüft auf Namenskonflikte und startet den Auftrag – oder fragt vorher nach.
    func enqueue(title: String, items: [TransferItem], afterSheet: Bool = false) {
        let conflicts = items.filter { FileManager.default.fileExists(atPath: $0.destination.path) }
        let log = TransferLog.shared
        log.add("Auftrag „\(title)“: \(items.count) Objekt(e), \(conflicts.count) Konflikt(e)")
        if conflicts.isEmpty {
            enqueueRecordingUndo(title: title, items: items)
            return
        }
        for item in conflicts {
            log.add("  Konflikt: neu \(TransferLog.describe(item.source)) → vorhanden \(TransferLog.describe(item.destination))")
        }
        let request = ConflictRequest(title: title, items: items,
                                      conflictNames: conflicts.map(\.destination.lastPathComponent))
        // Immer einen Moment später zeigen: direkt nach einem anderen Sheet (F5/F6-Dialog) oder
        // während eines Drag & Drop verwirft SwiftUI das Sheet sonst.
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(afterSheet ? 450 : 80))
            log.add("  Überschreiben-Dialog wird gezeigt")
            self?.conflictRequest = request
        }
    }

    func resolveConflicts(_ resolution: ConflictResolution) {
        resolveConflicts { _ in resolution }
    }

    /// Je Konflikt eigene Entscheidung (Überschreiben-Dialog: pro Zeile wählbar)
    func resolveConflicts(_ choice: (TransferItem) -> ConflictResolution) {
        guard let request = conflictRequest else {
            TransferLog.shared.add("  Fortfahren ohne offenen Auftrag – nichts zu tun")
            return
        }
        conflictRequest = nil
        let fm = FileManager.default
        let items: [TransferItem] = request.items.compactMap { item in
            guard fm.fileExists(atPath: item.destination.path) else { return item }
            var resolved = item
            let decision = choice(item)
            TransferLog.shared.add("  Entscheidung \(item.destination.lastPathComponent): \(decision)")
            switch decision {
            case .replace:
                resolved.replaceExisting = true
            case .skip:
                return nil
            case .keepBoth:
                resolved.destination = FileService.uniqueURL(
                    for: item.destination.lastPathComponent,
                    in: item.destination.deletingLastPathComponent()
                )
            }
            return resolved
        }
        guard !items.isEmpty else {
            flash("Nichts kopiert – alle Objekte übersprungen")
            return
        }
        enqueueRecordingUndo(title: request.title, items: items)
    }

    /// Startet Kopieren/Bewegen und merkt sich danach, wie es rückgängig zu machen ist.
    private func enqueueRecordingUndo(title: String, items: [TransferItem]) {
        operations.enqueue(title: title, items: items, onSuccess: { [weak self] in
            let moved = items.filter(\.move).map { (from: $0.source, to: $0.destination) }
            let created = items.filter { !$0.move }.map(\.destination)
            if !moved.isEmpty { self?.recordUndo(.moved(moved), logTitle: String(localized: "\(title) – bewegt (\(moved.count))")) }
            if !created.isEmpty { self?.recordUndo(.created(created), logTitle: String(localized: "\(title) – kopiert (\(created.count))")) }
        })
    }

    // MARK: Verzeichnisse vergleichen

    var compareRequest: CompareRequest?

    func showCompare() {
        let left = pane(.left), right = pane(.right)
        guard left.currentURL != right.currentURL else {
            alertMessage = String(localized: "Beide Fenster zeigen denselben Ordner – zum Vergleichen im anderen Fenster einen anderen Ordner öffnen.")
            return
        }
        compareRequest = CompareRequest(left: left.currentURL, right: right.currentURL)
    }

    var fileCompareRequest: FileCompareRequest?
    var duplicatesRequest: DuplicatesRequest?

    /// Zwei Dateien nebeneinander vergleichen: zwei ausgewählte im aktiven Fenster, sonst je eine pro Fenster,
    /// sonst die ausgewählte Datei und die gleichnamige im anderen Fenster.
    func showFileCompare() {
        let active = activePane.selectedItems.filter { !$0.isBrowsableFolder }
        let other = otherPane.selectedItems.filter { !$0.isBrowsableFolder }
        var pair: (URL, URL)?
        if active.count == 2 {
            pair = (active[0].url, active[1].url)
        } else if active.count == 1, other.count == 1 {
            pair = activeSide == .left ? (active[0].url, other[0].url) : (other[0].url, active[0].url)
        } else if active.count == 1 {
            let twin = otherPane.currentURL.appending(path: active[0].name)
            if FileManager.default.fileExists(atPath: twin.path) {
                pair = activeSide == .left ? (active[0].url, twin) : (twin, active[0].url)
            }
        }
        guard let pair else {
            alertMessage = String(localized: "Zum Vergleichen zwei Dateien auswählen – beide im aktiven Fenster oder je eine links und rechts.")
            return
        }
        fileCompareRequest = FileCompareRequest(left: pair.0, right: pair.1)
    }

    /// Doppelte Dateien im aktiven Fenster suchen (bei unterschiedlichen Ordnern auch im anderen)
    func showDuplicates() {
        var folders = [activePane.currentURL]
        if otherPane.currentURL != activePane.currentURL { folders.append(otherPane.currentURL) }
        duplicatesRequest = DuplicatesRequest(folders: folders)
    }

    /// Ausgewählte Dateien in den Papierkorb (widerrufbar) – z. B. aus „Doppelte Dateien“
    func trash(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        // Volumes ohne Papierkorb (SMB-Freigaben wie FRITZ.NAS, manche USB-Sticks): wie der Finder
        // anschließend fragen, ob sofort gelöscht werden soll.
        var withoutTrash: [URL] = []
        var protected: [URL] = []
        run {
            var pairs: [(original: URL, inTrash: URL)] = []
            defer { if !pairs.isEmpty { recordUndo(.trashed(pairs)) } }
            for url in urls {
                do {
                    if let inTrash = try FileService.trash(url) { pairs.append((original: url, inTrash: inTrash)) }
                } catch let error where FileService.isNoTrashError(error, for: url) {
                    withoutTrash.append(url)
                } catch let error where FileService.isPermissionError(error) {
                    protected.append(url)
                }
            }
        }
        if !protected.isEmpty { trashProtected(protected) }
        if !withoutTrash.isEmpty { offerImmediateDelete(withoutTrash) }
    }

    /// Objekte ohne Schreibrecht (z. B. App-Store-Apps, die root gehören) wie im Finder mit
    /// Administrator-Passwort in den Papierkorb – über den Finder selbst. Nicht widerrufbar in der App,
    /// „Zurücklegen“ im Finder geht.
    private func trashProtected(_ urls: [URL]) {
        if Distribution.isAppStore {
            let ownApps = urls.filter(FileService.needsAppManagement)
            let others = urls.filter { !ownApps.contains($0) }
            if !ownApps.isEmpty { offerAppManagement(ownApps) }
            if !others.isEmpty { offerFinderForProtected(others) }
            return
        }
        let result = FileService.trashViaFinder(urls)
        if let message = result.message {
            alertMessage = message
            ActionLog.shared.add("Fehler", details: urls.map(\.path) + [message], isError: true)
        } else if result.cancelled {
            flash(String(localized: "Nicht in den Papierkorb gelegt: Passwortabfrage abgebrochen"))
        } else {
            ActionLog.shared.add("In den Papierkorb (über den Finder, mit Administrator-Rechten)", details: urls.map(\.path))
            flash(urls.count == 1
                  ? String(localized: "„\(urls[0].lastPathComponent)“ über den Finder in den Papierkorb gelegt")
                  : String(localized: "\(urls.count) Objekte über den Finder in den Papierkorb gelegt"))
        }
        reloadAll()
    }

    /// Store-Version: eigene Apps darf TwinPanes selbst löschen, sobald „App-Verwaltung“ eingeschaltet ist.
    private func offerAppManagement(_ urls: [URL]) {
        let alert = NSAlert()
        alert.messageText = urls.count == 1
            ? String(localized: "TwinPanes darf „\(urls[0].lastPathComponent)“ nicht löschen")
            : String(localized: "TwinPanes darf \(urls.count) Apps nicht löschen")
        alert.informativeText = String(localized: "macOS schützt Apps vor Änderungen durch andere Apps. Schalte TwinPanes unter Datenschutz & Sicherheit → App-Verwaltung ein und lösche dann noch einmal. Oder lösche im Finder.")
        alert.addButton(withTitle: String(localized: "App-Verwaltung öffnen"))
        alert.addButton(withTitle: String(localized: "Im Finder zeigen"))
        alert.addButton(withTitle: String(localized: "Abbrechen"))
        switch alert.runModal() {
        case .alertFirstButtonReturn: SystemSettings.open(.appManagement)
        case .alertSecondButtonReturn: NSWorkspace.shared.activateFileViewerSelecting(urls)
        default: break
        }
    }

    /// Store-Version: Die Sandbox darf den Finder nicht steuern, und `NSWorkspace.recycle` fragt dort nicht
    /// nach dem Passwort (getestet 21.12.2026). Deshalb die Objekte nur im Finder zeigen.
    private func offerFinderForProtected(_ urls: [URL]) {
        let alert = NSAlert()
        alert.messageText = urls.count == 1
            ? String(localized: "„\(urls[0].lastPathComponent)“ ist geschützt")
            : String(localized: "\(urls.count) Objekte sind geschützt")
        alert.informativeText = String(localized: "Zum Löschen ist ein Administrator-Passwort nötig, das nur der Finder abfragen kann. Dort ist die Auswahl schon markiert: ⌘⌫ drücken und das Passwort eingeben.")
        alert.addButton(withTitle: String(localized: "Im Finder zeigen"))
        alert.addButton(withTitle: String(localized: "Abbrechen"))
        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.activateFileViewerSelecting(urls)
        }
    }

    /// Schnellvergleich wie im Total Commander: in beiden Fenstern alles auswählen, was sich unterscheidet
    /// (eine Ebene, Datum und Größe).
    func markDifferences() {
        let left = pane(.left), right = pane(.right)
        let leftURL = left.currentURL, rightURL = right.currentURL
        guard leftURL != rightURL else { NSSound.beep(); return }
        Task { @MainActor in
            let entries = await Task.detached {
                FolderCompare.compare(left: leftURL, right: rightURL, options: CompareOptions())
            }.value
            guard left.currentURL == leftURL, right.currentURL == rightURL else { return }
            let differing = entries.filter { $0.status != .same }
            left.selection = Set(differing.compactMap(\.left?.url))
            right.selection = Set(differing.compactMap(\.right?.url))
            let onlyLeft = entries.filter { $0.status == .leftOnly }.count
            let onlyRight = entries.filter { $0.status == .rightOnly }.count
            flash(differing.isEmpty ? String(localized: "Keine Unterschiede") :
                    String(localized: "\(differing.count) Unterschiede (nur links \(onlyLeft), nur rechts \(onlyRight)) – ausgewählt"))
        }
    }

    /// Aus dem Vergleichsfenster kopieren; vorhandene Ziele werden ersetzt (alte Version in den Papierkorb).
    func copyCompared(_ entries: [CompareEntry], toRight: Bool, leftRoot: URL, rightRoot: URL) {
        let items: [TransferItem] = entries.compactMap { entry in
            guard let source = toRight ? entry.left : entry.right else { return nil }
            let destination = (toRight ? rightRoot : leftRoot).appending(path: entry.relativePath)
            return TransferItem(source: source.url, destination: destination, move: false,
                                replaceExisting: FileManager.default.fileExists(atPath: destination.path))
        }
        guard !items.isEmpty else { return }
        enqueueRecordingUndo(title: toRight ? String(localized: "Abgleich nach rechts (\(items.count))") : String(localized: "Abgleich nach links (\(items.count))"), items: items)
    }

    // MARK: Netzwerk

    /// Verbindet mit einem Server/einer Freigabe und öffnet sie danach im aktiven Fenster.
    func connect(to url: URL) {
        NetworkMounter.mount(url) { [weak self] mounted, error in
            guard let self else { return }
            if let error {
                self.alertMessage = error
            } else if let first = mounted.first {
                self.activePane.navigate(to: first)
            }
        }
    }

    // MARK: Widerrufen

    func recordUndo(_ action: UndoableAction, logTitle: String? = nil) {
        ActionLog.shared.add(action, title: logTitle)
        undoStack.append(action)
        if undoStack.count > 50 { undoStack.removeFirst() }
    }

    func undo() {
        guard let action = undoStack.popLast() else { NSSound.beep(); return }
        ActionLog.shared.add("Widerrufen: \(action.title)")
        run { try action.revert() }
    }

    // MARK: Zwischenablage (wie im Finder)

    /// ⌘C: ausgewählte Objekte als Dateien in die Zwischenablage.
    func copySelectionToPasteboard() {
        let urls = activePane.selectedItems.map(\.url)
        guard !urls.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects(urls as [NSURL])
        activePane.rememberSelection()
    }

    /// ⌘V kopiert, ⌥⌘V bewegt die Dateien aus der Zwischenablage in den aktuellen Ordner.
    func pasteFromPasteboard(move: Bool) {
        let urls = (NSPasteboard.general.readObjects(forClasses: [NSURL.self],
                                                     options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
        guard !urls.isEmpty else { NSSound.beep(); return }
        let folder = activePane.currentURL
        let items = urls.map { source -> TransferItem in
            var destination = folder.appending(path: source.lastPathComponent)
            // Einsetzen im selben Ordner = Duplikat mit freiem Namen
            if !move, source.deletingLastPathComponent().normalizedFileURL == folder {
                destination = FileService.uniqueURL(for: source.lastPathComponent, in: folder)
            }
            return TransferItem(source: source, destination: destination, move: move)
        }.filter { $0.source.normalizedFileURL != $0.destination.normalizedFileURL }
        guard !items.isEmpty else { return }
        enqueue(title: move ? String(localized: "Bewegen nach „\(folder.lastPathComponent)“") : String(localized: "Einsetzen in „\(folder.lastPathComponent)“"), items: items)
    }

    /// ⌥⌘C: Pfade der Auswahl (oder des Ordners) als Text kopieren.
    func copyPathsToPasteboard() {
        let paths = activePane.selectedItems.map(\.url.path)
        let text = (paths.isEmpty ? [activePane.currentURL.path] : paths).joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        flash(paths.count > 1 ? String(localized: "\(paths.count) Pfade kopiert") : String(localized: "Pfad kopiert: \(text)"))
    }

    /// Kurze Rückmeldung in der Aktionsleiste (verschwindet nach 2,5 s).
    /// Texte als Literal werden übersetzt (`String.LocalizationValue`), fertige Strings unverändert gezeigt.
    func flash(_ message: String.LocalizationValue) {
        flash(String(localized: message))
    }

    @_disfavoredOverload
    func flash(_ message: String) {
        flashMessage = message
        let token = UUID()
        flashToken = token
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            if self?.flashToken == token { self?.flashMessage = nil }
        }
    }

    func selectAll() {
        activePane.selection = Set(activePane.items.map(\.id))
    }

    // MARK: Auswahl (wie Commander One)

    /// Dialog „Auswählen …“ / „Auswahl aufheben …“ (Muster, Größe, Datum, Inhalt – `SelectSheet`)
    var selectRequest: SelectRequest?
    /// Vorschlag für das Muster im Dialog (Endung der aktuellen Auswahl)
    var selectPatternText = "*"
    /// Synchrones Blättern: Wechselt das aktive Fenster in einen Unterordner oder nach oben, folgt das andere.
    var syncBrowsing = false
    var checksumRequest: ChecksumRequest?
    // Runde 3 (BrowserTools.swift)
    var commandOutput: CommandOutput?
    @ObservationIgnored var commandTask: Task<Void, Never>?
    /// Hochzählen, damit die Befehlszeile den Tastaturfokus bekommt (⌃⌘X)
    var commandLineFocusRequest = 0
    var showActionLog = false
    /// Vorlagen für „Neue Datei“ verwalten
    var showTemplates = false
    var renameEditorRequest: RenameEditorRequest?
    var buttonEditorRequest: ButtonEditorRequest?
    // Runde 4 (BrowserRound4.swift)
    var attributesRequest: AttributesRequest?
    var splitRequest: SplitRequest?
    var packRequest: PackRequest?
    var showRemoteConnections = false
    var viewerRequest: ViewerRequest?
    // Path-Finder-Runde (BrowserTrash.swift, BrowserWorkspaces.swift)
    var sizeBrowserRequest: SizeBrowserRequest?
    var showWorkspaces = false
    var saveWorkspaceName = ""
    var saveWorkspaceVisible = false

    func showSelectPattern(select: Bool) {
        if let ext = activePane.selectedItems.first?.fileExtension, !ext.isEmpty {
            selectPatternText = "*.\(ext)"
        }
        selectRequest = SelectRequest(select: select)
    }

    func deselectAll() {
        activePane.rememberSelection()
        activePane.selection.removeAll()
    }

    func invertSelection() {
        let pane = activePane
        pane.rememberSelection()
        pane.selection = Set(pane.items.map(\.id)).subtracting(pane.selection)
    }

    /// Alle Objekte mit derselben Endung wie die ausgewählten (ohne Endung: alle ohne Endung, aber keine Ordner)
    func selectSameExtension() {
        let pane = activePane
        let selected = pane.selectedItems
        guard !selected.isEmpty else { NSSound.beep(); return }
        // Ordner und Dateien getrennt: „ohne Endung“ bei einer Datei wählt keine Ordner aus
        let keys = Set(selected.map { "\($0.isBrowsableFolder)|\($0.fileExtension)" })
        let matching = pane.items.filter { keys.contains("\($0.isBrowsableFolder)|\($0.fileExtension)") }
        pane.selection.formUnion(matching.map(\.id))
    }

    func copyNamesToPasteboard() {
        let names = activePane.selectedItems.map(\.name)
        let text = (names.isEmpty ? [activePane.currentURL.lastPathComponent] : names).joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        flash(names.count > 1 ? String(localized: "\(names.count) Namen kopiert") : String(localized: "Name kopiert: \(text)"))
    }

    // MARK: Duplizieren, Alias, Öffnen mit, Paketinhalt, Gehe zu

    func duplicateSelection() {
        activePane.rememberSelection()
        let pane = activePane
        let urls = pane.selectedItems.map(\.url)
        guard !urls.isEmpty else { return }
        run {
            var created: [URL] = []
            defer { if !created.isEmpty { recordUndo(.created(created)) } }
            for url in urls { created.append(try FileService.duplicate(url)) }
            pane.reload()
            pane.selection = Set(created.map(\.normalizedFileURL))
        }
    }

    func makeAliasForSelection() {
        let pane = activePane
        let urls = pane.selectedItems.map(\.url)
        guard !urls.isEmpty else { return }
        run {
            var created: [URL] = []
            defer { if !created.isEmpty { recordUndo(.created(created)) } }
            for url in urls { created.append(try FileService.makeAlias(url)) }
            pane.reload()
            pane.selection = Set(created.map(\.normalizedFileURL))
        }
    }

    /// Apps, die die Datei öffnen können; Standard-App zuerst.
    func applications(toOpen url: URL) -> [URL] {
        let all = NSWorkspace.shared.urlsForApplications(toOpen: url)
        guard let preferred = NSWorkspace.shared.urlForApplication(toOpen: url) else { return all }
        return [preferred] + all.filter { $0.normalizedFileURL != preferred.normalizedFileURL }
    }

    func open(_ urls: [URL], with application: URL) {
        NSWorkspace.shared.open(urls, withApplicationAt: application, configuration: NSWorkspace.OpenConfiguration())
    }

    /// „Andere …“: App per Dialog wählen.
    func open(_ urls: [URL], choosingApplication: Bool) {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(filePath: "/Applications")
        panel.allowedContentTypes = [.application]
        panel.prompt = String(localized: "Öffnen")
        if panel.runModal() == .OK, let app = panel.url { open(urls, with: app) }
    }

    func showPackageContents(_ url: URL) {
        activePane.navigate(to: url)
    }

    /// Menü/Tastatur (⌃⌘O): ausgewähltes Paket (z. B. .app, .dtBase2) wie einen Ordner öffnen
    func showSelectedPackageContents() {
        guard let package = activePane.selectedItems.first(where: \.isPackage) else {
            NSSound.beep()
            flash("Bitte ein Paket auswählen (z. B. eine App oder DEVONthink-Datenbank)")
            return
        }
        showPackageContents(package.url)
    }

    func showGoToFolder() {
        goToFolderPath = activePane.currentURL.path
        goToFolderVisible = true
    }

    func commitGoToFolder() {
        goToFolderVisible = false
        let path = UserHome.expandTilde(goToFolderPath.trimmingCharacters(in: .whitespaces))
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir) else {
            alertMessage = String(localized: "„\(path)“ wurde nicht gefunden.")
            return
        }
        let url = URL(filePath: path).normalizedFileURL
        if isDir.boolValue {
            activePane.navigate(to: url)
        } else {
            activePane.navigate(to: url.deletingLastPathComponent())
            activePane.selection = [url]
        }
    }

    // MARK: Informationen, Tags

    func showInfo() {
        infoItem = activePane.selectedItems.first ?? FileItem(url: activePane.currentURL)
    }

    /// Schaltet einen Farb-Tag für alle ausgewählten Objekte um.
    func toggleTag(_ tag: FinderTag, for items: [FileItem]) {
        guard !items.isEmpty else { return }
        let add = !items.allSatisfy { tag.isContained(in: $0.tagList) }
        applyTags(items.map { item in
            var tags = item.tagList.filter { !tag.isContained(in: [$0]) }
            if add { tags.append(tag.rawValue) }
            return (item.url, tags)
        })
    }

    func removeAllTags(for items: [FileItem]) {
        applyTags(items.map { ($0.url, []) })
    }

    /// Setzt Tags. Objekte, die dem System gehören (z. B. /Users), gehen nur mit Administrator-Passwort –
    /// dann wird einmal nachgefragt (wie im Finder).
    private func applyTags(_ changes: [(url: URL, tags: [String])]) {
        var denied: [(url: URL, tags: [String])] = []
        var errors: [String] = []
        for change in changes {
            do {
                try FileService.setTags(change.tags, for: change.url)
            } catch {
                if FileService.isPermissionError(error) {
                    denied.append(change)
                } else {
                    errors.append("\(change.url.lastPathComponent): \(error.localizedDescription)")
                }
            }
        }
        if !denied.isEmpty {
            let alert = NSAlert()
            alert.messageText = denied.count == 1
                ? String(localized: "„\(denied[0].url.lastPathComponent)“ gehört dem System")
                : String(localized: "\(denied.count) Objekte gehören dem System")
            alert.informativeText = String(localized: "Tags lassen sich hier nur mit einem Administrator-Passwort ändern.")
            alert.addButton(withTitle: String(localized: "Mit Passwort ändern …"))
            alert.addButton(withTitle: String(localized: "Abbrechen"))
            if alert.runModal() == .alertFirstButtonReturn {
                if let message = FileService.setTagsAsAdministrator(denied) { errors.append(message) }
            }
        }
        if !errors.isEmpty {
            alertMessage = errors.joined(separator: "\n")
            ActionLog.shared.add("Fehler", details: errors, isError: true)
        }
        reloadAll()
    }

    // MARK: Weitere Dateioperationen

    func trashSelection() {
        if let remote = activePane.remote { remoteDelete(remote); return }
        activePane.rememberSelection()
        trash(activePane.selectedItems.map(\.url))
    }

    func newFolder() {
        if let remote = activePane.remote { remoteNewFolder(remote); return }
        let pane = activePane
        run {
            let url = try FileService.createFolder(in: pane.currentURL)
            recordUndo(.created([url]))
            pane.reload()
            pane.selection = [url.normalizedFileURL]
        }
    }

    /// Neue Datei aus einer Vorlage (ohne Angabe: Standardvorlage) im aktiven Fenster anlegen,
    /// auswählen und gleich zum Umbenennen anbieten.
    func newFile(from template: FileTemplate? = nil) {
        if activePane.remote != nil {
            flash(String(localized: "Neue Dateien aus Vorlagen gehen nur in Ordnern auf dem Mac"))
            return
        }
        let store = TemplateStore.shared
        store.reload()
        guard let template = template ?? store.defaultTemplate else {
            showTemplates = true
            return
        }
        let pane = activePane
        var created: URL?
        run {
            let url = try FileService.createFromTemplate(template.url, in: pane.currentURL)
            recordUndo(.created([url]))
            pane.reload()
            pane.selection = [url.normalizedFileURL]
            created = url
        }
        guard let created, activePane.selectedItems.count == 1 else { return }
        beginRename()
        if renameTarget?.url.normalizedFileURL == created.normalizedFileURL {
            freshlyCreatedURL = created
        }
    }

    /// „Abbrechen“ im Umbenennen-Dialog. War die Datei eben erst per „Neue Datei“ entstanden,
    /// wird sie wieder entfernt (samt Widerrufen-Eintrag) – Abbrechen lässt dann nichts zurück.
    func cancelRename() {
        let item = renameTarget
        renameTarget = nil
        guard let fresh = freshlyCreatedURL else { return }
        freshlyCreatedURL = nil
        guard let item, item.url.normalizedFileURL == fresh.normalizedFileURL else { return }
        let pane = activePane
        run {
            try FileManager.default.removeItem(at: fresh)
            if case .created(let urls)? = undoStack.last, urls.map(\.normalizedFileURL) == [fresh.normalizedFileURL] {
                undoStack.removeLast()
            }
            pane.reload()
        }
    }

    /// Ausgewählte Objekte des aktiven Fensters als Vorlagen übernehmen
    func saveSelectionAsTemplates() {
        let urls = activePane.selectedItems.map(\.url)
        guard !urls.isEmpty else { return }
        run {
            let added = try TemplateStore.shared.importItems(urls)
            flash(added.count == 1
                  ? String(localized: "„\(added[0].name)“ ist jetzt eine Vorlage")
                  : String(localized: "\(added.count) Vorlagen hinzugefügt"))
        }
    }

    func beginRename() {
        freshlyCreatedURL = nil
        if let remote = activePane.remote { remoteRename(remote); return }
        let selected = activePane.selectedItems
        if selected.count > 1 {
            beginBatchRename()
            return
        }
        guard let item = selected.first else { return }
        renameTarget = item
        renameText = item.name
    }

    func commitRename() {
        guard let item = renameTarget else { return }
        renameTarget = nil
        freshlyCreatedURL = nil
        renameItem(item, to: renameText, in: activePane)
    }

    /// Umbenennen (Dialog oder direkt in der Liste), widerrufbar
    func renameItem(_ item: FileItem, to name: String, in pane: PaneState) {
        let newName = name.trimmingCharacters(in: .whitespaces)
        guard !newName.isEmpty, newName != item.name else { return }
        run {
            let url = try FileService.rename(item.url, to: newName)
            recordUndo(.rename(from: item.url, to: url))
            pane.reload()
            pane.selection = [url.normalizedFileURL]
        }
    }

    // MARK: Stapel-Umbenennen

    func beginBatchRename() {
        activePane.rememberSelection()
        let selected = activePane.selectedItems
        guard !selected.isEmpty else { NSSound.beep(); return }
        renameTarget = nil
        freshlyCreatedURL = nil
        batchRenameRequest = BatchRenameRequest(items: selected)
    }

    /// Benennt mehrere Objekte um. Zuerst auf vorläufige Namen, damit sich Ziel- und Quellnamen nicht in die Quere kommen
    /// (z. B. „Bild 1“ → „Bild 2“ und „Bild 2“ → „Bild 3“). Als ein Schritt widerrufbar.
    func applyBatchRename(_ renames: [(url: URL, newName: String)]) {
        let pane = activePane
        let changes = renames.filter { $0.url.lastPathComponent != $0.newName }
        guard !changes.isEmpty else { return }
        run {
            let fm = FileManager.default
            // Schritt 1: vorläufige Namen
            var temporary: [(original: URL, temp: URL, newName: String)] = []
            do {
                for change in changes {
                    let temp = try FileService.rename(change.url, to: ".umbenennen-\(UUID().uuidString)")
                    temporary.append((change.url, temp, change.newName))
                }
            } catch {
                for entry in temporary.reversed() { try? fm.moveItem(at: entry.temp, to: entry.original) }
                throw error
            }
            // Schritt 2: endgültige Namen
            var done: [(from: URL, to: URL)] = []
            for (index, entry) in temporary.enumerated() {
                do {
                    let final = try FileService.rename(entry.temp, to: entry.newName)
                    done.append((entry.original, final))
                } catch {
                    // Rest zurück auf die alten Namen, Erledigtes bleibt widerrufbar.
                    for rest in temporary[index...] { try? fm.moveItem(at: rest.temp, to: rest.original) }
                    if !done.isEmpty { recordUndo(.moved(done)) }
                    throw error
                }
            }
            recordUndo(.moved(done))
            pane.reload()
            pane.selection = Set(done.map { $0.to.normalizedFileURL })
        }
    }

    // MARK: Zuletzt benutzt, Tags, intelligente Ordner

    func showRecents() {
        showQuery(.recents, sortOrder: [KeyPathComparator(\FileItem.accessed, order: .reverse)])
    }

    func showTag(_ name: String, alternative: String? = nil) {
        showQuery(.tagged(name, alternative: alternative))
    }

    /// „Suche sichern“: Name abfragen (Dialog in ContentView), dann als intelligenten Ordner speichern.
    var saveSearchName = ""
    var saveSearchQuery: SearchQuery?

    func requestSaveSearch() {
        let pane = activePane
        guard let query = pane.activeSearch ?? pane.lastSearch else {
            NSSound.beep(); return
        }
        saveSearchQuery = query
        saveSearchName = query.title ?? (query.term.isEmpty ? query.contentText : query.term)
    }

    func commitSaveSearch() {
        guard let query = saveSearchQuery else { return }
        saveSearchQuery = nil
        let name = saveSearchName.trimmingCharacters(in: .whitespaces)
        smartFolders.add(name: name.isEmpty ? String(localized: "Suche") : name, query: query)
    }

    /// Hilfe → „Such-Diagnose kopieren“: aktuelle/letzte Suche, mdfind-Aufruf, Protokoll, gesicherte intelligente Ordner.
    func searchDiagnosticReport() -> String {
        let pane = activePane
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        func json(_ query: SearchQuery?) -> String {
            guard let query, let data = try? encoder.encode(query) else { return "–" }
            return String(decoding: data, as: UTF8.self)
        }
        var lines: [String] = []
        lines.append("Such-Diagnose (Commit \(Bundle.main.object(forInfoDictionaryKey: "FEGitCommit") as? String ?? "?"))")
        lines.append("Ordner: \(pane.currentURL.path)")
        lines.append("Treffer angezeigt: \(pane.items.count), läuft: \(pane.isSearchRunning), Fehler: \(pane.errorMessage ?? "–")")
        lines.append("Suchleiste sichtbar: \(pane.isSearchBarVisible), bearbeitet: \(pane.editingSmartFolder?.uuidString ?? "–")")
        lines.append("\nAktive Suche:\n\(json(pane.activeSearch))")
        if let active = pane.activeSearch { lines.append("Ausführung: \(FileSearch.describe(active))") }
        lines.append("\nLetzte Suche:\n\(json(pane.lastSearch))")
        if let last = pane.lastSearch { lines.append("Ausführung: \(FileSearch.describe(last))") }
        lines.append("\nProtokoll:")
        lines += pane.searchLog
        lines.append("\nIntelligente Ordner:")
        for folder in smartFolders.items {
            lines.append("• \(folder.name) – leer: \(folder.query.isEmpty)")
            lines.append("  Ausführung: \(FileSearch.describe(folder.query))")
            lines.append(json(folder.query))
        }
        return lines.joined(separator: "\n")
    }

    func showSmartFolder(_ folder: SmartFolder) {
        showQuery(folder.displayQuery)
    }

    /// Intelligenten Ordner mit geöffneter Suchleiste zeigen, damit sich die Kriterien ändern lassen.
    func editSmartFolder(_ folder: SmartFolder) {
        let pane = activePane
        pane.startSearch(folder.displayQuery)
        pane.editingSmartFolder = folder.id
        pane.searchBarResetToken = UUID()
        pane.isSearchBarVisible = true
    }

    /// Neue Suche wie im Finder: Suchleiste mit „Dieser Mac“ und einer ersten Bedingungszeile.
    func newFinderSearch() {
        let pane = activePane
        var query = SearchQuery(root: pane.currentURL)
        query.scope = .thisMac
        query.criteria = [SearchCriterion(attribute: .kind)]
        pane.closeSearch()
        pane.lastSearch = query
        pane.searchBarResetToken = UUID()
        pane.isSearchBarVisible = true
    }

    /// Zeigt das Ergebnis einer Abfrage im aktiven Fenster (ohne Suchleiste).
    func showQuery(_ query: SearchQuery, sortOrder: [KeyPathComparator<FileItem>]? = nil) {
        let pane = activePane
        pane.isSearchBarVisible = false
        pane.editingSmartFolder = nil
        pane.startSearch(query, sortOrder: sortOrder)
    }

    /// Ausgewählte Ordner – oder, ohne Auswahl, den aktuellen Ordner – zu den Favoriten hinzufügen.
    func addSelectionToFavorites() {
        let folders = activePane.selectedItems.filter(\.isBrowsableFolder).map(\.url)
        favorites.add(folders.isEmpty ? [activePane.currentURL] : folders)
    }

    func revealInFinder() {
        let urls = activePane.selectedItems.map(\.url)
        if urls.isEmpty {
            NSWorkspace.shared.open(activePane.currentURL)
        } else {
            NSWorkspace.shared.activateFileViewerSelecting(urls)
        }
    }

    /// Führt eine schnelle Operation direkt aus, zeigt Fehler an und lädt beide Fenster neu.
    private func run(_ operation: () throws -> Void) {
        do {
            try operation()
        } catch {
            alertMessage = error.localizedDescription
            ActionLog.shared.add("Fehler", details: [error.localizedDescription], isError: true)
        }
        reloadAll()
    }
}
