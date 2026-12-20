import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// FTP/SFTP-Verbindungen (⇧⌘K): gespeicherte Server links, rechts der entfernte Ordner.
/// Herunterladen geht ins aktive Fenster, Hochladen nimmt dessen Auswahl.
struct RemoteSheet: View {
    @Environment(BrowserState.self) private var browser
    @Environment(\.dismiss) private var dismiss

    @AppStorage("remoteConnections") private var storedData = Data()
    @State private var connections: [RemoteConnection] = []
    @State private var selectedID: RemoteConnection.ID?
    @State private var editing: RemoteConnection?
    @State private var editingPassword = ""

    // Verbunden
    @State private var connected: RemoteConnection?
    @State private var password: String?
    @State private var path = "/"
    @State private var entries: [RemoteEntry] = []
    @State private var selection = Set<RemoteEntry.ID>()
    @State private var isBusy = false
    @State private var status = ""
    @State private var errorText: String?
    @State private var askPassword = false
    @State private var passwordInput = ""
    @State private var newFolderName = ""
    @State private var askNewFolder = false

    var body: some View {
        VStack(spacing: 0) {
            HSplitView {
                // Beide Seiten auf volle Höhe: sonst schrumpfte die linke Spalte auf ihre Wunschhöhe und stand
                // je nach rechtem Inhalt mal mittig, mal unten (rainerc/twinpanes-issues#34)
                sidebar.frame(minWidth: 220, idealWidth: 240, maxWidth: 320, maxHeight: .infinity)
                detail.frame(minWidth: 520, maxWidth: .infinity, maxHeight: .infinity)
            }
            // „Schließen“ rechts unten über die ganze Breite, wie in macOS-Dialogen (stand versteckt unten links)
            Divider()
            HStack {
                Spacer()
                Button("Schließen") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .controlSize(.large)
            }
            .padding(10)
        }
        .frame(minWidth: 860, idealWidth: 980, minHeight: 520, idealHeight: 640)
        .onAppear(perform: load)
        .sheet(item: $editing) { connection in
            editor(connection)
        }
        .alert("Passwort für \(connected?.label ?? "")", isPresented: $askPassword) {
            SecureField("Passwort", text: $passwordInput)
            Button("Verbinden") {
                if let connection = connected {
                    if let failure = KeychainStore.setPassword(passwordInput, for: connection.keychainAccount) {
                        browser.flash(String(localized: "Passwort nicht im Schlüsselbund gesichert (\(failure)) – gilt bis zum Beenden"))
                    }
                    password = passwordInput
                    Task { await open(connection, at: nil) }
                }
            }
            Button("Abbrechen", role: .cancel) { connected = nil }
        } message: {
            Text("Wird im Schlüsselbund gesichert.")
        }
        .alert("Neuer Ordner", isPresented: $askNewFolder) {
            TextField("Name", text: $newFolderName)
            Button("Anlegen") { Task { await makeFolder() } }
            Button("Abbrechen", role: .cancel) {}
        }
    }

    // MARK: Seitenleiste

    private var sidebar: some View {
        VStack(spacing: 0) {
            List(selection: $selectedID) {
                Section("Server") {
                    ForEach(connections) { connection in
                        Label(connection.label, systemImage: connection.kind == .sftp ? "lock.shield" : "network")
                            .tag(connection.id)
                            .contextMenu {
                                Button("Im aktiven Fenster öffnen") {
                                    browser.openRemote(connection)
                                    dismiss()
                                }
                                Button("Bearbeiten …") { edit(connection) }
                                Button("Entfernen", role: .destructive) { remove(connection) }
                            }
                    }
                }
            }
            .onChange(of: selectedID) { _, id in
                if let connection = connections.first(where: { $0.id == id }) {
                    password = KeychainStore.password(for: connection.keychainAccount)
                    Task { await open(connection, at: nil) }
                }
            }
            Divider()
            HStack {
                Button("Neu", systemImage: "plus") {
                    edit(RemoteConnection(name: "", kind: .sftp, host: "", port: 22, user: NSUserName()))
                }
                Button("Aus FileZilla …", systemImage: "square.and.arrow.down") { importFileZilla() }
                    .help("Server aus dem FileZilla-Server-Manager übernehmen")
                Spacer()
            }
            .padding(8)
        }
    }

