import SwiftUI
import AppKit

/// Listenansicht als native `NSTableView` (wie im Finder).
///
/// Grund: SwiftUIs `Table` baut bei jeder Breitenänderung jede sichtbare Zelle neu auf (bei Rainer ~2 ms pro Zeile,
/// Fenster-Verkleinern ruckelte mit ~100 ms pro Schritt). AppKit-Zellen sind dagegen sehr billig.
struct NativeFileTable: NSViewRepresentable {
    enum Key { case tab, space, returnKey, backspace, numPlus, numMinus, numStar, left, right }

    struct Style: Equatable {
        var listSize: AppSettings.ListSize
        var alternatingRows: Bool
        var folderColor: NSColor?
        var dimHidden: Bool
    }

    let items: [FileItem]
    @Binding var selection: Set<FileItem.ID>
    @Binding var sortOrder: [KeyPathComparator<FileItem>]
    let searching: Bool
    /// Ändert sich beim Ordnerwechsel → Liste springt nach oben
    let contentKey: String
    let relativeFolder: (FileItem) -> String
    let style: Style
    let isActive: Bool
    let onActivate: () -> Void
    let onOpen: (Set<FileItem.ID>) -> Void
    let menu: (Set<FileItem.ID>) -> [MenuEntry]
    /// Liefert true, wenn die Taste verarbeitet wurde
    let onKey: (Key, NSEvent.ModifierFlags) -> Bool
    /// Umbenennen direkt in der Liste (Klick in den Namen eines schon ausgewählten Objekts, wie im Finder)
    var onRename: ((FileItem, String) -> Void)? = nil
    /// Aufklappen wie im Finder: Dreiecke vor Ordnern (nur in der normalen Ordneransicht)
    var outline = false
    var expandedFolders: Set<URL> = []
    /// Ordner auf-/zuklappen; Bool = mit Unterordnern (⌥)
    var onToggleExpand: ((FileItem, Bool) -> Void)? = nil
    var onSetExpanded: ((FileItem, Bool, Bool) -> Void)? = nil
    /// Ablegen von Dateien: auf eine Ordnerzeile (oder einen Alias auf einen Ordner) → in diesen Ordner,
    /// sonst in `dropFolder` (aktueller Ordner). Bool = die Quelle erlaubt nur Kopieren.
    var dropFolder: URL? = nil
    var onDropFiles: (([URL], URL, Bool) -> Bool)? = nil

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeNSView(context: Context) -> NSScrollView {
        let coordinator = context.coordinator
        let table = FileTableView()
        table.coordinator = coordinator
        table.style = .inset
        table.allowsMultipleSelection = true
        table.allowsEmptySelection = true
        table.allowsColumnReordering = true
        table.allowsColumnResizing = true
        table.allowsColumnSelection = false
        table.allowsTypeSelect = true
        table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        table.intercellSpacing = NSSize(width: 8, height: 0)

        for column in FileColumn.all {
            let tableColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(column.id))
            tableColumn.title = column.title
            tableColumn.minWidth = column.minWidth
            tableColumn.width = column.width
            tableColumn.isHidden = column.hiddenByDefault
            tableColumn.sortDescriptorPrototype = NSSortDescriptor(key: column.id, ascending: true)
            if column.alignRight { tableColumn.headerCell.alignment = .right }
            table.addTableColumn(tableColumn)
        }
        // Reihenfolge, Breite und Sichtbarkeit der Spalten merkt sich AppKit (beide Fenster gemeinsam)
        table.autosaveName = "FileListColumns"
        table.autosaveTableColumns = true

        let headerMenu = NSMenu()
        headerMenu.delegate = coordinator
        table.headerView?.menu = headerMenu

        table.dataSource = coordinator
        table.delegate = coordinator
        table.target = coordinator
        table.doubleAction = #selector(Coordinator.doubleClicked(_:))
        table.setDraggingSourceOperationMask([.copy, .move, .link, .generic], forLocal: false)
        table.setDraggingSourceOperationMask([.copy, .move, .generic], forLocal: true)
        table.registerForDraggedTypes([.fileURL])
        table.draggingDestinationFeedbackStyle = .regular

        let scrollView = NSScrollView()
        scrollView.documentView = table
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.automaticallyAdjustsContentInsets = false
        scrollView.contentInsets = NSEdgeInsetsZero

