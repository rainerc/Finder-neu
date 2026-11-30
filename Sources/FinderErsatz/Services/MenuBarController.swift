import AppKit

/// TwinFolders-Symbol in der Menüleiste: TwinFolders ist immer mit einem Klick erreichbar, auch wenn kein Fenster offen ist
/// (das Dock-Symbol lässt sich nicht neben den Papierkorb legen – diese Seite reserviert macOS).
/// Menü: TwinFolders zeigen, Neuer Tab, Orte/Favoriten/Zuletzt besucht (wie das Dock-Menü), Sammelablage, Beenden.
/// Ist das Symbol an, übernimmt es auch die Einträge der schwebenden Ablage – dann gibt es nur ein Symbol.
@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    static let shared = MenuBarController()

    static let enabledKey = "menuBar.enabled"
    /// Standard an (Rainers Wunsch: TwinFolders immer schnell erreichbar)
    static var isEnabled: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }

    /// Wird im `applicationDidFinishLaunching` gesetzt (`NSApp.delegate` ist bei SwiftUI nicht der eigene AppDelegate)
    weak var appDelegate: AppDelegate?

    private var statusItem: NSStatusItem?

    /// Beim Start und nach Änderung der Einstellung aufrufen
    func apply() {
        if Self.isEnabled { install() } else { uninstall() }
        // Die schwebende Ablage zeigt ihr eigenes Symbol nur, wenn dieses hier aus ist
        DropShelfController.shared.apply()
    }

    private func install() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let image = NSImage(systemSymbolName: "rectangle.split.2x1", accessibilityDescription: "TwinFolders")
        image?.isTemplate = true
        item.button?.image = image
        item.button?.toolTip = "TwinFolders"
        let menu = NSMenu()
        menu.delegate = self   // Inhalt wird bei jedem Öffnen neu gebaut (Favoriten, Zuletzt besucht)
        item.menu = menu
        statusItem = item
    }

    private func uninstall() {
        if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
        statusItem = nil
    }

    // MARK: Menü

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        menu.addItem(ClosureMenuItem(title: String(localized: "TwinFolders zeigen"), image: MenuEntry.symbol("macwindow")) {
            DropShelfController.openMainWindow()
        })
        menu.addItem(ClosureMenuItem(title: String(localized: "Neuer Tab"), image: MenuEntry.symbol("plus.square.on.square")) { [weak self] in
            DropShelfController.openMainWindow()
            self?.appDelegate?.browser?.newTab()
        })

        let places = appDelegate?.placesMenuItems() ?? []
        if !places.isEmpty {
            menu.addItem(.separator())
            for item in places { menu.addItem(item) }
        }

        if DropShelfController.isEnabled {
            menu.addItem(.separator())
            for item in DropShelfController.shared.menuItems() { menu.addItem(item) }
        }

        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: String(localized: "TwinFolders beenden"), image: nil) {
            NSApp.terminate(nil)
        })
    }
}
