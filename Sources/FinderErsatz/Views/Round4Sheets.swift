import SwiftUI

// MARK: - Attribute ändern

/// Attribute für viele Objekte auf einmal ändern (Total Commander: „Dateiattribute ändern“)
struct AttributesSheet: View {
    @Environment(BrowserState.self) private var browser
    @Environment(\.dismiss) private var dismiss
    let request: AttributesRequest

    enum TriState: String, CaseIterable { case keep, on, off }

    @State private var setModified = false
    @State private var modified = Date.now
    @State private var setCreated = false
    @State private var created = Date.now
    @State private var setPermissions = false
    /// Bits in der Reihenfolge rwx rwx rwx (Besitzer, Gruppe, Andere)
    @State private var bits: [Bool] = Array(repeating: false, count: 9)
    @State private var locked = TriState.keep
    @State private var hidden = TriState.keep
    @State private var hideExtension = TriState.keep
    @State private var recursive = false
    @State private var setOwner = false
    @State private var owner = ""
    @State private var setGroup = false
    @State private var group = ""
    @State private var showSystemAccounts = false
    @State private var users: [Accounts.Entry] = []
    @State private var groups: [Accounts.Entry] = []

    /// Liste für den Picker: ohne Systemkonten (außer dem gerade gewählten)
    private func visible(_ entries: [Accounts.Entry], selected: String) -> [Accounts.Entry] {
        var list = showSystemAccounts ? entries : entries.filter { !$0.isSystem || $0.name == selected }
        if !selected.isEmpty, !list.contains(where: { $0.name == selected }) {
            list.insert(Accounts.Entry(name: selected, number: 0), at: 0)
        }
        return list
    }

    private var containsFolders: Bool {
        request.urls.contains { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
    }

    private var mode: Int {
        bits.enumerated().reduce(0) { result, entry in entry.element ? result | (1 << (8 - entry.offset)) : result }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(request.urls.count == 1 ? String(localized: "Attribute von „\(request.urls[0].lastPathComponent)“")
                                         : String(localized: "Attribute von \(request.urls.count) Objekten"))
                .font(.headline)
            Form {
                Section("Datum") {
                    HStack {
                        Toggle("Änderungsdatum", isOn: $setModified)
                        DatePicker("", selection: $modified).labelsHidden().disabled(!setModified)
                        Button("Jetzt") { modified = .now; setModified = true }
                    }
                    HStack {
                        Toggle("Erstellungsdatum", isOn: $setCreated)
                        DatePicker("", selection: $created).labelsHidden().disabled(!setCreated)
                        Button("Wie Änderung") { created = modified; setCreated = true }
                    }
                }
                Section("Rechte") {
                    Toggle("Rechte setzen (\(String(mode, radix: 8)))", isOn: $setPermissions)
                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 4) {
                        GridRow {
                            Text("")
                            Text("Lesen").font(.caption)
                            Text("Schreiben").font(.caption)
                            Text("Ausführen").font(.caption)
                        }
                        ForEach(0..<3, id: \.self) { row in
                            GridRow {
                                Text(["Besitzer", String(localized: "Gruppe"), "Andere"][row])
                                ForEach(0..<3, id: \.self) { column in
                                    Toggle("", isOn: $bits[row * 3 + column]).labelsHidden()
                                }
                            }
                        }
                    }
                    .disabled(!setPermissions)
                }
                Section("Eigentümer und Gruppe") {
                    HStack {
                        Toggle("Eigentümer", isOn: $setOwner)
                        Spacer()
                        Picker("", selection: $owner) {
                            ForEach(visible(users, selected: owner)) { Text(verbatim: $0.name).tag($0.name) }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 220)
                        .disabled(!setOwner)
                    }
                    HStack {
                        Toggle("Gruppe", isOn: $setGroup)
                        Spacer()
                        Picker("", selection: $group) {
                            ForEach(visible(groups, selected: group)) { Text(verbatim: $0.name).tag($0.name) }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 220)
                        .disabled(!setGroup)
                    }
                    Toggle("Systemkonten anzeigen", isOn: $showSystemAccounts)
                    if setOwner || setGroup {
                        Text("Einen anderen Eigentümer oder eine Gruppe, in der du nicht Mitglied bist, setzt macOS nur nach Eingabe eines Administrator-Passworts.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Section("Eigenschaften") {
                    triPicker("Gesperrt (Finder-Schloss)", $locked)
                    triPicker("Unsichtbar", $hidden)
                    triPicker("Endung ausblenden", $hideExtension)
                }
                if containsFolders {
                    Toggle("Auch für alle Objekte in den Ordnern", isOn: $recursive)
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("Abbrechen", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Übernehmen") {
                    browser.applyAttributes(changes, to: request.urls)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(changes.isEmpty)
            }
        }
        .padding(18)
        .frame(minWidth: 520, maxWidth: 520, minHeight: 680)
        .onAppear(perform: loadFromFirst)
    }

    private func triPicker(_ title: String, _ value: Binding<TriState>) -> some View {
        Picker(title, selection: value) {
            Text("nicht ändern").tag(TriState.keep)
            Text("ein").tag(TriState.on)
            Text("aus").tag(TriState.off)
        }
    }

    private var changes: AttributeChanges {
        var result = AttributeChanges()
        if setModified { result.modified = modified }
        if setCreated { result.created = created }
        if setPermissions { result.permissions = mode }
        result.locked = locked == .keep ? nil : locked == .on
        result.hidden = hidden == .keep ? nil : hidden == .on
        result.hideExtension = hideExtension == .keep ? nil : hideExtension == .on
        if setOwner, !owner.isEmpty { result.owner = owner }
        if setGroup, !group.isEmpty { result.group = group }
        result.recursive = recursive
        return result
    }

    /// Startwerte vom ersten Objekt
    private func loadFromFirst() {
        guard let first = request.urls.first else { return }
        let values = try? first.resourceValues(forKeys: [.contentModificationDateKey, .creationDateKey])
        modified = values?.contentModificationDate ?? .now
        created = values?.creationDate ?? .now
        let attributes = (try? FileManager.default.attributesOfItem(atPath: first.path)) ?? [:]
        let mode = (attributes[.posixPermissions] as? NSNumber)?.intValue ?? 0o644
        bits = (0..<9).map { mode & (1 << (8 - $0)) != 0 }
        owner = attributes[.ownerAccountName] as? String ?? ""
        group = attributes[.groupOwnerAccountName] as? String ?? ""
        users = Accounts.users()
        groups = Accounts.groups()
    }
}

// MARK: - Aufteilen

struct SplitSheet: View {
    @Environment(BrowserState.self) private var browser
    @Environment(\.dismiss) private var dismiss
    let request: SplitRequest

    @AppStorage("split.sizeMB") private var sizeMB = 100.0
    @AppStorage("split.toOther") private var toOtherPane = true

    private static let presets: [(String, Double)] = [
        ("10 MB", 10), ("25 MB (E-Mail)", 25), ("100 MB", 100), ("700 MB (CD)", 700),
        ("1 GB", 1_000), ("4 GB (FAT32)", 4_095), ("4,7 GB (DVD)", 4_700),
    ]

    private var partSize: Int64 { Int64(max(sizeMB, 0.01) * 1_000_000) }
    private var partCount: Int64 { max(1, (request.size + partSize - 1) / partSize) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("„\(request.file.lastPathComponent)“ aufteilen").font(.headline)
            Text("Größe: \(request.size.formatted(.byteCount(style: .file)))").foregroundStyle(.secondary)
            HStack {
                Text("Teilgröße:")
                TextField("", value: $sizeMB, format: .number.precision(.fractionLength(0...2)))
                    .frame(width: 90)
                Text("MB")
                Menu("Vorgaben") {
                    ForEach(Self.presets.indices, id: \.self) { index in
                        Button(Self.presets[index].0) { sizeMB = Self.presets[index].1 }
                    }
                }
                .fixedSize()
            }
            Text("Ergibt \(partCount) Teile: \(request.file.lastPathComponent).001 … .\(String(format: "%03lld", partCount))")
                .font(.callout)
                .foregroundStyle(partCount > 999 ? Color.orange : Color.secondary)
            Picker("Ziel:", selection: $toOtherPane) {
                Text("Anderes Fenster (\(browser.otherPane.currentURL.lastPathComponent))").tag(true)
                Text("Gleicher Ordner").tag(false)
            }
            .pickerStyle(.radioGroup)
            Text("Zum Zusammenfügen den ersten Teil (.001) auswählen und „Dateien zusammenfügen“ wählen – auch im Terminal mit cat möglich.")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Abbrechen", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Aufteilen") {
                    let folder = toOtherPane ? browser.otherPane.currentURL : request.file.deletingLastPathComponent()
                    browser.split(request.file, partSize: partSize, into: folder)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(partCount < 2)
            }
        }
        .padding(18)
        .frame(width: 480)
    }
}

// MARK: - Packen

struct PackSheet: View {
    @Environment(BrowserState.self) private var browser
    @Environment(\.dismiss) private var dismiss
    let request: PackRequest

