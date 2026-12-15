import SwiftUI
import AppKit

/// „Größen-Browser“: Start-Ordner für die Größenanalyse
struct SizeBrowserRequest: Identifiable {
    let id = UUID()
    let root: URL
}

/// Größen-Browser (Path Finder P2): zeigt, welche Ordner und Dateien wie viel Platz belegen.
/// Größte zuerst, mit Balken; Doppelklick geht in einen Ordner, die Pfadleiste wieder hinauf.
struct SizeBrowserSheet: View {
    @Environment(BrowserState.self) private var browser
    @Environment(\.dismiss) private var dismiss
    let request: SizeBrowserRequest

    @State private var root: SizeNode?
    @State private var current: SizeNode?
    @State private var selection = Set<SizeNode.ID>()
    /// Hochzählen nach Änderungen am Baum (SizeNode ist nicht beobachtbar)
    @State private var revision = 0
    @State private var scanToken = UUID()
    @State private var scanTask: Task<SizeNode?, Never>?
    @State private var isScanning = false
    @State private var wasCancelled = false
    @State private var snapshot = Snapshot()
    @State private var unreadable = 0
    @State private var confirmTrash = false

    private struct Snapshot {
        var files = 0
        var bytes: Int64 = 0
        var folder = ""
    }

    /// Farben für die Verteilung oben
    private static let palette: [Color] = [.blue, .orange, .green, .purple, .pink, .teal, .yellow, .indigo, .mint, .brown]

    private var trashQuestion: String {
        let nodes = selectedNodes
        return nodes.count == 1 ? String(localized: "„\(nodes[0].name)“ in den Papierkorb legen?")
                                : String(localized: "\(nodes.count) Objekte in den Papierkorb legen?")
    }

    private var selectedNodes: [SizeNode] {
        (current?.children ?? []).filter { selection.contains($0.id) }
    }

