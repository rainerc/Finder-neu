import SwiftUI
import AppKit

struct PaneView: View {
    @Environment(BrowserState.self) private var browser
    let side: PaneSide
    var focus: FocusState<PaneSide?>.Binding

    private var isActive: Bool { browser.activeSide == side }
    /// Tab-Leiste in beiden Fenstern, sobald eines mehr als einen Tab hat
    private var showsTabBar: Bool {
        browser.group(side).tabs.count > 1 || browser.group(side == .left ? .right : .left).tabs.count > 1
    }

    var body: some View {
        @Bindable var pane = browser.pane(side)
        let group = browser.group(side)
        let settings = browser.settings

        VStack(spacing: 0) {
            // Tab-Leiste in beiden Fenstern, sobald eines Tabs hat – sonst stehen Titel,
            // Pfadleiste und Spaltenköpfe links und rechts auf verschiedener Höhe.
            if showsTabBar {
                TabBar(group: group) { browser.activeSide = side }
                Divider()
            }
            if settings.showPaneTitles {
                PaneTitle(pane: pane, isActive: isActive)
                    .background(
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture { browser.activeSide = side }
                    )
            }
            if let remote = pane.remote {
                RemotePaneView(remote: remote, pane: pane, side: side)
            } else {
                localContent(pane: pane, group: group, settings: settings)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: pane.selection) {
            // Offenes Quick-Look-Fenster folgt der Auswahl im aktiven Fenster (wie im Finder).
            if isActive { QuickLookController.shared.update(pane.selectedItems.map(\.url)) }
        }
        .overlay(alignment: .top) {
            // Markierung des aktiven Fensters
            Rectangle()
                .fill(isActive ? settings.activeColor : .clear)
                .frame(height: 3)
        }
    }

    /// Kopf, Leisten, Inhalt und Statuszeile eines Ordners auf dem Mac
    @ViewBuilder
    private func localContent(pane: PaneState, group: PaneGroup, settings: AppSettings) -> some View {
            if !browser.debugHideHeader {
                Group {
                    if settings.compactLayout {
                        SlimPaneHeader(pane: pane, isActive: isActive, onActivate: { browser.activeSide = side })
                    } else {
                        // „Neuer Tab“ im Kopf nur ohne Tab-Leiste – sonst gibt es dafür das „+“ der Leiste
                        PaneHeader(pane: pane, showsNewTabButton: !showsTabBar, onNewTab: {
                            browser.activeSide = side
                            browser.newTab()
                        }, onActivate: { browser.activeSide = side })
                    }
                }
                // Klick auf freie Fläche aktiviert das Fenster. Als Hintergrund, damit Knöpfe und
                // Pfad-Elemente ihre Klicks selbst bekommen (ein Gesten-Modifier darüber schluckte sie).
                .background(
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { browser.activeSide = side }
                )
                Divider()
            }
            if pane.isSearchBarVisible {
                SearchBar(pane: pane)
                    .id(pane.searchBarResetToken)
                Divider()
            }
            if pane.isBrowsingArchive {
                Label("Entpackte Kopie eines Archivs – Änderungen wirken sich nicht auf das Archiv aus.", systemImage: "archivebox")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(.yellow.opacity(0.15))
                Divider()
            }

            if pane.isBranchView {
                BranchViewBanner(pane: pane)
                Divider()
            }
            if TrashService.isTrash(pane.currentURL), pane.activeSearch == nil {
                TrashBanner(pane: pane, onActivate: { browser.activeSide = side })
                Divider()
            }
            if pane.isQuickFilterVisible {
                QuickFilterBar(pane: pane)
                Divider()
            }
            if let ids = pane.onlySelectedIDs {
                OnlySelectedBanner(pane: pane, count: ids.count)
                Divider()
            }

            if browser.debugNoVSplit && !browser.showPanePreview {
                // Layout-Test: ohne VSplitView
                listArea(pane: pane, settings: settings)
            } else {
                VSplitView {
                    listArea(pane: pane, settings: settings)
                    // Vorschaubereich unten im Fenster (⌃⌘P)
                    if browser.showPanePreview {
                        PanePreview(pane: pane)
                            .frame(minHeight: 110, idealHeight: 200, maxHeight: .infinity)
                    }
                }
            }

            // Pfadleiste unten wie im Finder (nur im normalen Layout; das ruhige Layout zeigt sie im schmalen Kopf)
            if !settings.compactLayout {
                Divider()
                PaneFooterPathBar(pane: pane, onActivate: { browser.activeSide = side })
            }
            if !browser.debugHideStatus {
                Divider()
                PaneStatusBar(pane: pane)
            }
    }

    /// Ordnerinhalt (Liste, Raster, Spalten, Galerie) bzw. Fehlermeldung
    @ViewBuilder
    private func listArea(pane: PaneState, settings: AppSettings) -> some View {
        Group {
            if let error = pane.errorMessage {
                ContentUnavailableView {
                    Label("Ordner nicht lesbar", systemImage: "lock.fill")
                } description: {
                    Text(error)
                } actions: {
                    if pane.errorIsPermission, Distribution.isSandboxed, !VolumeAccess.shared.covers(pane.currentURL) {
                        // Store-Version: Ordner/Laufwerk per Öffnen-Dialog freigeben (Security-Scoped Bookmark)
                        Button("Zugriff erlauben …") {
                            if VolumeAccess.shared.requestAccess(suggesting: pane.currentURL) != nil {
                                pane.reload()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        Button("Erneut versuchen") { pane.reload() }
                    } else if pane.errorIsPermission {
                        Button("Festplattenvollzugriff öffnen") {
                            SystemSettings.open(.fullDiskAccess)
                        }
                        .buttonStyle(.borderedProminent)
                        Button("Erneut versuchen") { pane.reload() }
                    }
                }
            } else if pane.activeSearch != nil, pane.items.isEmpty, !pane.isSearchRunning {
                ContentUnavailableView.search
            } else if pane.viewMode == .list || ((pane.viewMode == .columns || pane.viewMode == .tree) && pane.activeSearch != nil) {
                // Suchergebnisse kommen aus vielen Ordnern – die Spaltenansicht passt dafür nicht, dann Liste.
                // Symbole, Miniaturen und Galerie zeigen die Treffer wie einen Ordner.
                fileTable(pane: pane, settings: settings)
            } else if pane.viewMode == .tree {
                FolderTreePane(pane: pane, side: side)
            } else if pane.viewMode == .columns {
                keyHandling(
                    ColumnBrowserView(pane: pane, side: side, onOpen: { open($0, in: pane) }) { ids in
                        fileMenu(ids, pane: pane)
                    }
                    .focusable()
                    .focusEffectDisabled(),
                    pane: pane
                )
            } else if pane.viewMode == .gallery {
                keyHandling(
                    GalleryView(pane: pane, onOpen: { open($0, in: pane) }) { ids in
                        fileMenu(ids, pane: pane)
                    }
                    .focusable()
                    .focusEffectDisabled(),
                    pane: pane
                )
            } else {
                keyHandling(
                    FileGridView(pane: pane, mode: pane.viewMode, onOpen: { open($0, in: pane) }) { ids in
                        fileMenu(ids, pane: pane)
                    }
                    .focusable()
                    .focusEffectDisabled(),
                    pane: pane
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)   // Liste füllt immer die volle Höhe
        // Freie Fläche: Ablegen im angezeigten Ordner
        .background(FileDragDropArea(folder: pane.currentURL) { urls, folder, copyOnly in
            browser.drop(urls, intoFolder: folder, copyOnly: copyOnly)
        })
        .frame(minHeight: 120)
    }

    // MARK: Tastatur

    private func keyHandling(_ content: some View, pane: PaneState) -> some View {
        content
            .focused(focus, equals: side)
            .onKeyPress(.tab) {
                browser.toggleActivePane()
                return .handled
            }
            // Leertaste = Schnellansicht; ⇧-Leertaste = immer Quick Look, auch bei Ordnern (XRay).
            // (⌥-Leertaste ist oft von Alfred/Spotlight belegt.)
            .onKeyPress(keys: [.space]) { press in
                browser.toggleQuickLook(forceSystemPreview: press.modifiers.contains(.shift))
                return .handled
            }
            .onKeyPress(.return) {
                guard pane.viewMode != .list, !pane.selection.isEmpty else { return .ignored }
                open(pane.selection, in: pane)
                return .handled
            }
            .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
                guard pane.viewMode != .list, press.modifiers.isEmpty else { return .ignored }
                if pane.viewMode == .columns, press.key == .leftArrow {
                    pane.goUp()   // Spalte nach links: übergeordneter Ordner, bisheriger Ordner bleibt markiert
                } else if pane.viewMode == .columns, press.key == .rightArrow {
                    // Spalte nach rechts: in den markierten Ordner, erstes Objekt auswählen
                    let selected = pane.selectedItems
                    guard selected.count == 1, let folder = selected[0].folderTarget else { return .handled }
                    pane.navigate(to: folder)
                    if let first = pane.items.first { pane.selection = [first.id] }
                } else {
                    moveSelection(in: pane, forward: press.key == .rightArrow || press.key == .downArrow)
                }
                return .handled
            }
            .onKeyPress(.delete, phases: .down) { press in
                guard press.modifiers.isEmpty else { return .ignored }
                pane.goUp()   // Backspace = übergeordneter Ordner
                return .handled
            }
    }

    // MARK: Liste

    /// Native Liste (NSTableView) – siehe `NativeFileTable` (SwiftUIs Table ruckelte beim Verkleinern).
    private func fileTable(pane: PaneState, settings: AppSettings) -> some View {
        @Bindable var pane = pane
        return NativeFileTable(
            items: pane.items,
            selection: $pane.selection,
            sortOrder: $pane.sortOrder,
            searching: pane.activeSearch != nil || pane.isBranchView,
            contentKey: pane.currentURL.path + (pane.activeSearch == nil ? "" : "#suche") + (pane.isBranchView ? "#zweig" : ""),
            relativeFolder: { pane.relativeFolder(of: $0) },
            style: NativeFileTable.Style(
                listSize: settings.listSize,
                alternatingRows: settings.alternatingRows,
                folderColor: settings.folderColor.map { NSColor($0) },
                dimHidden: settings.showHiddenDimmed
            ),
            isActive: isActive,
            onActivate: { if browser.activeSide != side { browser.activeSide = side } },
            onOpen: { open($0, in: pane) },
            menu: { fileMenuEntries($0, pane: pane) },
            onKey: { key, modifiers in handleTableKey(key, modifiers: modifiers, pane: pane) },
            onRename: { item, name in browser.renameItem(item, to: name, in: pane) },
            outline: pane.canExpandFolders,
            expandedFolders: pane.expandedFolders,
            onToggleExpand: { item, recursive in pane.toggleExpanded(item.url, recursive: recursive) },
            onSetExpanded: { item, expand, recursive in pane.setExpanded(item.url, expand, recursive: recursive) },
            dropFolder: pane.currentURL,
            onDropFiles: { urls, folder, copyOnly in
                browser.drop(urls, intoFolder: folder, copyOnly: copyOnly)
            }
        )
    }

    private func handleTableKey(_ key: NativeFileTable.Key, modifiers: NSEvent.ModifierFlags, pane: PaneState) -> Bool {
        switch key {
        case .tab:
            browser.toggleActivePane()
            return true
        case .space:
            // Leertaste = Schnellansicht; ⇧-Leertaste = immer Quick Look, auch bei Ordnern (XRay)
            browser.toggleQuickLook(forceSystemPreview: modifiers.contains(.shift))
            return true
        case .returnKey:
            guard !pane.selection.isEmpty else { return false }
            open(pane.selection, in: pane)
            return true
        case .backspace:
            pane.goUp()   // Backspace = übergeordneter Ordner
            return true
        case .numPlus:
            browser.showSelectPattern(select: true)
            return true
        case .numMinus:
            browser.showSelectPattern(select: false)
            return true
        case .numStar:
            browser.invertSelection()
            return true
        case .left, .right:
            return false   // Auf-/Zuklappen erledigt die Tabelle selbst
        }
    }

    // MARK: Kontextmenü (Liste und Raster)

    /// SwiftUI-Darstellung des Kontextmenüs (Kurz, Miniaturen, Spalten, Galerie)
    private func fileMenu(_ ids: Set<FileItem.ID>, pane: PaneState) -> some View {
        MenuEntriesView(entries: fileMenuEntries(ids, pane: pane))
    }

    /// Inhalt des Kontextmenüs – gemeinsam für die native Liste (NSMenu) und die SwiftUI-Ansichten.
    private func fileMenuEntries(_ ids: Set<FileItem.ID>, pane: PaneState) -> [MenuEntry] {
        let selected = pane.items.filter { ids.contains($0.id) }
        var entries: [MenuEntry] = []
        guard !selected.isEmpty else {
            entries += newItemEntries + [
                .action(String(localized: "Einsetzen")) {
                    browser.activeSide = side
                    browser.pasteFromPasteboard(move: false)
                },
                .action(String(localized: "Informationen")) {
                    browser.activeSide = side
                    browser.showInfo()
                },
                .action(String(localized: "Suchen …")) {
                    browser.activeSide = side
                    browser.showSearch()
                },
                .action(String(localized: "Ordner zu Favoriten hinzufügen")) { browser.favorites.add([pane.currentURL]) },
                .action(String(localized: "Größen-Browser …")) {
                    browser.activeSide = side
                    browser.showSizeBrowser(for: pane.currentURL)
                },
                .action(String(localized: "Terminal hier öffnen")) { AppLauncher.openTerminal(at: pane.currentURL) },
                .divider,
            ]
            if TrashService.isTrash(pane.currentURL) {
                entries.append(.action(String(localized: "Papierkorb entleeren …"), destructive: true) {
                    browser.activeSide = side
                    browser.emptyTrash()
                })
                entries.append(.divider)
            }
            entries += previewToggleEntries
            return entries
        }

        entries.append(.action(String(localized: "Öffnen")) { open(ids, in: pane) })
        let folderURLs = selected.compactMap(\.folderTarget)
        if !folderURLs.isEmpty {
            entries.append(.action(String(localized: "In neuem Tab öffnen")) {
                browser.activeSide = side
                folderURLs.forEach { browser.openInNewTab($0) }
            })
        }
        let archives = selected.map(\.url).filter(ArchiveService.isArchive)
        if !archives.isEmpty {
            entries.append(.action(String(localized: "Mit Standard-App öffnen")) { browser.openWithDefaultApp(archives) })
        }
        let files = selected.filter { !$0.isBrowsableFolder }.map(\.url)
        if let first = files.first {
            var apps: [MenuEntry] = []
            for (index, app) in browser.applications(toOpen: first).prefix(15).enumerated() {
                let title = FileManager.default.displayName(atPath: app.path) + (index == 0 ? " " + String(localized: "(Standard)") : "")
                apps.append(.action(title, image: MenuEntry.icon(forFile: app.path)) { browser.open(files, with: app) })
            }
            apps += [.divider, .action(String(localized: "Andere …")) { browser.open(files, choosingApplication: true) }]
            entries.append(.submenu(String(localized: "Öffnen mit"), apps))
        }
        if selected.count == 1, selected[0].isPackage {
            entries.append(.action(String(localized: "Paketinhalt anzeigen")) {
                browser.activeSide = side
                browser.showPackageContents(selected[0].url)
            })
        }
        if pane.activeSearch != nil, selected.count == 1 {
            entries.append(.action(String(localized: "Im Ordner zeigen")) { pane.reveal(selected[0]) })
        }
        entries.append(.action(String(localized: "Schnellansicht")) {
            activate(pane, ids)
            browser.toggleQuickLook()
        })
        if !folderURLs.isEmpty {
            entries.append(.action(String(localized: "Quick Look des Systems")) {
                activate(pane, ids)
                browser.toggleQuickLook(forceSystemPreview: true)
            })
        }
        entries += previewToggleEntries
        entries.append(.action(String(localized: "Umbenennen …")) {
            activate(pane, ids)
            browser.beginRename()
        })
        entries += [
            .action(String(localized: "Im Texteditor umbenennen …")) {
                activate(pane, ids)
                browser.showRenameEditor()
            },
            .action(String(localized: "Attribute ändern …")) {
                activate(pane, ids)
                browser.showAttributes()
            },
            .action(String(localized: "Informationen")) {
                activate(pane, ids)
                browser.showInfo()
            },
            .action(String(localized: "Duplizieren")) {
                activate(pane, ids)
                browser.duplicateSelection()
            },
            .action(String(localized: "Alias erstellen")) {
                activate(pane, ids)
                browser.makeAliasForSelection()
            },
            // Wie im Finder: mit gedrückter ⌥-Taste wird daraus „… als Pfadname kopieren“.
            .withAlternate(
                .action(selected.count == 1 ? String(localized: "„\(selected[0].name)“ kopieren") : String(localized: "\(selected.count) Objekte kopieren")) {
                    activate(pane, ids)
                    browser.copySelectionToPasteboard()
                },
                alternate: .action(selected.count == 1 ? String(localized: "„\(selected[0].name)“ als Pfadname kopieren") : String(localized: "\(selected.count) Objekte als Pfadnamen kopieren")) {
                    activate(pane, ids)
                    browser.copyPathsToPasteboard()
                }
            ),
            .share(selected.map(\.url)),
            .divider,
        ]
        var tagEntries: [MenuEntry] = FinderTag.allCases.map { tag in
            let isSet = selected.allSatisfy { tag.isContained(in: $0.tagList) }
            return .action(tag.title + (isSet ? " ✓" : ""), image: MenuEntry.symbol("circle.fill", color: NSColor(tag.color))) {
                browser.toggleTag(tag, for: selected)
            }
        }
        tagEntries += [.divider, .action(String(localized: "Alle Tags entfernen")) { browser.removeAllTags(for: selected) }]
        entries += [
            .submenu(String(localized: "Tags"), tagEntries),
            .divider,
            .action(String(localized: "In anderes Fenster kopieren")) {
                activate(pane, ids)
                browser.copyToOtherPane()
            },
            .action(String(localized: "In anderes Fenster verschieben")) {
                activate(pane, ids)
                browser.moveToOtherPane()
            },
        ]
        entries += uploadEntries(ids, pane: pane)
        entries += [
            .divider,
            .action(String(localized: "Als ZIP komprimieren")) {
                activate(pane, ids)
                browser.compressSelection()
            },
            .action(String(localized: "Packen …")) {
                activate(pane, ids)
                browser.showPack()
            },
        ]
        if !archives.isEmpty {
            entries += [
                .action(String(localized: "Entpacken (hierher)")) {
                    activate(pane, ids)
                    browser.extractSelection(toOtherPane: false)
                },
                .action(String(localized: "Entpacken ins andere Fenster")) {
                    activate(pane, ids)
                    browser.extractSelection(toOtherPane: true)
                },
                .action(String(localized: "Archiv wie Ordner durchsehen")) {
                    activate(pane, ids)
                    if let archive = archives.first { browser.browseArchive(archive, in: pane) }
                },
                .action(String(localized: "Archivinhalt auflisten")) {
                    activate(pane, ids)
                    browser.listSelectedArchive()
                },
            ]
        }
        if selected.count == 1, !selected[0].isDirectory {
            if Int(selected[0].fileExtension) != nil {
                entries.append(.action(String(localized: "Teile hier zusammenfügen")) {
                    activate(pane, ids)
                    browser.joinSelectedParts(here: true)
                })
                entries.append(.action(String(localized: "Teile zusammenfügen (ins andere Fenster)")) {
                    activate(pane, ids)
                    browser.joinSelectedParts()
                })
            } else {
                entries.append(.action(String(localized: "Datei aufteilen …")) {
                    activate(pane, ids)
                    browser.showSplit()
                })
            }
        }
        // Neu anlegen auch bei markierten Objekten (rainerc/twinpanes-issues#24): Bei vollem
        // Fenster gibt es keine freie Fläche für das Ordnermenü. Angelegt wird im aktuellen Ordner.
        if pane.activeSearch == nil {
            entries.append(.divider)
            entries += newItemEntries
        }
        entries.append(.divider)
        entries.append(.action(String(localized: "Zur Sammelablage hinzufügen")) {
            activate(pane, ids)
            browser.addSelectionToDropStack()
        })
        entries.append(.action(String(localized: "Als Vorlage sichern")) {
            activate(pane, ids)
            browser.saveSelectionAsTemplates()
        })
        if !folderURLs.isEmpty {
            entries.append(.action(String(localized: "Zu Favoriten hinzufügen")) { browser.favorites.add(folderURLs) })
        }
        if selected.count == 1, selected[0].isDirectory {
            entries.append(.action(String(localized: "Größen-Browser …")) {
                activate(pane, ids)
                browser.showSizeBrowser(for: selected[0].url)
            })
        }
        entries += [
            .action(String(localized: "Pfad kopieren")) {
                activate(pane, ids)
                browser.copyPathsToPasteboard()
            },
            .action(ids.count > 1 ? String(localized: "Namen kopieren") : String(localized: "Name kopieren")) {
                activate(pane, ids)
                browser.copyNamesToPasteboard()
            },
            .action(String(localized: "Inhalt vergleichen …")) {
                activate(pane, ids)
                browser.showFileCompare()
            },
            .action(String(localized: "Terminal hier öffnen")) {
                activate(pane, ids)
                browser.openTerminal()
            },
            .action(String(localized: "Im Finder zeigen")) {
                activate(pane, ids)
                browser.revealInFinder()
            },
            .divider,
        ]
        if TrashService.isTrash(pane.currentURL) {
            entries += [
                .action(String(localized: "Zurücklegen")) {
                    activate(pane, ids)
                    browser.putBackSelection()
                },
                .action(String(localized: "Papierkorb entleeren …"), destructive: true) {
                    activate(pane, ids)
                    browser.emptyTrash()
                },
            ]
        } else {
            entries.append(.action(String(localized: "In den Papierkorb"), destructive: true) {
                activate(pane, ids)
                browser.trashSelection()
            })
        }
        entries.append(.action(String(localized: "Endgültig löschen …"), destructive: true) {
            activate(pane, ids)
            browser.deleteSelectionImmediately()
        })
        return entries
    }

    /// „Hochladen nach Server:Pfad“, wenn das andere Fenster einen Server zeigt, sonst Untermenü mit den
    /// gespeicherten Servern (rainerc/twinpanes-issues#34). Ohne gespeicherte Server kein Eintrag.
    private func uploadEntries(_ ids: Set<FileItem.ID>, pane: PaneState) -> [MenuEntry] {
        if let remote = browser.pane(side == .left ? .right : .left).remote {
            return [.action(String(localized: "Hochladen nach \(remote.connection.label):\(remote.path)")) {
                activate(pane, ids)
                browser.uploadSelectionToServer()
            }]
        }
        let servers = RemoteConnection.saved
        guard !servers.isEmpty else { return [] }
        return [.submenu(String(localized: "Hochladen auf Server"), servers.map { connection in
            .action(connection.label) {
                activate(pane, ids)
                browser.uploadSelectionToServer(connection)
            }
        })]
    }

    /// Vorschau unten / rechts ein- und ausschalten (mit Häkchen).
    /// „Neuer Ordner“ und „Neue Datei ▸“ im aktuellen Ordner – im Menü der freien Fläche und der Objekte
    private var newItemEntries: [MenuEntry] {
        [
            .action(String(localized: "Neuer Ordner")) {
                browser.activeSide = side
                browser.newFolder()
            },
            .submenu(String(localized: "Neue Datei"), TemplateStore.shared.templates.map { template -> MenuEntry in
                .action(template.name, image: MenuEntry.icon(forFile: template.url.path)) {
                    browser.activeSide = side
                    browser.newFile(from: template)
                }
            } + [.divider, .action(String(localized: "Vorlagen verwalten …")) { browser.showTemplates = true }]),
        ]
    }

    private var previewToggleEntries: [MenuEntry] {
        [
            .toggle(String(localized: "Vorschaubereich unten"), isOn: browser.showPanePreview) { browser.showPanePreview.toggle() },
            .toggle(String(localized: "Vorschau-Spalte rechts"), isOn: browser.showInspector) { browser.showInspector.toggle() },
        ]
    }

    /// Kontextmenü-Aktionen wirken auf die angeklickten Objekte in diesem Fenster.
    private func activate(_ pane: PaneState, _ ids: Set<FileItem.ID>) {
        browser.activeSide = side
        if !ids.isSubset(of: pane.selection) { pane.selection = ids }
    }

    /// Pfeiltasten in den Rasteransichten: vorheriges/nächstes Objekt.
    private func moveSelection(in pane: PaneState, forward: Bool) {
        guard !pane.items.isEmpty else { return }
        let current = pane.items.lastIndex { pane.selection.contains($0.id) }
        let next: Int
        if let current {
            next = forward ? min(current + 1, pane.items.count - 1) : max(current - 1, 0)
        } else {
            next = 0
        }
        pane.selection = [pane.items[next].id]
    }

    private func open(_ ids: Set<FileItem.ID>, in pane: PaneState) {
        browser.activeSide = side
        let items = pane.items.filter { ids.contains($0.id) }
        // Mehrere Ordner: nur den ersten betreten; Dateien alle öffnen.
        // Aliasse/Symlinks auf Ordner zählen wie Ordner.
        if let folder = items.first(where: \.opensAsFolder), items.count == 1 || items.allSatisfy(\.opensAsFolder) {
            browser.open(folder, in: pane)
        } else {
            items.filter { !$0.opensAsFolder }.forEach { browser.open($0, in: pane) }
        }
    }
}

struct PaneHeader: View {
    @Environment(BrowserState.self) private var browser
    let pane: PaneState
    /// Bei nur einem Tab ist die Tab-Leiste ausgeblendet – dann sitzt der „+“-Knopf hier.
    var showsNewTabButton = false
    var onNewTab: () -> Void = {}
    /// Fenster aktivieren (Klick in die Pfadleiste)
    var onActivate: () -> Void = {}

    var body: some View {
        HStack(spacing: 4) {
            Button("Zurück", systemImage: "chevron.left") { pane.goBack() }
                .disabled(!pane.canGoBack)
            Button("Vorwärts", systemImage: "chevron.right") { pane.goForward() }
                .disabled(!pane.canGoForward)
            Button("Nach oben", systemImage: "arrow.up") { pane.goUp() }
                .disabled(!pane.canGoUp)
            // Die Pfadleiste sitzt seit rainerc/twinpanes-issues#17 unter der Liste (`PaneFooterPathBar`),
            // hier war sie zwischen Navigation und Ansichtsknöpfen nicht mehr lesbar.
            RecentFoldersMenu(pane: pane, onActivate: onActivate)
            Spacer(minLength: 4)
            if showsNewTabButton {
                Button("Neuer Tab", systemImage: "plus.square.on.square", action: onNewTab)
                    .help("Neuer Tab (⌘T)")
            }
            Button("Suchen", systemImage: "magnifyingglass") { pane.isSearchBarVisible.toggle() }
                .help("Suchen (⌘F)")
            // Bei schmalem Fenster wird aus den fünf Segmenten ein Menü – so bleibt der Kopf zusammendrückbar
            // und beim Verkleinern des Fensters wird nicht die Seitenleiste schmaler.
            if !browser.debugHideViewPicker {
                // Eigene Symbolknöpfe statt segmentiertem Picker in ViewThatFits: Der kostete beim Verkleinern
                // des Fensters ~20 ms pro Schritt (Layout-Test, Build 76) und ließ es ruckeln.
                ViewModeButtons(pane: pane)
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
    }

}

/// Ansicht wählen (Liste, Kurz, Miniaturen, Spalten, Galerie) – schlanke Symbolknöpfe, billig im Layout.
struct ViewModeButtons: View {
    let pane: PaneState

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(ViewMode.allCases.enumerated()), id: \.element) { index, mode in
                let selected = pane.viewMode == mode
                Button {
                    pane.viewMode = mode
                } label: {
                    Image(systemName: mode.symbol)
                        .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                        .frame(width: 22, height: 18)
                        .background(selected ? Color.accentColor.opacity(0.18) : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 4))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .help("\(mode.title) (⌘\(index + 1))")
            }
        }
        .padding(2)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
        .fixedSize()
    }
}

/// Klickbare Pfadleiste: jeder Ordner im Pfad ist ein Sprungziel.
struct PathBar: View {
    @Environment(BrowserState.self) private var browser
    let url: URL
    /// Symbolgröße der Elemente (unten unter der Liste kleiner)
    var iconSize: CGFloat = 14
    let navigate: (URL) -> Void

    private var components: [URL] {
        var result: [URL] = []
        var current = url
        while true {
            result.insert(current, at: 0)
            if current.path == "/" { break }
            current = current.deletingLastPathComponent()
        }
        return result
    }

    var body: some View {
        if browser.debugHidePathBar {
            Text(url.lastPathComponent)   // Layout-Test: einfache Pfadanzeige
                .lineLimit(1)
                .frame(minWidth: 30, maxWidth: .infinity, alignment: .leading)
        } else {
            crumbs
        }
    }

    private var crumbs: some View {
        // Ohne ScrollView: Die horizontale ScrollView hat Klicks auf die Elemente nicht weitergegeben.
        // Bei Platzmangel werden die mittleren Ordnernamen gekürzt, der aktuelle Ordner bleibt lesbar.
        HStack(spacing: 2) {
            ForEach(Array(components.enumerated()), id: \.offset) { index, component in
                if index > 0 {
                    Image(systemName: "chevron.compact.right").foregroundStyle(.tertiary)
                }
                let isCurrent = index == components.count - 1
                PathCrumb(url: component, isCurrent: isCurrent, iconSize: iconSize, navigate: navigate)
                    .layoutPriority(isCurrent ? 2 : (index == 0 ? 1 : 0))
            }
        }
        // Darf beliebig schmal werden (Rest wird abgeschnitten) – sonst hält der Pfad das Fenster breit
        .frame(minWidth: 30, maxWidth: .infinity, alignment: .leading)
        .clipped()
    }
}

/// Ein Element der Pfadleiste: Klick springt in den Ordner, Rechtsklick bietet weitere Aktionen.
private struct PathCrumb: View {
    @Environment(BrowserState.self) private var browser
    let url: URL
    let isCurrent: Bool
    var iconSize: CGFloat = 14
    let navigate: (URL) -> Void
    @State private var hovering = false

    private var name: String {
        url.path == "/" ? "Macintosh HD" : FileManager.default.displayName(atPath: url.path)
    }

    var body: some View {
        HStack(spacing: 3) {
            Image(nsImage: IconCache.icon(for: url))
                .resizable()
                .frame(width: iconSize, height: iconSize)
            Text(name)
                .lineLimit(1)
                .truncationMode(.middle)
                .fontWeight(isCurrent ? .semibold : .regular)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
        .background(RoundedRectangle(cornerRadius: 5).fill(hovering ? Color.primary.opacity(0.1) : .clear))
        .contentShape(Rectangle())
        // Eigene Geste statt Button – hat Vorrang vor allen Gesten der umgebenden Ansichten.
        .highPriorityGesture(TapGesture().onEnded { open() })
        .onHover { hovering = $0 }
        .help(url.path)
        .contextMenu {
            Button("Öffnen") { open() }
            Button("In neuem Tab öffnen") {
                browser.newTab()
                browser.activePane.navigate(to: url)
            }
            Button("Im anderen Fenster öffnen") {
                browser.toggleActivePane()
                browser.activePane.navigate(to: url)
            }
            Divider()
            Button("Pfad kopieren") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(url.path, forType: .string)
            }
            Button("Name kopieren") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(url.lastPathComponent, forType: .string)
            }
            Button("Im Finder zeigen") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        }
    }

    private func open() {
        navigate(url)
    }
}

/// Pfadleiste unter der Liste, klein wie im Finder (rainerc/twinpanes-issues#17).
/// Während einer Suche zeigt sie den Ordner, in dem gesucht wird.
struct PaneFooterPathBar: View {
    let pane: PaneState
    var onActivate: () -> Void = {}

    var body: some View {
        PathBar(url: pane.currentURL, iconSize: 12) { url in
            pane.navigate(to: url)
            onActivate()
        }
        .font(.caption)
        .padding(.horizontal, 6)
        .padding(.vertical, 1)
    }
}

struct PaneStatusBar: View {
    let pane: PaneState

    var body: some View {
        let selected = pane.selectedItems
        let bytes = selected.filter { !$0.isBrowsableFolder }.reduce(Int64(0)) { $0 + $1.size }
        HStack {
            if pane.isSearchRunning {
                ProgressView().controlSize(.mini)
                Text("Suche läuft … \(pane.items.count) Treffer")
            } else if pane.activeSearch != nil {
                Text("\(pane.items.count) Treffer")
                if pane.items.count >= FileSearch.maxResults { Text("(Maximum erreicht)") }
            } else {
                Text("\(pane.items.count) Objekte")
            }
            if !selected.isEmpty {
                Text("· \(selected.count) ausgewählt")
                if bytes > 0 { Text("(\(bytes.formatted(.byteCount(style: .file))))") }
            }
            Spacer()
            if pane.activeSearch != nil, !pane.isSearchBarVisible {
                Button("Zurück zum Ordner", systemImage: "xmark.circle.fill") { pane.stopSearch() }
                    .buttonStyle(.borderless)
                    .help("Ergebnisliste schließen und wieder „\(pane.currentURL.lastPathComponent)“ zeigen")
            }
            if pane.showHidden { Image(systemName: "eye").help("Unsichtbare Dateien sichtbar") }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
    }
}

/// Schmaler Fensterkopf fürs ruhige Layout: nur der Pfad (links ausgerichtet), aktives Fenster farbig.
/// Schnellfilter über der Liste (wie Strg+S im Total Commander): Tippen schränkt die Liste ein, Esc schließt.
struct QuickFilterBar: View {
    @Bindable var pane: PaneState
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "line.3.horizontal.decrease.circle").foregroundStyle(.secondary)
            TextField("Filter – Name enthält … (auch * und ?)", text: $pane.quickFilter)
                .textFieldStyle(.plain)
                .focused($focused)
                .onSubmit { focused = false }
                .onExitCommand { pane.closeQuickFilter() }
            if !pane.quickFilter.isEmpty {
                Text("\(pane.items.count) von \(pane.allItems.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Button("Filter schließen", systemImage: "xmark.circle.fill") { pane.closeQuickFilter() }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Filter schließen (Esc)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(Color.accentColor.opacity(0.08))
        .onAppear { focused = true }
    }
}

/// Hinweis über der Liste, solange die Zweigansicht aktiv ist.
struct BranchViewBanner: View {
    let pane: PaneState

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "list.bullet.indent")
            Text("Zweigansicht: alle Dateien aus „\(pane.currentURL.lastPathComponent)“ und Unterordnern")
                .lineLimit(1)
                .truncationMode(.middle)
            if pane.isBranchLoading {
                ProgressView().controlSize(.small)
            } else {
                Text(pane.allItems.count >= 20_000 ? String(localized: "(\(pane.allItems.count)+, gekürzt)") : "(\(pane.allItems.count))")
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            Button("Zweigansicht beenden", systemImage: "xmark.circle.fill") { pane.toggleBranchView() }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Zurück zur normalen Ansicht (⌃⌘B)")
        }
        .font(.caption)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(Color.purple.opacity(0.10))
    }
}

/// Leiste über der Liste, wenn ein Fenster den Papierkorb zeigt: ursprünglicher Ort, Zurücklegen, Entleeren.
struct TrashBanner: View {
    @Environment(BrowserState.self) private var browser
    let pane: PaneState
    let onActivate: () -> Void