    @AppStorage("pack.format") private var formatRaw = ArchiveService.PackFormat.zip.rawValue
    @AppStorage("pack.toOther") private var toOtherPane = false
    @State private var name = ""
    @State private var password = ""

    private var format: ArchiveService.PackFormat { ArchiveService.PackFormat(rawValue: formatRaw) ?? .zip }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(request.sources.count == 1 ? String(localized: "„\(request.sources[0].lastPathComponent)“ packen")
                                            : String(localized: "\(request.sources.count) Objekte packen"))
                .font(.headline)
            Form {
                Picker("Format:", selection: $formatRaw) {
                    ForEach(ArchiveService.PackFormat.allCases) { Text($0.title).tag($0.rawValue) }
                }
                HStack {
                    TextField("Name:", text: $name)
                    Text(".\(format.fileExtension)").foregroundStyle(.secondary)
                }
                Picker("Ziel:", selection: $toOtherPane) {
                    Text("Gleicher Ordner").tag(false)
                    Text("Anderes Fenster (\(browser.otherPane.currentURL.lastPathComponent))").tag(true)
                }
                if format == .zip {
                    SecureField("Passwort (optional):", text: $password)
                    Text("ZIP-Verschlüsselung ist schwach (ZipCrypto) – für Vertrauliches lieber ein verschlüsseltes Disk-Image.")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("RAR kann macOS nur entpacken, nicht erstellen. Passwörter gibt es hier nur bei ZIP.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack {
                Spacer()
                Button("Abbrechen", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Packen") {
                    let folder = toOtherPane ? browser.otherPane.currentURL : (request.sources.first?.deletingLastPathComponent() ?? browser.activePane.currentURL)
                    let base = name.trimmingCharacters(in: .whitespaces).isEmpty ? String(localized: "Archiv") : name
                    let archive = FileService.uniqueURL(for: "\(base).\(format.fileExtension)", in: folder)
                    browser.pack(request.sources, to: archive, format: format, password: format == .zip ? password : nil)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(18)
        .frame(width: 480)
        .onAppear {
            name = request.sources.count == 1 ? request.sources[0].deletingPathExtension().lastPathComponent : "Archiv"
        }
    }
}