    // MARK: Inhalt

    @ViewBuilder
    private var detail: some View {
        if let connection = connected {
            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    Button("Nach oben", systemImage: "arrow.up") { Task { await go(to: RemoteFiles.parent(of: path)) } }
                        .disabled(path == "/" || isBusy)
                    Button("Im Dateifenster öffnen", systemImage: "rectangle.split.2x1") {
                        browser.openRemote(connection)
                        dismiss()
                    }
                    .help("Server im aktiven Dateifenster zeigen – dann F5/F6 zwischen Mac und Server")
                    Text(connection.label + ":").bold()
                    Text(path).font(.system(.body, design: .monospaced)).lineLimit(1).truncationMode(.head)
                    Spacer()
                    if isBusy { ProgressView().controlSize(.small) }
                    Button("Aktualisieren", systemImage: "arrow.clockwise") { Task { await go(to: path) } }
                        .disabled(isBusy)
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .padding(8)
                Divider()
                Table(entries, selection: $selection) {
                    TableColumn("Name") { entry in
                        Label(entry.name, systemImage: entry.isDirectory ? "folder.fill" : (entry.isLink ? "link" : "doc"))
                    }
                    TableColumn("Größe") { entry in
                        Text(entry.isDirectory ? "--" : entry.size.formatted(.byteCount(style: .file)))
                            .foregroundStyle(.secondary)
                    }
                    .width(90)
                    TableColumn("Geändert") { entry in
                        Text(entry.modified?.formatted(date: .numeric, time: .shortened) ?? "")
                            .foregroundStyle(.secondary)
                    }
                    .width(140)
                }
                .contextMenu(forSelectionType: RemoteEntry.ID.self) { ids in
                    Button("Herunterladen ins aktive Fenster") { Task { await download(ids) } }
                    Button("Löschen …", role: .destructive) { Task { await delete(ids) } }
                } primaryAction: { ids in
                    if ids.count == 1, let entry = entries.first(where: { $0.id == ids.first }), entry.isDirectory || entry.isLink {
                        Task { await go(to: RemoteFiles.join(path, entry.name)) }
                    } else {
                        Task { await download(ids) }
                    }
                }
                Divider()
                // Kurze Titel, Ziel und Quelle im Tooltip: lange Titel wurden gekürzt und unlesbar
                // (rainerc/twinpanes-issues#34). `fixedSize` verhindert das Kürzen.
                HStack {
                    Button("Herunterladen", systemImage: "arrow.down.circle") {
                        Task { await download(selection) }
                    }
                    .help(String(localized: "Auswahl in den Ordner „\(browser.activePane.currentURL.lastPathComponent)“ des aktiven Fensters laden"))
                    .disabled(selection.isEmpty || isBusy)
                    Button("Hochladen", systemImage: "arrow.up.circle") {
                        Task { await upload() }
                    }
                    .help(String(localized: "Auswahl im aktiven Fenster in diesen Ordner laden – auch über das Kontextmenü im Dateifenster: „Hochladen auf Server“"))
                    .disabled(browser.activePane.selectedItems.isEmpty || isBusy)
                    Button("Neuer Ordner", systemImage: "folder.badge.plus") {
                        newFolderName = ""
                        askNewFolder = true
                    }
                    .disabled(isBusy)
                    Spacer()
                }
                .fixedSize(horizontal: true, vertical: false)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                if let errorText {
                    Label(errorText, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .font(.callout)
                        .lineLimit(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding([.horizontal, .bottom], 8)
                } else if !status.isEmpty {
                    Text(status).font(.caption).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding([.horizontal, .bottom], 8)
                }
            }
        } else {
            ContentUnavailableView {
                Label("Keine Verbindung", systemImage: "server.rack")
            } description: {
                Text("Links einen Server wählen oder mit „Neu“ anlegen. SFTP nutzt deine SSH-Schlüssel, sonst das Passwort aus dem Schlüsselbund. FTP und FTPS laufen über curl.")
            } actions: {
                if let errorText {
                    Text(errorText).foregroundStyle(.red).font(.callout)
                } else if !status.isEmpty {
                    Text(status).font(.callout).foregroundStyle(.secondary)
                }
                Button("Server aus FileZilla übernehmen") { importFileZilla() }
            }
        }
    }

    // MARK: Bearbeiten

    private func editor(_ connection: RemoteConnection) -> some View {
        RemoteConnectionEditor(connection: connection, password: editingPassword) { saved, newPassword in
            if let index = connections.firstIndex(where: { $0.id == saved.id }) {
                connections[index] = saved
            } else {
                connections.append(saved)
            }
            KeychainStore.setPassword(newPassword, for: saved.keychainAccount)
            persist()
            selectedID = saved.id
        }
    }

    private func edit(_ connection: RemoteConnection) {
        editingPassword = KeychainStore.password(for: connection.keychainAccount) ?? ""
        editing = connection
    }

    private func remove(_ connection: RemoteConnection) {
        KeychainStore.setPassword("", for: connection.keychainAccount)
        connections.removeAll { $0.id == connection.id }
        if connected?.id == connection.id { connected = nil }
        persist()
    }

    /// Server aus FileZilla übernehmen: zuerst ~/.config/filezilla/sitemanager.xml, sonst Datei wählen
    private func importFileZilla() {
        var file = FileZillaImport.defaultFile
        // isReadableFile statt fileExists: in der Store-Version (Sandbox) ist die Datei evtl. sichtbar, aber nicht lesbar
        if !FileManager.default.isReadableFile(atPath: file.path) {
            let panel = NSOpenPanel()
            panel.directoryURL = file.deletingLastPathComponent()
            panel.message = String(localized: "FileZilla-Servermanager nicht gefunden – bitte die exportierte XML-Datei wählen (FileZilla: Datei → Exportieren …)")
            panel.allowedContentTypes = [.xml]
            panel.canChooseDirectories = false
            guard panel.runModal() == .OK, let chosen = panel.url else { return }
            file = chosen
        }
        do {
            let sites = try FileZillaImport.sites(from: file)
            var added = 0, skipped = 0, withoutPassword = 0
            for site in sites {
                let account = site.connection.keychainAccount
                if connections.contains(where: { $0.keychainAccount == account }) { skipped += 1; continue }
                connections.append(site.connection)
                if let password = site.password, !password.isEmpty {
                    KeychainStore.setPassword(password, for: account)
                } else if site.connection.user != "anonymous" {
                    withoutPassword += 1
                }
                added += 1
            }
            persist()
            var parts = [String(localized: "\(added) Server aus FileZilla übernommen")]
            if skipped > 0 { parts.append("\(skipped) schon vorhanden") }
            if withoutPassword > 0 { parts.append(String(localized: "\(withoutPassword) ohne Passwort (wird beim Verbinden abgefragt)")) }
            status = parts.joined(separator: ", ")
            if sites.isEmpty { errorText = String(localized: "In „\(file.lastPathComponent)“ wurden keine Server gefunden.") }
        } catch {
            errorText = String(localized: "FileZilla-Datei ließ sich nicht lesen: \(error.localizedDescription)")
        }
    }

    private func load() {
        connections = (try? JSONDecoder().decode([RemoteConnection].self, from: storedData)) ?? []
    }

    private func persist() {
        storedData = (try? JSONEncoder().encode(connections)) ?? Data()
    }

    // MARK: Verbindung

    private func open(_ connection: RemoteConnection, at startPath: String?) async {
        connected = connection
        entries = []
        selection = []
        errorText = nil
        isBusy = true
        defer { isBusy = false }
        do {
            let start: String
            if let startPath {
                start = startPath
            } else if connection.path.isEmpty {
                start = try await RemoteFiles.home(connection, password: password)
            } else {
                start = connection.path
            }
            path = start
            entries = try await RemoteFiles.list(connection, path: start, password: password)
            status = String(localized: "\(entries.count) Objekte")
        } catch {
            let message = error.localizedDescription
            if password == nil, message.localizedCaseInsensitiveContains("permission denied")
                || message.localizedCaseInsensitiveContains("login") || message.localizedCaseInsensitiveContains("access denied") {
                passwordInput = ""
                askPassword = true
            } else {
                errorText = message
            }
        }
    }

    private func go(to newPath: String) async {
        guard let connection = connected else { return }
        isBusy = true
        errorText = nil
        defer { isBusy = false }
        do {
            entries = try await RemoteFiles.list(connection, path: newPath, password: password)
            path = newPath
            selection = []
            status = String(localized: "\(entries.count) Objekte")
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func download(_ ids: Set<RemoteEntry.ID>) async {
        guard let connection = connected else { return }
        let chosen = entries.filter { ids.contains($0.id) }
        let target = browser.activePane.currentURL
        let password = password
        let folder = path
        for entry in chosen {
            let local = FileService.uniqueURL(for: entry.name, in: target)
            let remote = RemoteFiles.join(folder, entry.name)
            browser.operations.enqueue(title: "Herunterladen: \(entry.name)", onSuccess: {
                ActionLog.shared.add("Heruntergeladen von \(connection.label)", details: ["\(remote) → \(ActionLog.short(local))"])
            }) { _ in
                try await RemoteFiles.download(connection, password: password, remotePath: remote, isDirectory: entry.isDirectory, to: local)
            }
        }
        status = String(localized: "\(chosen.count) Download(s) in der Warteschlange")
    }

    private func upload() async {
        guard let connection = connected else { return }
        let files = browser.activePane.selectedItems.map(\.url)
        let password = password
        let folder = path
        for file in files {
            browser.operations.enqueue(title: String(localized: "Hochladen: \(file.lastPathComponent)"), onSuccess: {
                ActionLog.shared.add("Hochgeladen zu \(connection.label)", details: ["\(ActionLog.short(file)) → \(RemoteFiles.join(folder, file.lastPathComponent))"])
            }) { _ in
                try await RemoteFiles.upload(connection, password: password, local: file, toFolder: folder)
            }
        }
        status = String(localized: "\(files.count) Upload(s) in der Warteschlange – danach „Aktualisieren“")
    }

    private func makeFolder() async {
        guard let connection = connected, !newFolderName.isEmpty else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            try await RemoteFiles.makeFolder(connection, password: password, path: RemoteFiles.join(path, newFolderName))
            await go(to: path)
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func delete(_ ids: Set<RemoteEntry.ID>) async {
        guard let connection = connected else { return }
        let chosen = entries.filter { ids.contains($0.id) }
        let alert = NSAlert()
        alert.messageText = chosen.count == 1 ? String(localized: "„\(chosen[0].name)“ auf dem Server löschen?") : String(localized: "\(chosen.count) Objekte auf dem Server löschen?")
        alert.informativeText = String(localized: "Das lässt sich nicht widerrufen. Ordner müssen leer sein.")
        alert.addButton(withTitle: String(localized: "Löschen"))
        alert.addButton(withTitle: String(localized: "Abbrechen"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            for entry in chosen {
                try await RemoteFiles.delete(connection, password: password, path: RemoteFiles.join(path, entry.name), isDirectory: entry.isDirectory)
            }
            ActionLog.shared.add("Auf \(connection.label) gelöscht", details: chosen.map { RemoteFiles.join(path, $0.name) })
            await go(to: path)
        } catch {
            errorText = error.localizedDescription
        }
    }
}

/// Server anlegen/bearbeiten
private struct RemoteConnectionEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var connection: RemoteConnection
    @State var password: String
    let onSave: (RemoteConnection, String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(connection.host.isEmpty ? String(localized: "Neuer Server") : String(localized: "Server bearbeiten")).font(.headline)
            Form {
                TextField("Name:", text: $connection.name, prompt: Text("optional"))
                Picker("Art:", selection: $connection.kind) {
                    ForEach(RemoteConnection.Kind.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .onChange(of: connection.kind) { _, kind in connection.port = kind.defaultPort }
                TextField("Server:", text: $connection.host, prompt: Text("z. B. example.com"))
                TextField("Port:", value: $connection.port, format: .number.grouping(.never))
                TextField("Benutzer:", text: $connection.user)
                SecureField("Passwort:", text: $password, prompt: Text(connection.kind == .sftp ? String(localized: "leer = SSH-Schlüssel") : ""))
                TextField("Startordner:", text: $connection.path, prompt: Text("leer = Benutzerordner"))
            }
            Text("Das Passwort wird im macOS-Schlüsselbund gespeichert.").font(.caption).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Abbrechen", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Sichern") {
                    onSave(connection, password)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(connection.host.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(18)
        .frame(width: 440)
    }
}
