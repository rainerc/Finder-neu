import SwiftUI

/// Arbeitsbereiche verwalten (Path Finder P3): laden, mit aktuellem Stand ersetzen, umbenennen, sortieren, löschen.
struct WorkspacesSheet: View {
    @Environment(BrowserState.self) private var browser
    @Environment(\.dismiss) private var dismiss
    @State private var selection: Workspace.ID?
    @State private var renameText = ""
    @State private var newName = ""

    private var store: WorkspaceStore { WorkspaceStore.shared }
    private var selected: Workspace? { store.items.first { $0.id == selection } }

    var body: some View {
        @Bindable var settings = browser.settings
        VStack(alignment: .leading, spacing: 10) {
            Text("Arbeitsbereiche").font(.title2.bold())
            Text("Ein Arbeitsbereich merkt sich beide Fenster mit allen Tabs, Ordnern und Ansichten. Laden per Doppelklick, im Menü Fenster → Arbeitsbereiche (⌃⌘1 bis ⌃⌘9) oder in der Seitenleiste.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            List(selection: $selection) {
                ForEach(Array(store.items.enumerated()), id: \.element.id) { index, workspace in
                    WorkspaceRow(workspace: workspace, index: index)
                        .tag(workspace.id)
                }
                .onMove { store.move(fromOffsets: $0, toOffset: $1) }
            }
            .contextMenu(forSelectionType: Workspace.ID.self) { ids in
                if let id = ids.first, let workspace = store.items.first(where: { $0.id == id }) {
                    Button("Laden") { load(workspace) }
                    Button("Mit aktuellem Stand ersetzen") { replace(workspace) }
                    Divider()
                    Button("Löschen") { store.remove(ids) }
                }
            } primaryAction: { ids in
                if let id = ids.first, let workspace = store.items.first(where: { $0.id == id }) { load(workspace) }
            }
            .overlay {
                if store.items.isEmpty {
                    ContentUnavailableView("Noch keine Arbeitsbereiche", systemImage: "rectangle.split.2x1",
                                           description: Text("Unten einen Namen eingeben und den aktuellen Stand sichern."))
                }
            }

            if let selected {
                HStack {
                    TextField("Name", text: $renameText)
                        .onSubmit { store.rename(selected.id, to: renameText) }
                    Button("Umbenennen") { store.rename(selected.id, to: renameText) }
                        .disabled(renameText.trimmingCharacters(in: .whitespaces).isEmpty || renameText == selected.name)
                    Button("Mit aktuellem Stand ersetzen") { replace(selected) }
                        .help("Beide Fenster, wie sie jetzt sind, unter diesem Namen sichern")
                    Button("Löschen", role: .destructive) {
                        store.remove([selected.id])
                        selection = nil
                    }
                }
            }

            HStack {
                TextField("Name für den aktuellen Stand", text: $newName)
                    .onSubmit(saveNew)
                Button("Aktuellen Stand sichern", action: saveNew)
                    .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            Divider()
            HStack {
                Toggle("Beim Start Fenster und Tabs wie beim Beenden wiederherstellen", isOn: $settings.restoreLastSession)
                Spacer()
                Button("Laden") { if let selected { load(selected) } }
                    .disabled(selected == nil)
                    .keyboardShortcut(.defaultAction)
                Button("Fertig") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(16)
        .frame(minWidth: 640, idealWidth: 720, minHeight: 440, idealHeight: 520)
        .onChange(of: selection) { renameText = selected?.name ?? "" }
        .onAppear {
            let titles = [browser.left.current.title, browser.right.current.title]
            newName = titles[0] == titles[1] ? titles[0] : "\(titles[0]) + \(titles[1])"
        }
    }

    private func load(_ workspace: Workspace) {
        browser.loadWorkspace(workspace)
        dismiss()
    }

    private func replace(_ workspace: Workspace) {
        store.update(workspace.id, with: browser.captureWorkspace(name: workspace.name))
        browser.flash(String(localized: "Arbeitsbereich „\(workspace.name)“ aktualisiert"))
    }

    private func saveNew() {
        let name = newName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        browser.saveWorkspaceName = name
        browser.commitSaveWorkspace()
        selection = store.workspace(named: name)?.id
        newName = ""
    }
}

private struct WorkspaceRow: View {
    let workspace: Workspace
    let index: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(verbatim: workspace.name).font(.headline)
                if index < 9 {
                    Text(verbatim: "⌃⌘\(index + 1)")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(workspace.tabCount) Tabs")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(verbatim: workspace.summary)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
            Text("Gesichert \(workspace.saved.formatted(date: .abbreviated, time: .shortened))")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
        .help(workspace.left.tabs.map(\.path).joined(separator: "\n") + "\n—\n" + workspace.right.tabs.map(\.path).joined(separator: "\n"))
    }
}
