import Foundation
import AppKit
import Observation

/// Ein Tab im gesicherten Arbeitsbereich
struct WorkspaceTab: Codable, Hashable {
    var path: String
    var viewMode: String
    var showHidden: Bool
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
    /// Verzögertes Sichern des letzten Stands (`BrowserState.scheduleSessionSave`)
    static var pendingSessionSave: Task<Void, Never>?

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
                WorkspaceTab(path: pane.currentURL.path, viewMode: pane.viewMode.rawValue, showHidden: pane.showHidden)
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
                return pane
            }
        }
        left.replaceTabs(panes(workspace.left), selectedIndex: workspace.left.selected)
        right.replaceTabs(panes(workspace.right), selectedIndex: workspace.right.selected)
        activeSide = workspace.activeIsLeft ? .left : .right
        showInspector = workspace.showInspector
        showPanePreview = workspace.showPanePreview
    }

    /// Nächster vorhandener Ordner auf dem Pfad, sonst der Benutzerordner.
    /// Liegt der Ordner auf einem nicht eingebundenen Volume (z. B. Netzlaufwerk FRITZ.NAS) oder in einem
    /// inzwischen gelöschten, entpackten Archiv, geht es direkt zum Benutzerordner (nicht nach /Volumes bzw. in /tmp).
    private static func existingFolder(_ path: String) -> URL {
        let home = UserHome.url.normalizedFileURL
        var url = URL(filePath: path).normalizedFileURL
        let fm = FileManager.default
        if ArchiveService.isInsideBrowsedArchive(url) { return home }
        let parts = url.pathComponents   // ["/", "Volumes", "FRITZ.NAS", …]
        if parts.count >= 3, parts[1] == "Volumes" {
            let volume = URL(filePath: "/Volumes").appending(path: parts[2]).normalizedFileURL
            let mounted = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: nil, options: [])?
                .contains { $0.normalizedFileURL == volume } ?? false
            if !mounted { return home }
        }
        while url.path != "/" {
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue { return url }
            url = url.deletingLastPathComponent().normalizedFileURL
        }
        return home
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

    /// Beim Beenden aufgerufen – und laufend (siehe `scheduleSessionSave`), weil `pkill` (build-app.sh,
    /// Neustart-Kurzbefehl) oder ein Absturz `applicationWillTerminate` überspringen.
    func saveLastSession() {
        WorkspaceStore.saveLastSession(captureWorkspace(name: "lastSession"))
    }

    /// Sichert den Stand eine Sekunde nach der letzten Änderung (Ordnerwechsel, Tabs). Nur das echte Fenster-
    /// BrowserState (`BrowserState.current`) sichert – SwiftUI erzeugt beim Start zusätzliche Instanzen.
    func scheduleSessionSave() {
        guard self === BrowserState.current else { return }
        WorkspaceStore.pendingSessionSave?.cancel()
        WorkspaceStore.pendingSessionSave = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, let self else { return }
            self.saveLastSession()
        }
    }

    /// Beim Start (wenn eingeschaltet) den Stand vom letzten Beenden herstellen
    func restoreLastSessionIfWanted() {
        guard settings.restoreLastSession, let last = WorkspaceStore.lastSession() else { return }
        apply(last)
    }
}
