import AppKit

// Dock-Integration: Rechtsklick-Menü auf dem TwinFolders-Symbol (Downloads, Favoriten, zuletzt besucht)
// und Ordner/Dateien, die aufs Dock-Symbol gezogen werden.
// Das Kontextmenü eines Ordners *im* Dock (z. B. Downloads-Stapel) gehört dem Dock – dort kann keine App etwas eintragen.

extension AppDelegate {

    // MARK: Ziehen aufs Dock-Symbol / „Öffnen mit TwinFolders“

    /// Info.plist meldet Ordner und Dateien mit `LSHandlerRank None` an: TwinFolders nimmt sie an,
    /// wird aber nicht zum Standardprogramm dafür.
    func application(_ application: NSApplication, open urls: [URL]) {
        pendingOpenURLs.append(contentsOf: urls.filter(\.isFileURL))
        openPendingURLs()
    }

    /// Ordner → im aktiven Fenster öffnen (weitere in neuen Tabs), Datei → Ordner öffnen und Datei auswählen.
    func openPendingURLs() {
        guard let browser, !pendingOpenURLs.isEmpty else { return }
        let urls = pendingOpenURLs
        pendingOpenURLs.removeAll()
        DropShelfController.openMainWindow()
        for (index, url) in urls.enumerated() {
            let target = url.normalizedFileURL
            let isFolder = (try? target.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            let isPackage = (try? target.resourceValues(forKeys: [.isPackageKey]).isPackage) ?? false
            let folder = isFolder && !isPackage ? target : target.deletingLastPathComponent()
            if index == 0 {
                browser.activePane.navigate(to: folder)
            } else {
                browser.openInNewTab(folder)
            }
            if folder != target { browser.activePane.selection = [target] }
        }
    }

    // MARK: Dock-Menü

    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        guard browser != nil else { return nil }
        let menu = NSMenu()
        for item in placesMenuItems() { menu.addItem(item) }
        return menu
    }

    /// Downloads/Schreibtisch/Dokumente, Favoriten der Seitenleiste und „Zuletzt besucht“ als Menüeinträge.
    /// Gemeinsam für das Dock-Menü und das Menüleisten-Symbol (`MenuBarController`); Klick öffnet im aktiven Fenster.
    func placesMenuItems() -> [NSMenuItem] {
        guard let browser else { return [] }
        var items: [NSMenuItem] = []
        let fileManager = FileManager.default

        func entry(_ title: String, _ url: URL) -> NSMenuItem {
            let image = IconCache.icon(for: url).copy() as? NSImage
            image?.size = NSSize(width: 16, height: 16)
            return ClosureMenuItem(title: title, image: image) { [weak self] in
                self?.pendingOpenURLs.append(url)
                self?.openPendingURLs()
            }
        }

        // Feste Orte zuerst (Downloads ist der Grund für dieses Menü)
        var shown = Set<URL>()
        let fixed: [(String, FileManager.SearchPathDirectory)] = [
            (String(localized: "Downloads"), .downloadsDirectory),
            (String(localized: "Schreibtisch"), .desktopDirectory),
            (String(localized: "Dokumente"), .documentDirectory),
        ]
        for (title, directory) in fixed {
            guard let url = fileManager.urls(for: directory, in: .userDomainMask).first?.normalizedFileURL else { continue }
            items.append(entry(title, url))
            shown.insert(url)
        }

        // Favoriten der Seitenleiste
        let favorites = browser.favorites.items.filter { !shown.contains($0.url.normalizedFileURL) }
        if !favorites.isEmpty {
            items.append(.separator())
            for favorite in favorites {
                items.append(entry(favorite.name, favorite.url))
                shown.insert(favorite.url.normalizedFileURL)
            }
        }

        // Zuletzt besucht
        let recents = RecentFolders.shared.urls.filter { !shown.contains($0) }.prefix(12)
        if !recents.isEmpty {
            items.append(.separator())
            let recentItem = NSMenuItem(title: String(localized: "Zuletzt besucht"), action: nil, keyEquivalent: "")
            let submenu = NSMenu()
            for url in recents { submenu.addItem(entry(RecentFolders.displayPath(url), url)) }
            recentItem.submenu = submenu
            items.append(recentItem)
        }
        return items
    }
}