        coordinator.tableView = table
        coordinator.apply(self, initial: true)
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.apply(self, initial: false)
    }

    /// Nimmt einfach den angebotenen Platz – sonst misst SwiftUI bei jedem Layout-Durchgang die AppKit-Ansicht aus.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSScrollView, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 300, height: proposal.height ?? 300)
    }

    // MARK: Coordinator

    @MainActor
    final class Coordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSMenuDelegate, NSTextFieldDelegate {
        var parent: NativeFileTable
        weak var tableView: FileTableView?
        /// Umbenennen in der Liste: Objekt, Zelle, Abbruch per Esc, verzögerter Start nach dem Klick
        private var editingItem: FileItem?
        private weak var editingCell: NameCellView?
        private var editCancelled = false
        private var pendingReload = false
        private var pendingEdit: Task<Void, Never>?
        private var items: [FileItem] = []
        private var style: Style?
        private var searching = false
        private var contentKey = ""
        private var outline = false
        private var expandedFolders: Set<URL> = []
        private var wasActive = false
        private var isSyncing = false
        /// Zuletzt bekannte Auswahl – zur Auswahl gescrollt wird nur, wenn sie sich wirklich geändert hat
        /// (nicht, wenn sich bloß Zeilen verschieben, z. B. beim Aufklappen eines Ordners)
        private var lastSelection: Set<FileItem.ID> = []

        init(parent: NativeFileTable) {
            self.parent = parent
        }

        var selectedIDs: Set<FileItem.ID> {
            guard let tableView else { return [] }
            return Set(tableView.selectedRowIndexes.compactMap { $0 < items.count ? items[$0].id : nil })
        }

        /// Übernimmt den Zustand aus SwiftUI (Objekte, Auswahl, Sortierung, Darstellung).
        func apply(_ parent: NativeFileTable, initial: Bool) {
            self.parent = parent
            guard let tableView else { return }
            isSyncing = true
            defer { isSyncing = false }

            var needsReload = false
            if parent.style != style || parent.searching != searching {
                style = parent.style
                searching = parent.searching
                tableView.usesAlternatingRowBackgroundColors = parent.style.alternatingRows
                tableView.rowHeight = Self.rowHeight(for: parent.style.listSize, searching: parent.searching)
                needsReload = true
            }
            if parent.items != items {
                items = parent.items
                needsReload = true
            }
            if parent.outline != outline || parent.expandedFolders != expandedFolders {
                outline = parent.outline
                expandedFolders = parent.expandedFolders
                needsReload = true
            }
            if needsReload {
                // Während des Umbenennens nicht neu laden (würde das Textfeld schließen) – danach nachholen
                if editingItem != nil { pendingReload = true } else { tableView.reloadData() }
            }

            if parent.contentKey != contentKey {
                contentKey = parent.contentKey
                if !initial, !items.isEmpty { tableView.scrollRowToVisible(0) }
            }

            // Sortierung → Pfeil im Spaltenkopf
            if let comparator = parent.sortOrder.first, let key = FileColumn.key(for: comparator) {
                let ascending = comparator.order == .forward
                let current = tableView.sortDescriptors.first
                if current?.key != key || current?.ascending != ascending {
                    tableView.sortDescriptors = [NSSortDescriptor(key: key, ascending: ascending)]
                }
            }

            // Auswahl
            var wanted = IndexSet()
            if !parent.selection.isEmpty {
                for (index, item) in items.enumerated() where parent.selection.contains(item.id) { wanted.insert(index) }
            }
            let selectionChanged = parent.selection != lastSelection
            lastSelection = parent.selection
            if wanted != tableView.selectedRowIndexes {
                tableView.selectRowIndexes(wanted, byExtendingSelection: false)
                if selectionChanged, let first = wanted.first { tableView.scrollRowToVisible(first) }
            }

            // Aktives Fenster bekommt den Tastaturfokus (z. B. nach ⇥), außer jemand tippt gerade in einem Textfeld
            if parent.isActive && !wasActive {
                Task { @MainActor [weak tableView] in
                    guard let tableView, let window = tableView.window else { return }
                    if window.firstResponder is NSText { return }
                    if window.firstResponder !== tableView { window.makeFirstResponder(tableView) }
                }
            }
            wasActive = parent.isActive
        }

        static func rowHeight(for size: AppSettings.ListSize, searching: Bool) -> CGFloat {
            let font = FileColumn.font(for: size)
            let line = ceil(font.ascender - font.descender + font.leading)
            let base = max(size.iconSize, line) + 6
            return searching ? base + 14 : base
        }

        // MARK: Daten

        func numberOfRows(in tableView: NSTableView) -> Int { items.count }

        func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
            guard let tableColumn, row < items.count, let style else { return nil }
            let item = items[row]
            let id = tableColumn.identifier.rawValue
            let font = FileColumn.font(for: style.listSize)

            if id == "name" {
                let identifier = NSUserInterfaceItemIdentifier("cell.name")
                let cell = tableView.makeView(withIdentifier: identifier, owner: nil) as? NameCellView ?? {
                    let cell = NameCellView()
                    cell.identifier = identifier
                    return cell
                }()
                cell.configure(item: item, font: font, iconSize: style.listSize.iconSize,
                               folderColor: style.folderColor,
                               subtitle: searching ? parent.relativeFolder(item) : nil)
                cell.configureOutline(enabled: outline,
                                      depth: item.depth,
                                      expandable: outline && item.isBrowsableFolder,
                                      expanded: expandedFolders.contains(item.url))
                cell.onToggle = { [weak self] recursive in self?.parent.onToggleExpand?(item, recursive) }
                cell.alphaValue = item.isHidden && style.dimHidden ? 0.55 : 1
                return cell
            }

            let identifier = NSUserInterfaceItemIdentifier("cell.text")
            let cell = tableView.makeView(withIdentifier: identifier, owner: nil) as? TextCellView ?? {
                let cell = TextCellView()
                cell.identifier = identifier
                return cell
            }()
            let column = FileColumn.byID[id]
            cell.configure(text: column?.text(item) ?? "",
                           font: id == "permissions" ? NSFont.monospacedSystemFont(ofSize: font.pointSize, weight: .regular) : font,
                           alignRight: column?.alignRight ?? false)
            cell.alphaValue = item.isHidden && style.dimHidden ? 0.55 : 1
            return cell
        }

        /// Doppelklick auf den Spaltenbegrenzer im Kopf: Spalte so breit wie ihr längster Inhalt (wie im Finder)
        func tableView(_ tableView: NSTableView, sizeToFitWidthOfColumn column: Int) -> CGFloat {
            guard column >= 0, column < tableView.tableColumns.count, let style else { return 100 }
            let tableColumn = tableView.tableColumns[column]
            let id = tableColumn.identifier.rawValue
            var font = FileColumn.font(for: style.listSize)
            if id == "permissions" { font = NSFont.monospacedSystemFont(ofSize: font.pointSize, weight: .regular) }
            let attributes: [NSAttributedString.Key: Any] = [.font: font]
            let headerFont = tableColumn.headerCell.font ?? NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
            // Kopf: Titel + Platz für den Sortierpfeil
            var width = (tableColumn.title as NSString).size(withAttributes: [.font: headerFont]).width + 24
            if id == "name" {
                let subtitleFont = NSFont.preferredFont(forTextStyle: .caption1)
                for item in items {
                    var itemWidth = (item.name as NSString).size(withAttributes: attributes).width + 6
                    let tagCount = min(item.tagList.count, 3)
                    if tagCount > 0 { itemWidth += CGFloat(tagCount) * 6 + 3 + 4 }
                    if searching {
                        let subtitle = parent.relativeFolder(item) as NSString
                        itemWidth = max(itemWidth, subtitle.size(withAttributes: [.font: subtitleFont]).width + 6)
                    }
                    width = max(width, style.listSize.iconSize + 8 + itemWidth
                                + (outline ? NameCellView.disclosureWidth + CGFloat(item.depth) * NameCellView.indentPerLevel : 0))
                }
            } else if let fileColumn = FileColumn.byID[id] {
                for item in items {
                    width = max(width, (fileColumn.text(item) as NSString).size(withAttributes: attributes).width + 8)
                }
            }
            return min(max(ceil(width), tableColumn.minWidth), 2000)
        }

        func tableView(_ tableView: NSTableView, typeSelectStringFor tableColumn: NSTableColumn?, row: Int) -> String? {
            guard tableColumn?.identifier.rawValue == "name", row < items.count else { return nil }
            return items[row].name
        }

        /// Ziehen aus der Liste (Finder, andere Apps, anderes Fenster)
        func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> (any NSPasteboardWriting)? {
            guard row < items.count else { return nil }
            return items[row].url as NSURL
        }

        // MARK: Ablegen

        private func draggedFileURLs(_ info: NSDraggingInfo) -> [URL] {
            let objects = info.draggingPasteboard.readObjects(
                forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
            return objects ?? []
        }

        /// Zielordner für eine Zeile: Ordner selbst oder Ziel eines Alias/Symlinks
        private func dropTarget(row: Int, operation: NSTableView.DropOperation) -> URL? {
            guard operation == .on, row >= 0, row < items.count else { return nil }
            return items[row].folderTarget
        }

        private func copyOnly(_ info: NSDraggingInfo) -> Bool {
            info.draggingSourceOperationMask.isDisjoint(with: [.move, .generic])
        }

        func tableView(_ tableView: NSTableView, validateDrop info: NSDraggingInfo, proposedRow row: Int,
                       proposedDropOperation dropOperation: NSTableView.DropOperation) -> NSDragOperation {
            guard parent.onDropFiles != nil else { return [] }
            let urls = draggedFileURLs(info)
            guard !urls.isEmpty else { return [] }
            let folder: URL
            if let target = dropTarget(row: row, operation: dropOperation),
               !BrowserState.droppableSources(urls, into: target).isEmpty {
                folder = target   // Zeile wird hervorgehoben
            } else if let current = parent.dropFolder,
                      !BrowserState.droppableSources(urls, into: current).isEmpty {
                // Zwischen Zeilen, auf Dateien oder freier Fläche: aktueller Ordner (ganze Liste markiert)
                tableView.setDropRow(-1, dropOperation: .on)
                folder = current
            } else {
                return []
            }
            if copyOnly(info) { return .copy }
            let sources = BrowserState.droppableSources(urls, into: folder)
            return sources.allSatisfy({ BrowserState.dropMoves($0, to: folder) }) ? .move : .copy
        }

        func tableView(_ tableView: NSTableView, acceptDrop info: NSDraggingInfo, row: Int,
                       dropOperation: NSTableView.DropOperation) -> Bool {
            let urls = draggedFileURLs(info)
            guard let onDrop = parent.onDropFiles, !urls.isEmpty,
                  let folder = dropTarget(row: row, operation: dropOperation) ?? parent.dropFolder else { return false }
            return onDrop(urls, folder, copyOnly(info))
        }

        // MARK: Auswahl & Sortierung

        func tableViewSelectionDidChange(_ notification: Notification) {
            guard !isSyncing else { return }
            let ids = selectedIDs
            lastSelection = ids
            if ids != parent.selection { parent.selection = ids }
        }

        func tableView(_ tableView: NSTableView, sortDescriptorsDidChange oldDescriptors: [NSSortDescriptor]) {
            guard !isSyncing, let descriptor = tableView.sortDescriptors.first, let key = descriptor.key,
                  let comparator = FileColumn.comparator(for: key, ascending: descriptor.ascending) else { return }
            parent.sortOrder = [comparator]
        }

        // MARK: Aktionen

        @objc func doubleClicked(_ sender: Any?) {
            cancelPendingEdit()
            guard let tableView, tableView.clickedRow >= 0 else { return }
            parent.onOpen(selectedIDs)
        }

        func contextMenu(forClickedRow row: Int) -> NSMenu? {
            guard let tableView else { return nil }
            parent.onActivate()
            if row >= 0 {
                if !tableView.selectedRowIndexes.contains(row) {
                    tableView.selectRowIndexes([row], byExtendingSelection: false)
                }
            } else {
                tableView.deselectAll(nil)
            }
            return NativeMenu.make(parent.menu(row >= 0 ? selectedIDs : []), anchor: tableView)
        }

        func handleKey(_ key: Key, modifiers: NSEvent.ModifierFlags) -> Bool {
            if key == .left || key == .right { return handleDisclosureKey(right: key == .right, modifiers: modifiers) }
            return parent.onKey(key, modifiers)
        }

        /// → klappt ausgewählte Ordner auf, ← zu (⌥ mit Unterordnern); ← auf einem Objekt in einem
        /// aufgeklappten Ordner springt zu diesem Ordner – wie im Finder
        private func handleDisclosureKey(right: Bool, modifiers: NSEvent.ModifierFlags) -> Bool {
            guard outline, let tableView, let setExpanded = parent.onSetExpanded else { return false }
            let rows = tableView.selectedRowIndexes.filter { $0 < items.count }
            guard !rows.isEmpty else { return false }
            let recursive = modifiers.contains(.option)
            let folders = rows.map { items[$0] }.filter(\.isBrowsableFolder)
            if right {
                guard !folders.isEmpty else { return false }
                for folder in folders { setExpanded(folder, true, recursive) }
                return true
            }
            let open = folders.filter { expandedFolders.contains($0.url) }
            if !open.isEmpty {
                for folder in open { setExpanded(folder, false, recursive) }
                return true
            }
            // Zum übergeordneten (aufgeklappten) Ordner springen
            if rows.count == 1, let row = rows.first, items[row].depth > 0 {
                let depth = items[row].depth
                if let parentRow = (0..<row).reversed().first(where: { items[$0].depth == depth - 1 }) {
                    parent.selection = [items[parentRow].id]
                    return true
                }
            }
            return false
        }

        // MARK: Umbenennen in der Liste

        var isEditingName: Bool { editingItem != nil }

        /// Name-Zelle in Zeile `row`, wenn `point` (Tabellenkoordinaten) auf dem Namenstext liegt
        func nameCell(at point: NSPoint, row: Int) -> NameCellView? {
            guard let tableView, row >= 0, row < items.count,
                  let column = tableView.tableColumns.firstIndex(where: { $0.identifier.rawValue == "name" }),
                  let cell = tableView.view(atColumn: column, row: row, makeIfNecessary: false) as? NameCellView else { return nil }
            return cell.nameTextRect.contains(cell.convert(point, from: tableView)) ? cell : nil
        }

        /// Nach einem einfachen Klick in den Namen eines bereits allein ausgewählten Objekts: kurz warten
        /// (es könnte ein Doppelklick werden), dann das Namensfeld zum Bearbeiten öffnen.
        func scheduleEdit(row: Int) {
            cancelPendingEdit()
            guard parent.onRename != nil, row < items.count else { return }
            let item = items[row]
            let delay = NSEvent.doubleClickInterval + 0.05
            pendingEdit = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled else { return }
                self?.beginEditing(item)
            }
        }

        func cancelPendingEdit() {
            pendingEdit?.cancel()
            pendingEdit = nil
        }

        /// Startet das Umbenennen in der Zeile des Objekts (auch per Befehl, z. B. Return in Zukunft)
        func beginEditing(_ item: FileItem) {
            pendingEdit = nil
            guard let tableView, editingItem == nil,
                  let row = items.firstIndex(where: { $0.id == item.id }),
                  tableView.selectedRowIndexes == IndexSet(integer: row),
                  let column = tableView.tableColumns.firstIndex(where: { $0.identifier.rawValue == "name" }),
                  let cell = tableView.view(atColumn: column, row: row, makeIfNecessary: false) as? NameCellView else { return }
            editingItem = item
            editingCell = cell
            editCancelled = false
            cell.beginEditing(delegate: self)
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            guard editingItem != nil else { return false }
            if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
                editCancelled = true
                tableView?.window?.makeFirstResponder(tableView)
                return true
            }
            if commandSelector == #selector(NSResponder.insertNewline(_:))
                || commandSelector == #selector(NSResponder.insertLineBreak(_:))
                || commandSelector == #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)) {
                tableView?.window?.makeFirstResponder(tableView)
                return true
            }
            return false
        }

        func controlTextDidEndEditing(_ obj: Notification) {
            guard let item = editingItem else { return }
            let newName = (editingCell?.editedName ?? item.name)
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            editingCell?.endEditing(restoring: item.name)
            editingItem = nil
            editingCell = nil
            if let tableView, tableView.window?.firstResponder !== tableView {
                tableView.window?.makeFirstResponder(tableView)
            }
            if pendingReload {
                pendingReload = false
                tableView?.reloadData()
                apply(parent, initial: false)
            }
            if !editCancelled, !newName.isEmpty, newName != item.name, !newName.contains("/") {
                parent.onRename?(item, newName)
            }
        }

        // MARK: Spaltenkopf-Menü (Spalten ein-/ausblenden)

        func menuNeedsUpdate(_ menu: NSMenu) {
            menu.removeAllItems()
            guard let tableView else { return }
            for column in FileColumn.all where column.id != "name" {
                guard let tableColumn = tableView.tableColumn(withIdentifier: NSUserInterfaceItemIdentifier(column.id)) else { continue }
                let item = ClosureMenuItem(title: column.title, image: nil) { [weak tableColumn] in
                    tableColumn?.isHidden.toggle()
                }
                item.state = tableColumn.isHidden ? .off : .on
                menu.addItem(item)
            }
        }
    }
}

