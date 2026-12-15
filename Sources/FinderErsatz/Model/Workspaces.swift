import Foundation
import AppKit
import Observation

/// Ein Tab im gesicherten Arbeitsbereich
struct WorkspaceTab: Codable, Hashable {
    var path: String
    var viewMode: String
    var showHidden: Bool
    /// Sortierung: Spalten-ID aus `FileColumn` und Richtung (rainerc/twinpanes-issues#18).
    /// Optional, damit ältere gespeicherte Stände ohne diese Angaben lesbar bleiben.
    var sortKey: String? = nil
    var sortAscending: Bool? = nil
}

/// Eine Seite (links/rechts) mit ihren Tabs
struct WorkspaceSide: Codable, Hashable {
    var tabs: [WorkspaceTab]
    var selected: Int
}

/// Arbeitsbereich (Path Finder P3): beide Fenster mit allen Tabs, Ordnern und Ansichten.
struct Workspace: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var left: WorkspaceSide
    var right: WorkspaceSide
    var activeIsLeft: Bool
    var showInspector: Bool
    var showPanePreview: Bool
    var saved = Date()

    /// Kurzbeschreibung für Listen: „Dokumente, Downloads | Bilder“
    var summary: String {
        func names(_ side: WorkspaceSide) -> String {
            side.tabs.map { URL(filePath: $0.path).lastPathComponent }.joined(separator: ", ")
        }
        return "\(names(left))  |  \(names(right))"
    }

    var tabCount: Int { left.tabs.count + right.tabs.count }
}

/// Gesicherte Arbeitsbereiche (UserDefaults `workspaces`) und der Stand beim letzten Beenden (`lastSession`).
@MainActor
@Observable
final class WorkspaceStore {
    static let shared = WorkspaceStore()

    private(set) var items: [Workspace] = []
    private let key = "workspaces"
    static let lastSessionKey = "lastSession"

    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([Workspace].self, from: data) {
            items = saved
        }
    }

    func workspace(named name: String) -> Workspace? {
        items.first { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }
    }

    /// Sichert; gleicher Name ersetzt den vorhandenen Eintrag (Position bleibt).
    func save(_ workspace: Workspace) {
        if let index = items.firstIndex(where: { $0.name.localizedCaseInsensitiveCompare(workspace.name) == .orderedSame }) {
            var replaced = workspace
            replaced.id = items[index].id
            items[index] = replaced
        } else {
            items.append(workspace)
        }
        persist()
    }

    /// Inhalt ersetzen, Name und Platz bleiben
    func update(_ id: Workspace.ID, with workspace: Workspace) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        var updated = workspace
        updated.id = id
        updated.name = items[index].name
        items[index] = updated
        persist()
    }

    func rename(_ id: Workspace.ID, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].name = trimmed
        persist()
    }

    func remove(_ ids: Set<Workspace.ID>) {
        items.removeAll { ids.contains($0.id) }
        persist()
    }

    func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        items.move(fromOffsets: source, toOffset: destination)
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(items) { UserDefaults.standard.set(data, forKey: key) }
    }

    // MARK: Letzter Stand

    static func saveLastSession(_ workspace: Workspace) {
        if let data = try? JSONEncoder().encode(workspace) {
            UserDefaults.standard.set(data, forKey: lastSessionKey)
        }
    }

    static func lastSession() -> Workspace? {
        guard let data = UserDefaults.standard.data(forKey: lastSessionKey) else { return nil }
        return try? JSONDecoder().decode(Workspace.self, from: data)
    }
}

extension BrowserState {
    /// Aktueller Stand beider Fenster als Arbeitsbereich
    func captureWorkspace(name: String) -> Workspace {
        func side(_ group: PaneGroup) -> WorkspaceSide {
            WorkspaceSide(tabs: group.tabs.map { pane in
                let sort = pane.folderSortOrder.first
                return WorkspaceTab(path: pane.currentURL.path, viewMode: pane.viewMode.rawValue, showHidden: pane.showHidden,
                                    sortKey: sort.flatMap(FileColumn.key(for:)),
                                    sortAscending: sort.map { $0.order == .forward })
            }, selected: group.selectedIndex)
        }
        return Workspace(name: name, left: side(left), right: side(right), activeIsLeft: activeSide == .left,
                         showInspector: showInspector, showPanePreview: showPanePreview)
    }

    /// Stellt einen Arbeitsbereich her. Fehlende Ordner werden durch den nächsten vorhandenen übergeordneten ersetzt.
    func apply(_ workspace: Workspace) {
        func panes(_ side: WorkspaceSide) -> [PaneState] {
            side.tabs.map { tab in
                let pane = PaneState(url: Self.existingFolder(tab.path))
                pane.viewMode = ViewMode(rawValue: tab.viewMode) ?? .list
                if tab.showHidden { pane.toggleHidden() }
                if let key = tab.sortKey,
                   let comparator = FileColumn.comparator(for: key, ascending: tab.sortAscending ?? true) {
                    pane.sortOrder = [comparator]
                }
                return pane
            }
        }
        left.replaceTabs(panes(workspace.left), selectedIndex: workspace.left.selected)
        right.replaceTabs(panes(workspace.right), selectedIndex: workspace.right.selected)
        activeSide = workspace.activeIsLeft ? .left : .right
        showInspector = workspace.showInspector
        showPanePreview = workspace.showPanePreview
    }

    /// Nächster vorhandener Ordner auf dem Pfad (z. B. bei ausgeworfenem Volume), sonst der Benutzerordner
    private static func existingFolder(_ path: String) -> URL {
        var url = URL(filePath: path).normalizedFileURL
        let fm = FileManager.default
        while url.path != "/" {
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue { return url }
            url = url.deletingLastPathComponent().normalizedFileURL
        }
        return UserHome.url.normalizedFileURL
    }

    func loadWorkspace(_ workspace: Workspace) {
        apply(workspace)
        flash(String(localized: "Arbeitsbereich „\(workspace.name)“ geladen"))
    }

    /// Namen abfragen (Dialog in ContentView), dann sichern
    func requestSaveWorkspace() {
        let titles = [left.current.title, right.current.title]
        saveWorkspaceName = titles[0] == titles[1] ? titles[0] : "\(titles[0]) + \(titles[1])"
        saveWorkspaceVisible = true
    }

    func commitSaveWorkspace() {
        let name = saveWorkspaceName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        let replaces = WorkspaceStore.shared.workspace(named: name) != nil
        WorkspaceStore.shared.save(captureWorkspace(name: name))
        flash(replaces ? String(localized: "Arbeitsbereich „\(name)“ aktualisiert")
                       : String(localized: "Arbeitsbereich „\(name)“ gesichert"))
    }

    /// Beim Beenden aufgerufen
    func saveLastSession() {
        WorkspaceStore.saveLastSession(captureWorkspace(name: "lastSession"))
    }

    /// Beim Start (wenn eingeschaltet) den Stand vom letzten Beenden herstellen
    func restoreLastSessionIfWanted() {
        guard settings.restoreLastSession, let last = WorkspaceStore.lastSession() else { return }
        apply(last)
    }
}