    var body: some View {
        let _ = revision
        VStack(alignment: .leading, spacing: 10) {
            header
            Divider()
            if isScanning {
                scanningView
            } else if let current {
                breadcrumbs(current)
                distribution(current)
                list(current)
            } else {
                ContentUnavailableView(wasCancelled ? String(localized: "Abgebrochen") : String(localized: "Keine Daten"),
                                       systemImage: "chart.bar.xaxis",
                                       description: Text("„Neu berechnen“ startet die Analyse erneut."))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Divider()
            actions
        }
        .padding(16)
        .frame(minWidth: 760, idealWidth: 880, minHeight: 520, idealHeight: 660)
        .task(id: scanToken) { await scan() }
        .onDisappear { scanTask?.cancel() }
        .confirmationDialog(trashQuestion, isPresented: $confirmTrash) {
            Button("In den Papierkorb", role: .destructive) { trashSelected() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Gibt \(selectedNodes.reduce(Int64(0)) { $0 + $1.size }.formatted(.byteCount(style: .file))) frei. Lässt sich mit ⌘Z widerrufen.")
        }
    }

    // MARK: Kopf

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Größen-Browser").font(.title2.bold())
                Text(RecentFolders.displayPath(request.root))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
            if let root {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(root.size.formatted(.byteCount(style: .file))).font(.title3.monospacedDigit())
                    Text("\(root.fileCount) Dateien").font(.caption).foregroundStyle(.secondary)
                }
            }
            if let free = freeSpaceText {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(free).font(.title3.monospacedDigit())
                    Text("frei auf dem Volume").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var freeSpaceText: String? {
        let values = try? request.root.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        guard let free = values?.volumeAvailableCapacityForImportantUsage else { return nil }
        return free.formatted(.byteCount(style: .file))
    }

    private var scanningView: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Berechne … \(snapshot.files) Dateien, \(snapshot.bytes.formatted(.byteCount(style: .file)))")
                .monospacedDigit()
            Text(RecentFolders.displayPath(URL(filePath: snapshot.folder)))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: 600)
            Button("Abbrechen") { scanTask?.cancel() }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Pfad, Verteilung, Liste

    private func breadcrumbs(_ node: SizeNode) -> some View {
        HStack(spacing: 4) {
            Button("Nach oben", systemImage: "chevron.up") { goUp() }
                .labelStyle(.iconOnly)
                .disabled(node.parent == nil)
                .keyboardShortcut(.upArrow, modifiers: .command)
                .help("Übergeordneter Ordner (⌘↑)")
            ForEach(Array(node.ancestry.enumerated()), id: \.element.id) { index, step in
                if index > 0 { Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary) }
                Button {
                    open(step)
                } label: {
                    Text(verbatim: step.name).lineLimit(1)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(step === node ? .primary : .secondary)
            }
            Spacer(minLength: 0)
            Text("\(node.size.formatted(.byteCount(style: .file))) · \(node.fileCount) Dateien")
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.borderless)
    }

    /// Farbiger Balken: Anteile der größten Objekte im aktuellen Ordner (Klick öffnet Ordner)
    private func distribution(_ node: SizeNode) -> some View {
        let total = max(node.size, 1)
        let top = Array(node.children.prefix(Self.palette.count)).filter { $0.size > 0 }
        let rest = node.size - top.reduce(0) { $0 + $1.size }
        return GeometryReader { geometry in
            HStack(spacing: 1) {
                ForEach(Array(top.enumerated()), id: \.element.id) { index, child in
                    Rectangle()
                        .fill(Self.palette[index])
                        .frame(width: max(1, geometry.size.width * CGFloat(Double(child.size) / Double(total)) - 1))
                        .help("\(child.name): \(child.size.formatted(.byteCount(style: .file)))")
                        .onTapGesture {
                            if child.canOpen { open(child) } else { selection = [child.id] }
                        }
                }
                if rest > 0 {
                    Rectangle().fill(.quaternary)
                        .help(String(localized: "Übrige: \(rest.formatted(.byteCount(style: .file)))"))
                }
            }
        }
        .frame(height: 18)
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    private func list(_ node: SizeNode) -> some View {
        let total = max(node.size, 1)
        let colorIndex = Dictionary(uniqueKeysWithValues: node.children.prefix(Self.palette.count).enumerated().map { ($0.element.id, $0.offset) })
        return List(node.children, selection: $selection) { child in
            SizeRow(node: child, fraction: Double(child.size) / Double(total),
                    color: colorIndex[child.id].map { Self.palette[$0] } ?? .gray)
                .tag(child.id)
        }
        .contextMenu(forSelectionType: SizeNode.ID.self) { ids in
            let nodes = node.children.filter { ids.contains($0.id) }
            if nodes.count == 1, nodes[0].canOpen {
                Button("Öffnen") { open(nodes[0]) }
            }
            Button("Im aktiven Fenster zeigen") { reveal(nodes) }
            Button("Im Finder zeigen") { revealInFinder(nodes) }
            if !nodes.contains(where: \.isAggregate) {
                Divider()
                Button("In den Papierkorb …") {
                    selection = Set(ids)
                    confirmTrash = true
                }
            }
        } primaryAction: { ids in
            let nodes = node.children.filter { ids.contains($0.id) }
            if nodes.count == 1, nodes[0].canOpen { open(nodes[0]) } else { reveal(nodes) }
        }
        .listStyle(.inset(alternatesRowBackgrounds: true))
    }

    // MARK: Aktionen

    private var actions: some View {
        HStack {
            Button("Neu berechnen", systemImage: "arrow.clockwise") { scanToken = UUID() }
                .disabled(isScanning)
            if unreadable > 0 {
                Label("\(unreadable) Ordner nicht lesbar", systemImage: "lock")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .help("Ohne Berechtigung (z. B. Festplattenvollzugriff) fehlen diese Ordner in der Summe.")
            }
            Spacer()
            Button("Im aktiven Fenster zeigen") { reveal(selectedNodes) }
                .disabled(selectedNodes.isEmpty)
            Button("In den Papierkorb …") { confirmTrash = true }
                .disabled(selectedNodes.isEmpty || selectedNodes.contains(where: \.isAggregate))
            Button("Fertig") { dismiss() }
                .keyboardShortcut(.cancelAction)
        }
    }

    private func open(_ node: SizeNode) {
        guard node.isDirectory, !node.isAggregate else { return }
        current = node
        selection = []
    }

    private func goUp() {
        guard let parent = current?.parent else { return }
        let child = current
        current = parent
        selection = child.map { [$0.id] } ?? []
    }

    /// Im aktiven Dateifenster den Ordner öffnen und das Objekt markieren
    private func reveal(_ nodes: [SizeNode]) {
        guard let first = nodes.first else { return }
        let pane = browser.activePane
        if first.isAggregate {
            pane.navigate(to: first.url)
        } else {
            let folder = first.url.deletingLastPathComponent()
            pane.navigate(to: folder)
            pane.selection = Set(nodes.filter { !$0.isAggregate && $0.url.deletingLastPathComponent() == folder }.map(\.url))
        }
        dismiss()
    }

    private func revealInFinder(_ nodes: [SizeNode]) {
        NSWorkspace.shared.activateFileViewerSelecting(nodes.map(\.url))
    }

    private func trashSelected() {
        let nodes = selectedNodes.filter { !$0.isAggregate }
        browser.trash(nodes.map(\.url))
        for node in nodes where !FileManager.default.fileExists(atPath: node.url.path) {
            node.removeFromParent()
        }
        selection = []
        revision += 1
    }

    private func scan() async {
        root = nil
        current = nil
        selection = []
        wasCancelled = false
        unreadable = 0
        snapshot = Snapshot()
        isScanning = true
        let progress = SizeScanner.Progress()
        let url = request.root
        let task = Task.detached(priority: .userInitiated) { SizeScanner.scan(url, progress: progress) }
        scanTask = task
        let poll = Task { @MainActor in
            while !Task.isCancelled {
                let value = progress.snapshot
                snapshot = Snapshot(files: value.files, bytes: value.bytes, folder: value.folder)
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
        let result = await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
        poll.cancel()
        unreadable = progress.snapshot.unreadable
        isScanning = false
        scanTask = nil
        guard let result else {
            wasCancelled = true
            return
        }
        root = result
        current = result
    }
}

/// Eine Zeile: Symbol, Name, Anteilsbalken, Größe, Prozent, Anzahl Dateien
private struct SizeRow: View {
    let node: SizeNode
    let fraction: Double
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Group {
                if node.isAggregate {
                    Image(systemName: "doc.on.doc").foregroundStyle(.secondary)
                } else {
                    Image(nsImage: IconCache.icon(for: node.url)).resizable()
                }
            }
            .frame(width: 18, height: 18)
            Text(verbatim: node.name)
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(node.isAggregate ? .secondary : .primary)
            Spacer(minLength: 8)
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule().fill(color.gradient)
                    .frame(width: max(2, 160 * min(1, max(0, fraction))))
            }
            .frame(width: 160, height: 8)
            Text(node.size.formatted(.byteCount(style: .file)))
                .monospacedDigit()
                .frame(width: 84, alignment: .trailing)
            Text(fraction.formatted(.percent.precision(.fractionLength(1))))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 54, alignment: .trailing)
            Text(node.isDirectory ? "\(node.fileCount)" : "")
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 64, alignment: .trailing)
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .opacity(node.canOpen ? 1 : 0)
        }
        .help(node.url.path)
    }
}