// MARK: Tabelle

/// NSTableView mit Tastatur (⇥, Leertaste, Return, Rücktaste), Kontextmenü und Fenster-Aktivierung.
final class FileTableView: NSTableView {
    weak var coordinator: NativeFileTable.Coordinator?

    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        if accepted {
            Task { @MainActor [weak self] in self?.coordinator?.parent.onActivate() }
        }
        return accepted
    }

    private var didStartDrag = false

    override func mouseDown(with event: NSEvent) {
        coordinator?.cancelPendingEdit()
        coordinator?.parent.onActivate()
        // Wie im Finder: Klick in den Namen eines schon allein ausgewählten Objekts → umbenennen
        let point = convert(event.locationInWindow, from: nil)
        let clicked = self.row(at: point)
        let plainClick = event.clickCount == 1
            && event.modifierFlags.intersection([.command, .shift, .option, .control]).isEmpty
        let wasOnlySelection = clicked >= 0 && selectedRowIndexes == IndexSet(integer: clicked)
            && window?.isKeyWindow == true && window?.firstResponder === self
        let onName = wasOnlySelection && plainClick && coordinator?.nameCell(at: point, row: clicked) != nil
        didStartDrag = false
        super.mouseDown(with: event)   // läuft bis zum Loslassen (oder bis ein Ziehen beginnt)
        if onName, !didStartDrag, selectedRowIndexes == IndexSet(integer: clicked) {
            coordinator?.scheduleEdit(row: clicked)
        }
    }

    override func draggingSession(_ session: NSDraggingSession, willBeginAt screenPoint: NSPoint) {
        didStartDrag = true
        coordinator?.cancelPendingEdit()
        super.draggingSession(session, willBeginAt: screenPoint)
    }

    override func keyDown(with event: NSEvent) {
        coordinator?.cancelPendingEdit()
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        let key: NativeFileTable.Key?
        switch event.keyCode {
        case 48 where modifiers.isEmpty: key = .tab
        case 49 where modifiers.subtracting(.shift).isEmpty: key = .space
        case 36 where modifiers.isEmpty, 76 where modifiers.isEmpty: key = .returnKey
        case 51 where modifiers.isEmpty: key = .backspace
        // Ziffernblock wie in Commander One: + auswählen, − abwählen, * umkehren
        case 69 where modifiers.isEmpty: key = .numPlus
        case 78 where modifiers.isEmpty: key = .numMinus
        case 67 where modifiers.isEmpty: key = .numStar
        // Pfeile links/rechts: Ordner zu-/aufklappen (auch mit ⌘ oder ⌥ wie im Finder)
        case 123 where modifiers.subtracting([.command, .option]).isEmpty: key = .left
        case 124 where modifiers.subtracting([.command, .option]).isEmpty: key = .right
        default: key = nil
        }
        if let key, coordinator?.handleKey(key, modifiers: modifiers) == true { return }
        super.keyDown(with: event)
    }

    override func layout() {
        LayoutTimer.measure("davon Tabellen (ohne Zellen)", in: self) { super.layout() }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let point = convert(event.locationInWindow, from: nil)
        return coordinator?.contextMenu(forClickedRow: row(at: point))
    }
}