    private var originText: String? {
        let selected = pane.selectedItems
        guard selected.count == 1 else { return nil }
        guard let origin = TrashService.originalLocation(of: selected[0].url) else {
            return String(localized: "Ursprünglicher Ort unbekannt")
        }
        let folder = UserHome.abbreviate(origin.deletingLastPathComponent().path)
        return String(localized: "Ursprünglich in: \(folder)")
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: pane.allItems.isEmpty ? "trash" : "trash.fill")
            if let originText {
                Text(originText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(originText)
            } else {
                if pane.allItems.isEmpty {
                    Text("Der Papierkorb ist leer")
                } else {
                    Text("Papierkorb: \(pane.allItems.count) Objekte").lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            Button("Zurücklegen", systemImage: "arrow.uturn.backward") {
                onActivate()
                browser.putBackSelection()
            }
            .disabled(pane.selection.isEmpty)
            .help("Ausgewählte Objekte an ihren ursprünglichen Ort zurücklegen (⌘⌫)")
            Button("Entleeren …", systemImage: "trash.slash") {
                onActivate()
                browser.emptyTrash()
            }
            .disabled(pane.allItems.isEmpty && TrashService.allTrashes.count == 1)
            .help("Alle Papierkörbe endgültig entleeren (⇧⌘⌫)")
        }
        .buttonStyle(.borderless)
        .font(.caption)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(Color.gray.opacity(0.12))
    }
}

struct OnlySelectedBanner: View {
    let pane: PaneState
    let count: Int

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "line.3.horizontal.decrease.circle")
            Text("Nur Ausgewähltes: \(pane.items.count) von \(pane.allItems.count) Objekten")
                .lineLimit(1)
            Spacer(minLength: 4)
            Button("Alle zeigen") { pane.onlySelectedIDs = nil }
                .buttonStyle(.borderless)
                .help("Wieder alle Objekte des Ordners zeigen (⌃⌘I)")
        }
        .font(.caption)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(Color.blue.opacity(0.10))
    }
}

