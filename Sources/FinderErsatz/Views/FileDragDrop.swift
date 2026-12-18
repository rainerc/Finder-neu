import SwiftUI
import AppKit

/// Ziehen und Ablegen von Dateien über AppKit, für die Ansichten außerhalb der nativen Liste.
/// SwiftUIs `.draggable` zieht nur ein Objekt, und `.dropDestination` zeigt immer das Plus-Symbol,
/// auch wenn verschoben wird.
@MainActor
enum FileDrag {
    static func urls(_ info: NSDraggingInfo) -> [URL] {
        info.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
    }

    /// Die Quelle erlaubt nur Kopieren.
    static func copyOnly(_ info: NSDraggingInfo) -> Bool {
        info.draggingSourceOperationMask.isDisjoint(with: [.move, .generic])
    }

    /// Was das Ablegen in `folder` bewirkt; danach richtet sich das Symbol am Mauszeiger (Plus nur beim Kopieren).
    static func operation(_ info: NSDraggingInfo, into folder: URL) -> NSDragOperation {
        let sources = BrowserState.droppableSources(urls(info), into: folder)
        guard !sources.isEmpty else { return [] }
        if copyOnly(info) { return .copy }
        guard sources.allSatisfy({ BrowserState.dropMoves($0, to: folder) }) else { return .copy }
        // Mit gedrückter ⌘-Taste lässt macOS nur noch `.generic` übrig; `.move` würde dann abgelehnt.
        return info.draggingSourceOperationMask.contains(.move) ? .move : .generic
    }
}

typealias FileDropAction = (_ urls: [URL], _ folder: URL, _ copyOnly: Bool) -> Bool

/// Unsichtbare Fläche hinter dem Inhalt: Ablageziel für einen Ordner und Ausgangspunkt für das Ziehen.
/// Klicks gehen an SwiftUI weiter.
struct FileDragDropArea: NSViewRepresentable {
    /// Zielordner; nil = kein Ablageziel, das Ablegen gilt dann der Fläche dahinter.
    let folder: URL?
    var handle: FileDragHandle?
    var isTargeted: Binding<Bool>?
    let onDrop: FileDropAction

    func makeNSView(context: Context) -> AreaView {
        let view = AreaView()
        update(view)
        return view
    }

    func updateNSView(_ view: AreaView, context: Context) { update(view) }

    private func update(_ view: AreaView) {
        view.isTargeted = isTargeted
        view.onDrop = onDrop
        handle?.view = view
        guard view.folder != folder else { return }
        view.folder = folder
        if folder == nil { view.unregisterDraggedTypes() } else { view.registerForDraggedTypes([.fileURL]) }
    }

    final class AreaView: NSView, NSDraggingSource {
        var folder: URL?
        var isTargeted: Binding<Bool>?
        var onDrop: FileDropAction?
        private(set) var isDragging = false

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        // MARK: Ablegen

        override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation { draggingUpdated(sender) }

        override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
            let operation = folder.map { FileDrag.operation(sender, into: $0) } ?? []
            setTargeted(!operation.isEmpty)
            return operation
        }

        override func draggingExited(_ sender: (any NSDraggingInfo)?) { setTargeted(false) }
        override func draggingEnded(_ sender: any NSDraggingInfo) { setTargeted(false) }

        override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
            setTargeted(false)
            guard let folder, let onDrop else { return false }
            return onDrop(FileDrag.urls(sender), folder, FileDrag.copyOnly(sender))
        }

        private func setTargeted(_ value: Bool) {
            if let isTargeted, isTargeted.wrappedValue != value { isTargeted.wrappedValue = value }
        }

        // MARK: Ziehen

        func beginDrag(_ urls: [URL]) {
            guard !isDragging, !urls.isEmpty, let event = NSApp.currentEvent, event.type == .leftMouseDragged else { return }
            let location = convert(event.locationInWindow, from: nil)
            let items: [NSDraggingItem] = urls.enumerated().map { index, url in
                let item = NSDraggingItem(pasteboardWriter: url as NSURL)
                let offset = CGFloat(min(index, 5)) * 4
                item.setDraggingFrame(NSRect(x: location.x - 16 + offset, y: location.y - 16 - offset, width: 32, height: 32),
                                      contents: index < 10 ? IconCache.icon(for: url) : nil)
                return item
            }
            isDragging = true
            beginDraggingSession(with: items, event: event, source: self)
        }

        func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
            [.copy, .move, .link, .generic]
        }

        func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
            isDragging = false
        }
    }
}

/// Verbindet die SwiftUI-Ziehgeste mit der AppKit-Fläche.
@MainActor
final class FileDragHandle {
    weak var view: FileDragDropArea.AreaView?
}

/// Ein Objekt in Symbol-, Miniatur-, Galerie- oder Spaltenansicht: lässt sich ziehen; Ordner nehmen Dateien an.
struct FileDragDrop: ViewModifier {
    let folder: URL?
    let dragged: () -> [URL]
    let onDrop: FileDropAction

    @State private var isTargeted = false
    @State private var handle = FileDragHandle()

    func body(content: Content) -> some View {
        content
            .background(FileDragDropArea(folder: folder, handle: handle, isTargeted: $isTargeted, onDrop: onDrop))
            .overlay {
                if isTargeted {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(Color.accentColor.opacity(0.2))
                        .strokeBorder(Color.accentColor, lineWidth: 2)
                        .allowsHitTesting(false)
                }
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 4).onChanged { _ in handle.view?.beginDrag(dragged()) }
            )
    }
}