// MARK: Zellen

final class TextCellView: NSTableCellView {
    private let label = NSTextField(labelWithString: "")

    override init(frame: NSRect) {
        super.init(frame: frame)
        label.lineBreakMode = .byTruncatingTail
        label.textColor = .secondaryLabelColor
        label.cell?.truncatesLastVisibleLine = true
        addSubview(label)
        textField = label
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) wird nicht unterstützt") }

    func configure(text: String, font: NSFont, alignRight: Bool) {
        if label.stringValue != text { label.stringValue = text }
        if label.font != font { label.font = font }
        label.alignment = alignRight ? .right : .left
        contentChanged = true
        needsLayout = true
    }

    private var laidOutSize = NSSize.zero
    private var contentChanged = true

    override func layout() {
        super.layout()
        // Nur neu anordnen, wenn sich Größe oder Inhalt geändert haben (beim Verkleinern ändert sich meist nichts)
        guard contentChanged || bounds.size != laidOutSize else { return }
        LayoutTimer.measure("davon Zellen", in: self) {
            let height = ceil(label.intrinsicContentSize.height)
            label.frame = NSRect(x: 0, y: floor((bounds.height - height) / 2), width: bounds.width, height: height)
        }
        laidOutSize = bounds.size
        contentChanged = false
    }
}

