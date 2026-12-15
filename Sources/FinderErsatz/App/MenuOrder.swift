import AppKit

/// Rückt „Werkzeuge“ direkt hinter „Bearbeiten“ (Rainers Wunsch): Ablage, Bearbeiten, Werkzeuge,
/// Darstellung, Gehe zu, Fenster, Hilfe. SwiftUI hängt `CommandMenu`s immer hinter „Darstellung“ an
/// und baut die Menüleiste gelegentlich neu – deshalb nach jeder Änderung der Menüleiste erneut prüfen.
@MainActor
enum MenuOrder {
    private static var observer: NSObjectProtocol?
    private static var arranging = false

    static func install() {
        arrange()
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(forName: NSMenu.didAddItemNotification, object: nil, queue: .main) { note in
            let id = (note.object as AnyObject?).map(ObjectIdentifier.init)
            // Erst nach dem Neuaufbau ordnen, nicht mittendrin
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let main = NSApp.mainMenu, id == ObjectIdentifier(main) else { return }
                    arrange()
                }
            }
        }
    }

    static func arrange() {
        guard !arranging, let main = NSApp.mainMenu else { return }
        let toolsTitle = String(localized: "Werkzeuge")
        guard let tools = main.items.first(where: { $0.title == toolsTitle || $0.submenu?.title == toolsTitle }),
              let edit = main.items.first(where: { $0.submenu?.items.contains { $0.action == #selector(NSText.cut(_:)) || $0.title == String(localized: "Ausschneiden") } ?? false })
        else { return }
        guard main.index(of: tools) != main.index(of: edit) + 1 else { return }
        arranging = true
        defer { arranging = false }
        main.removeItem(tools)
        main.insertItem(tools, at: min(main.index(of: edit) + 1, main.numberOfItems))
    }
}