/// Menü „Zuletzt besuchte Ordner“ neben der Pfadleiste (wie in Commander One); aktueller Ordner mit Häkchen.
struct RecentFoldersMenu: View {
    let pane: PaneState
    var onActivate: () -> Void = {}
    private var recent: RecentFolders { RecentFolders.shared }

    var body: some View {
        Menu {
            ForEach(recent.urls, id: \.self) { url in
                Button {
                    pane.navigate(to: url)
                    onActivate()
                } label: {
                    if url == pane.currentURL, pane.activeSearch == nil {
                        Label(RecentFolders.displayPath(url), systemImage: "checkmark")
                    } else {
                        Text(RecentFolders.displayPath(url))
                    }
                }
            }
            if !recent.urls.isEmpty {
                Divider()
                Button("Liste leeren") { recent.clear() }
            }
        } label: {
            Image(systemName: "clock.arrow.circlepath")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Zuletzt besuchte Ordner")
    }
}

/// Überschrift eines Fensters: Symbol + Name des aktuellen Ordners (bzw. der Suche), daneben die Objektanzahl.
struct PaneTitle: View {
    @Environment(BrowserState.self) private var browser
    let pane: PaneState
    let isActive: Bool

    var body: some View {
        HStack(spacing: 6) {
            if pane.remote != nil {
                Image(systemName: "server.rack")
                    .frame(width: 18, height: 18)
            } else if let search = pane.activeSearch {
                Image(systemName: search.spotlightQuery != nil ? "sparkle.magnifyingglass" : "magnifyingglass")
                    .frame(width: 18, height: 18)
            } else {
                Image(nsImage: IconCache.icon(for: pane.currentURL))
                    .resizable()
                    .frame(width: 18, height: 18)
            }
            Text(pane.title)
                .font(.headline)
                .lineLimit(1)
                .truncationMode(.middle)
            if pane.remote == nil, let git = pane.gitInfo {
                Label(git.summary, systemImage: "arrow.triangle.branch")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help("Git-Repository \(git.root.path) – Branch \(git.branch)")
            }
            Spacer(minLength: 0)
            // Synchrones Blättern ein/aus – immer sichtbar, eingeschaltet farbig mit Beschriftung
            Button {
                browser.toggleSyncBrowsing()
            } label: {
                if browser.syncBrowsing {
                    Label("Synchron", systemImage: "link")
                } else {
                    Image(systemName: "link")
                }
            }
            .buttonStyle(.borderless)
            .font(.caption)
            .foregroundStyle(browser.syncBrowsing ? Color.accentColor : Color.secondary)
            .help(browser.syncBrowsing
                  ? String(localized: "Synchrones Blättern ist an – Klick schaltet es aus (⌃⌘Y)")
                  : String(localized: "Synchrones Blättern: das andere Fenster wechselt mit in Unterordner und nach oben (⌃⌘Y)"))
        }
        .foregroundStyle(isActive ? .primary : .secondary)
        .padding(.horizontal, 10)
        .padding(.top, 6)
        .padding(.bottom, 2)
        .frame(minWidth: 30)
        .background(isActive ? browser.settings.activeColor.opacity(0.08) : .clear)
        .help(pane.currentURL.path)
    }
}

struct SlimPaneHeader: View {
    @Environment(BrowserState.self) private var browser
    let pane: PaneState
    let isActive: Bool
    var onActivate: () -> Void = {}

    var body: some View {
        HStack(spacing: 6) {
            if let search = pane.activeSearch {
                Image(systemName: search.spotlightQuery != nil ? "sparkle.magnifyingglass" : "magnifyingglass")
                Text(pane.title).bold().lineLimit(1)
                Spacer()
            } else {
                PathBar(url: pane.currentURL) { url in
                    pane.navigate(to: url)
                    onActivate()
                }
                RecentFoldersMenu(pane: pane, onActivate: onActivate)
                Spacer(minLength: 0)
            }
        }
        .font(.callout)
        .foregroundStyle(isActive ? .primary : .secondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(isActive ? browser.settings.activeColor.opacity(0.08) : .clear)
    }
}