final class NameCellView: NSTableCellView {
    private let icon = NSImageView()
    private let nameLabel = NSTextField(labelWithString: "")
    private let subtitleLabel = NSTextField(labelWithString: "")
    private let dots = TagDotsView()
    /// Git-Status als Buchstabe rechts in der Zelle (M, U, A …)
    private let gitLabel = NSTextField(labelWithString: "")
    private var iconSize: CGFloat = 16
    /// Aufklapp-Dreieck (Listenansicht wie im Finder)
    private let disclosure = NSButton()
    private var outlineEnabled = false
    private var depth = 0
    var onToggle: ((Bool) -> Void)?
    static let disclosureWidth: CGFloat = 16
    static let indentPerLevel: CGFloat = 16

    override init(frame: NSRect) {
        super.init(frame: frame)
        icon.imageScaling = .scaleProportionallyUpOrDown
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.cell?.truncatesLastVisibleLine = true
        subtitleLabel.lineBreakMode = .byTruncatingHead
        subtitleLabel.textColor = .secondaryLabelColor
        subtitleLabel.font = NSFont.preferredFont(forTextStyle: .caption1)
        gitLabel.font = .monospacedSystemFont(ofSize: 10, weight: .bold)
        gitLabel.alignment = .center
        gitLabel.isHidden = true
        disclosure.bezelStyle = .disclosure
        disclosure.setButtonType(.pushOnPushOff)
        disclosure.title = ""
        disclosure.isHidden = true
        disclosure.target = self
        disclosure.action = #selector(disclosureClicked(_:))
        disclosure.refusesFirstResponder = true
        for view in [disclosure, icon, nameLabel, subtitleLabel, dots, gitLabel] as [NSView] { addSubview(view) }
        imageView = icon
        textField = nameLabel
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) wird nicht unterstützt") }

