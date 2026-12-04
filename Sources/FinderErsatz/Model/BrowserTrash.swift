import AppKit

/// Papierkorb in der App (Path Finder P4): anzeigen, zurücklegen, endgültig löschen, entleeren.
extension BrowserState {
    /// Zeigt das aktive Fenster gerade einen Papierkorb?
    var activePaneIsTrash: Bool { activePane.remote == nil && TrashService.isTrash(activePane.currentURL) }

    func showTrash(side: PaneSide? = nil) {
        if let side { activeSide = side }
        activePane.navigate(to: TrashService.userTrash)
    }

    /// Ausgewählte Objekte an ihren ursprünglichen Ort zurücklegen (wie im Finder, widerrufbar).
    func putBackSelection() {
        let pane = activePane
        let items = pane.selectedItems
        guard !items.isEmpty else { NSSound.beep(); return }
        let fm = FileManager.default
        var moved: [(from: URL, to: URL)] = []
        var unknown: [String] = []
        var errors: [String] = []
        for item in items {
            guard let origin = TrashService.originalLocation(of: item.url) else {
                unknown.append(item.name)
                continue
            }
            do {
                let folder = origin.deletingLastPathComponent()
                // Wie der Finder: fehlenden Ordner wieder anlegen
                try fm.createDirectory(at: folder, withIntermediateDirectories: true)
                let target = fm.fileExists(atPath: origin.path)
                    ? FileService.uniqueURL(for: origin.lastPathComponent, in: folder) : origin
                try fm.moveItem(at: item.url, to: target)
                TrashService.forgetOrigin(of: item.url)
                moved.append((from: item.url, to: target))
            } catch {
                errors.append("\(item.name): \(error.localizedDescription)")
            }
        }
        if !moved.isEmpty {
            recordUndo(.moved(moved), logTitle: String(localized: "Zurückgelegt (\(moved.count))"))
        }
        reloadAll()
        TrashMonitor.shared.refresh()
        if moved.count == 1 {
            let target = moved[0].to
            flash(String(localized: "„\(target.lastPathComponent)“ zurückgelegt nach \(UserHome.abbreviate(target.deletingLastPathComponent().path))"))
        } else if moved.count > 1 {
            flash(String(localized: "\(moved.count) Objekte zurückgelegt"))
        }
        var problems: [String] = []
        if !unknown.isEmpty {
            problems.append(String(localized: "Für „\(unknown.joined(separator: "“, „"))“ ist nicht bekannt, woher es kam. Bitte per F6 oder Ziehen an den gewünschten Ort bewegen."))
        }
        problems += errors
        if !problems.isEmpty { alertMessage = problems.joined(separator: "\n") }
    }

    /// ⌘⌫ im Papierkorb legt zurück (wie im Finder), sonst in den Papierkorb.
    func trashOrPutBack() {
        if activePaneIsTrash { putBackSelection() } else { trashSelection() }
    }

    /// Auswahl sofort endgültig löschen (⌥⌘⌫), nach Rückfrage. Nicht widerrufbar.
    func deleteSelectionImmediately() {
        if let remote = activePane.remote { remoteDelete(remote); return }
        let urls = activePane.selectedItems.map(\.url)
        guard !urls.isEmpty else { NSSound.beep(); return }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = urls.count == 1
            ? String(localized: "„\(urls[0].lastPathComponent)“ endgültig löschen?")
            : String(localized: "\(urls.count) Objekte endgültig löschen?")
        alert.informativeText = String(localized: "Die Objekte werden sofort gelöscht, ohne Papierkorb. Das lässt sich nicht widerrufen.")
        alert.addButton(withTitle: String(localized: "Löschen"))
        alert.addButton(withTitle: String(localized: "Abbrechen"))
        alert.buttons.first?.hasDestructiveAction = true
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        activePane.rememberSelection()
        removePermanently(urls, title: String(localized: "Endgültig löschen (\(urls.count))"))
    }

    /// Objekte auf einem Volume ohne Papierkorb: wie der Finder fragen, ob sofort gelöscht werden soll.
    func offerImmediateDelete(_ urls: [URL]) {
        let volume = (try? urls[0].resourceValues(forKeys: [.volumeLocalizedNameKey]).volumeLocalizedName)
            ?? urls[0].pathComponents.dropFirst(2).first ?? ""
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = urls.count == 1
            ? String(localized: "„\(urls[0].lastPathComponent)“ sofort löschen?")
            : String(localized: "\(urls.count) Objekte sofort löschen?")
        alert.informativeText = String(localized: "Auf dem Volume „\(volume)“ gibt es keinen Papierkorb. Die Objekte werden sofort gelöscht. Das lässt sich nicht widerrufen.")
        alert.addButton(withTitle: String(localized: "Löschen"))
        alert.addButton(withTitle: String(localized: "Abbrechen"))
        alert.buttons.first?.hasDestructiveAction = true
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        removePermanently(urls, title: String(localized: "Endgültig löschen (\(urls.count))"))
    }

    /// Alle Papierkörbe (Benutzer + Volumes) nach Rückfrage entleeren.
    func emptyTrash() {
        let items = TrashService.allItems()
        guard !items.isEmpty else {
            flash(String(localized: "Der Papierkorb ist leer"))
            return
        }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = String(localized: "Papierkorb entleeren?")
        alert.informativeText = String(localized: "\(items.count) Objekte werden endgültig gelöscht. Das lässt sich nicht widerrufen.")
        alert.addButton(withTitle: String(localized: "Entleeren"))
        alert.addButton(withTitle: String(localized: "Abbrechen"))
        alert.buttons.first?.hasDestructiveAction = true
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        removePermanently(items, title: String(localized: "Papierkorb entleeren"), forgetOrigins: true)
    }

    /// Löscht im Hintergrund (Auftrag mit Fortschritt), Fehler werden gesammelt und am Ende gemeldet.
    private func removePermanently(_ urls: [URL], title: String, forgetOrigins: Bool = false) {
        ActionLog.shared.add(title, details: urls.map(\.path))
        operations.enqueue(title: title, onSuccess: { [weak self] in
            if forgetOrigins { TrashService.forgetAllOrigins() }
            TrashMonitor.shared.refresh()
            self?.flash(String(localized: "\(urls.count) Objekte gelöscht"))
        }) { progress in
            var failures: [String] = []
            for (index, url) in urls.enumerated() {
                try Task.checkCancellation()
                await progress(Int64(index), Int64(urls.count), url.lastPathComponent)
                do {
                    try TrashService.removePermanently(url)
                } catch {
                    failures.append("\(url.lastPathComponent): \(error.localizedDescription)")
                }
            }
            await progress(Int64(urls.count), Int64(urls.count), "")
            if !failures.isEmpty {
                throw NSError(domain: "TwinPanes", code: 1, userInfo: [NSLocalizedDescriptionKey:
                    String(localized: "Nicht gelöscht:") + "\n" + failures.prefix(20).joined(separator: "\n")])
            }
        }
    }
}

// MARK: Größen-Browser (Path Finder P2)

extension BrowserState {
    /// Ausgewählter Ordner – sonst der aktuelle Ordner des aktiven Fensters
    func showSizeBrowser(for url: URL? = nil) {
        guard activePane.remote == nil else {
            flash(String(localized: "Der Größen-Browser geht nur für Ordner auf dem Mac"))
            return
        }
        let selectedFolder = activePane.selectedItems.count == 1 && activePane.selectedItems[0].isDirectory
            ? activePane.selectedItems[0].url : nil
        sizeBrowserRequest = SizeBrowserRequest(root: url ?? selectedFolder ?? activePane.currentURL)
    }
}