    func configure(item: FileItem, font: NSFont, iconSize: CGFloat, folderColor: NSColor?, subtitle: String?) {
        icon.image = IconCache.icon(for: item.url)
        self.iconSize = iconSize
        if nameLabel.stringValue != item.name { nameLabel.stringValue = item.name }
        // Von Git ignoriert: Name kursiv in Zweitfarbe, Symbol voll – unsichtbare Dateien sind dagegen
        // als ganze Zeile abgeblendet (alphaValue im Coordinator). So lassen sich beide unterscheiden.
        let ignored = item.gitStatus == .ignored
        let shownFont = ignored ? NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask) : font
        if nameLabel.font != shownFont { nameLabel.font = shownFont }
        nameLabel.textColor = item.isBrowsableFolder ? (folderColor ?? .labelColor) : .labelColor
        let tip = ignored ? String(localized: "Von Git ignoriert") : nil
        toolTip = tip
        nameLabel.toolTip = tip
        if let git = item.gitStatus {
            let color = Self.color(for: git)
            gitLabel.stringValue = git.letter
            gitLabel.textColor = color
            gitLabel.toolTip = tip ?? "Git: \(git.title)"
            gitLabel.isHidden = false
            nameLabel.textColor = ignored ? .secondaryLabelColor : color
        } else if !gitLabel.isHidden {
            gitLabel.isHidden = true
        }
        dots.colors = item.tagList.compactMap { FinderTag.color(for: $0).map { NSColor($0) } }
        subtitleLabel.isHidden = subtitle == nil
        subtitleLabel.stringValue = subtitle ?? ""
        contentChanged = true
        needsLayout = true
    }

    /// Einrückung und Dreieck. `enabled` = Platz für Dreiecke reservieren (normale Ordneransicht).
    func configureOutline(enabled: Bool, depth: Int, expandable: Bool, expanded: Bool) {
        let changed = outlineEnabled != enabled || self.depth != (enabled ? depth : 0)
        outlineEnabled = enabled
        self.depth = enabled ? depth : 0
        if changed {
            contentChanged = true
            needsLayout = true
            // Wiederverwendete Zellen behalten ihre Größe – AppKit ruft layout() dann nicht zuverlässig auf
            // und die Einrückung bliebe die der vorigen Zeile. Deshalb sofort neu anordnen.
            if bounds.width > 0 { arrange(); laidOutSize = bounds.size }
        }
        disclosure.isHidden = !expandable
        disclosure.state = expanded ? .on : .off
        disclosure.toolTip = expanded ? String(localized: "Zuklappen (⌥ mit Unterordnern)")
                                      : String(localized: "Aufklappen (⌥ mit Unterordnern)")
    }

    @objc private func disclosureClicked(_ sender: NSButton) {
        let recursive = NSApp.currentEvent?.modifierFlags.contains(.option) ?? false
        onToggle?(recursive)
    }

    /// Bereich des Namenstexts (für „Klick in den Namen = umbenennen“)
    var nameTextRect: NSRect {
        let textWidth = ceil(nameLabel.attributedStringValue.size().width) + 6
        var rect = nameLabel.frame
        rect.size.width = min(rect.width, textWidth)
        return rect.insetBy(dx: 0, dy: -2)
    }

    var editedName: String { renameField?.stringValue ?? nameLabel.stringValue }

    private var isEditingName = false
    /// Eigenes Eingabefeld über der Tabelle (wie im Finder): bricht lange Namen um und darf
    /// nach unten über die Nachbarzeilen wachsen.
    private var renameField: RenameField?

    /// Macht den Namen bearbeitbar und markiert ihn ohne Endung (wie im Finder)
    func beginEditing(delegate: any NSTextFieldDelegate) {
        guard renameField == nil, let host = enclosingTableView else { return }
        isEditingName = true
        let field = RenameField(name: nameLabel.stringValue)
        field.font = nameLabel.font
        field.delegate = delegate
        // Links bündig mit dem Namen, rechts bis zum Ende der Namensspalte
        let start = convert(nameLabel.frame, to: host)
        let end = convert(bounds, to: host)
        field.anchor = NSRect(x: start.minX, y: start.minY,
                              width: max(start.width, end.maxX - start.minX - 4), height: start.height)
        host.addSubview(field)
        field.fitHeight()
        renameField = field
        nameLabel.alphaValue = 0
        guard window?.makeFirstResponder(field) == true, let editor = field.currentEditor() else { return }
        let name = field.stringValue as NSString
        let base = name.deletingPathExtension as NSString
        let length = name.pathExtension.isEmpty || base.length == 0 ? name.length : base.length
        editor.selectedRange = NSRange(location: 0, length: length)
    }

    func endEditing(restoring name: String) {
        isEditingName = false
        renameField?.delegate = nil
        renameField?.removeFromSuperview()
        renameField = nil
        nameLabel.alphaValue = 1
        nameLabel.stringValue = name
        contentChanged = true
        needsLayout = true
    }

    private var enclosingTableView: NSTableView? {
        var view = superview
        while let current = view, !(current is NSTableView) { view = current.superview }
        return view as? NSTableView
    }
    private var laidOutSize = NSSize.zero
    private var contentChanged = true

    override func layout() {
        super.layout()
        guard contentChanged || bounds.size != laidOutSize else { return }
        LayoutTimer.measure("davon Zellen", in: self) { arrange() }
        laidOutSize = bounds.size
        contentChanged = false
    }

    private func arrange() {
        let indent = outlineEnabled ? CGFloat(depth) * Self.indentPerLevel : 0
        let iconX = outlineEnabled ? indent + Self.disclosureWidth + 2 : 2
        if outlineEnabled {
            disclosure.frame = NSRect(x: indent, y: floor((bounds.height - 14) / 2), width: Self.disclosureWidth, height: 14)
        }
        icon.frame = NSRect(x: iconX, y: floor((bounds.height - iconSize) / 2), width: iconSize, height: iconSize)
        let textX = iconX + iconSize + 6
        let gitWidth: CGFloat = gitLabel.isHidden ? 0 : 16
        let available = max(0, bounds.width - textX - gitWidth)
        if !gitLabel.isHidden {
            let height = ceil(gitLabel.intrinsicContentSize.height)
            gitLabel.frame = NSRect(x: bounds.width - gitWidth, y: floor((bounds.height - height) / 2), width: gitWidth, height: height)
        }
        let dotsWidth = dots.intrinsicContentSize.width
        let nameHeight = ceil(nameLabel.intrinsicContentSize.height)
        // Ohne Tags: volle Breite. Mit Tags: so breit wie der Text (gemessen am Text selbst – intrinsicContentSize
        // eines kürzenden Labels hängt von seinem alten Rahmen ab und schnitt Namen fälschlich ab).
        var nameWidth = available
        if dotsWidth > 0, !isEditingName {
            let textWidth = ceil(nameLabel.attributedStringValue.size().width) + 6
            nameWidth = min(textWidth, max(0, available - dotsWidth - 4))
        }
        if subtitleLabel.isHidden {
            nameLabel.frame = NSRect(x: textX, y: floor((bounds.height - nameHeight) / 2), width: nameWidth, height: nameHeight)
        } else {
            let subtitleHeight = ceil(subtitleLabel.intrinsicContentSize.height)
            let top = floor((bounds.height - nameHeight - subtitleHeight) / 2)
            // NSTableCellView ist nicht gespiegelt: y zählt von unten
            subtitleLabel.frame = NSRect(x: textX, y: top, width: available, height: subtitleHeight)
            nameLabel.frame = NSRect(x: textX, y: top + subtitleHeight, width: nameWidth, height: nameHeight)
        }
        dots.frame = NSRect(x: nameLabel.frame.maxX + 4, y: nameLabel.frame.midY - 5, width: dotsWidth, height: 10)
    }
}

extension NameCellView {
    /// Farben wie in gängigen Editoren: geändert orange, neu grün, gelöscht/Konflikt rot, ignoriert grau
    static func color(for status: GitFileStatus) -> NSColor {
        switch status {
        case .modified, .renamed: .systemOrange
        case .added, .untracked: .systemGreen
        case .deleted, .conflicted: .systemRed
        case .ignored: .secondaryLabelColor
        }
    }
}

/// Farbpunkte der Finder-Tags (max. 3, leicht überlappend)
final class TagDotsView: NSView {
    var colors: [NSColor] = [] {
        didSet {
            if colors != oldValue {
                isHidden = colors.isEmpty
                needsDisplay = true
            }
        }
    }

    override var intrinsicContentSize: NSSize {
        let count = min(colors.count, 3)
        return NSSize(width: count == 0 ? 0 : CGFloat(count) * 6 + 3, height: 10)
    }

    override func draw(_ dirtyRect: NSRect) {
        for (index, color) in colors.prefix(3).enumerated() {
            let rect = NSRect(x: CGFloat(index) * 6, y: 0.5, width: 9, height: 9)
            let path = NSBezierPath(ovalIn: rect)
            color.setFill()
            path.fill()
            NSColor.textBackgroundColor.setStroke()
            path.lineWidth = 1
            path.stroke()
        }
    }
}

// MARK: Spalten

@MainActor
struct FileColumn {
    let id: String
    let title: String
    let minWidth: CGFloat
    let width: CGFloat
    var hiddenByDefault = false
    var alignRight = false
    let keyPath: PartialKeyPath<FileItem>
    let text: (FileItem) -> String

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("dMMMyyyyjjmm")
        return formatter
    }()

    private static func date(_ date: Date) -> String {
        date == .distantPast ? "--" : dateFormatter.string(from: date)
    }

    static let all: [FileColumn] = [
        FileColumn(id: "name", title: String(localized: "Name"), minWidth: 160, width: 260, keyPath: \FileItem.name) { $0.name },
        FileColumn(id: "modified", title: String(localized: "Änderungsdatum"), minWidth: 110, width: 140, keyPath: \FileItem.modified) { FileColumn.date($0.modified) },
        FileColumn(id: "size", title: String(localized: "Größe"), minWidth: 60, width: 80, alignRight: true, keyPath: \FileItem.size) { $0.sizeText },
        FileColumn(id: "kind", title: String(localized: "Art"), minWidth: 80, width: 120, keyPath: \FileItem.kind) { $0.kind },
        FileColumn(id: "created", title: String(localized: "Erstellt"), minWidth: 110, width: 140, hiddenByDefault: true, keyPath: \FileItem.created) { FileColumn.date($0.created) },
        FileColumn(id: "accessed", title: String(localized: "Zuletzt geöffnet"), minWidth: 110, width: 140, hiddenByDefault: true, keyPath: \FileItem.accessed) { FileColumn.date($0.accessed) },
        FileColumn(id: "extension", title: String(localized: "Erweiterung"), minWidth: 50, width: 70, hiddenByDefault: true, keyPath: \FileItem.fileExtension) { $0.fileExtension },
        FileColumn(id: "tags", title: String(localized: "Tags"), minWidth: 60, width: 100, hiddenByDefault: true, keyPath: \FileItem.tags) { $0.tags },
        FileColumn(id: "permissions", title: String(localized: "Rechte"), minWidth: 110, width: 130, hiddenByDefault: true, keyPath: \FileItem.permissions) { $0.permissions },
        FileColumn(id: "owner", title: String(localized: "Eigentümer"), minWidth: 70, width: 90, hiddenByDefault: true, keyPath: \FileItem.owner) { $0.owner },
    ]

    static let byID: [String: FileColumn] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    /// Spalten-ID zur Sortierung (für den Pfeil im Spaltenkopf)
    static func key(for comparator: KeyPathComparator<FileItem>) -> String? {
        all.first { $0.keyPath == comparator.keyPath }?.id
    }

    /// Sortierung wie bisher bei SwiftUIs `TableColumn(value:)`: Texte „natürlich“ (Datei2 vor Datei10)
    static func comparator(for key: String, ascending: Bool) -> KeyPathComparator<FileItem>? {
        let order: SortOrder = ascending ? .forward : .reverse
        switch key {
        case "name": return KeyPathComparator(\FileItem.name, comparator: .localizedStandard, order: order)
        case "modified": return KeyPathComparator(\FileItem.modified, order: order)
        case "size": return KeyPathComparator(\FileItem.size, order: order)
        case "kind": return KeyPathComparator(\FileItem.kind, comparator: .localizedStandard, order: order)
        case "created": return KeyPathComparator(\FileItem.created, order: order)
        case "accessed": return KeyPathComparator(\FileItem.accessed, order: order)
        case "extension": return KeyPathComparator(\FileItem.fileExtension, comparator: .localizedStandard, order: order)
        case "tags": return KeyPathComparator(\FileItem.tags, comparator: .localizedStandard, order: order)
        case "permissions": return KeyPathComparator(\FileItem.permissions, comparator: .localizedStandard, order: order)
        case "owner": return KeyPathComparator(\FileItem.owner, comparator: .localizedStandard, order: order)
        default: return nil
        }
    }

    static func font(for size: AppSettings.ListSize) -> NSFont {
        switch size {
        case .small: NSFont.preferredFont(forTextStyle: .callout)
        case .medium: NSFont.preferredFont(forTextStyle: .body)
        case .large: NSFont.preferredFont(forTextStyle: .title3)
        }
    }
}


/// Eingabefeld fürs Umbenennen in der Liste: mehrzeilig mit Wortumbruch, wächst mit dem Text nach unten.
final class RenameField: NSTextField {
    /// Oberkante, linker Rand und Breite (Koordinaten der Tabelle); die Höhe passt sich dem Text an
    var anchor = NSRect.zero

    convenience init(name: String) {
        self.init(frame: .zero)
        stringValue = name
        isEditable = true
        isSelectable = true
        isBezeled = false
        isBordered = false
        drawsBackground = true
        backgroundColor = .textBackgroundColor
        textColor = .labelColor
        focusRingType = .none
        usesSingleLineMode = false
        maximumNumberOfLines = 0
        lineBreakMode = .byWordWrapping
        cell?.wraps = true
        cell?.isScrollable = false
        wantsLayer = true
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.keyboardFocusIndicatorColor.cgColor
        layer?.cornerRadius = 3
    }

    func fitHeight() {
        guard let cell else { return }
        // Während der Eingabe steht der aktuelle Text im Feldeditor
        let text = currentEditor()?.string ?? stringValue
        let measuring = cell.copy() as? NSCell ?? cell
        measuring.stringValue = text
        let needed = ceil(measuring.cellSize(forBounds: NSRect(x: 0, y: 0, width: anchor.width, height: 10_000)).height)
        let height = max(anchor.height, needed)
        // Die Tabelle ist gespiegelt (y nach unten): Oberkante bleibt, das Feld wächst nach unten
        let rect = (superview?.isFlipped ?? true)
            ? NSRect(x: anchor.minX, y: anchor.minY, width: anchor.width, height: height)
            : NSRect(x: anchor.minX, y: anchor.maxY - height, width: anchor.width, height: height)
        if frame != rect { frame = rect }
    }

    override func textDidChange(_ notification: Notification) {
        super.textDidChange(notification)
        fitHeight()
    }
}
