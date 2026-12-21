import SwiftUI

/// Suchleiste unter dem Fensterkopf (⌘F). Sucht rekursiv ab dem aktuellen Ordner.
struct SearchBar: View {
    @Environment(BrowserState.self) private var browser
    let pane: PaneState
    @State private var query: SearchQuery
    @FocusState private var termFocused: Bool
    @State private var regexHelperTab: RegexHelperSheet.Tab?
    @State private var showConditions = false

    init(pane: PaneState) {
        self.pane = pane
        var initial = pane.lastSearch ?? SearchQuery(root: pane.currentURL)
        if initial.spotlightQuery != nil {
            // „Zuletzt benutzt“/Tags lassen sich nicht bearbeiten – mit leerer Suche beginnen
            initial = SearchQuery(root: pane.currentURL)
        }
        if pane.editingSmartFolder == nil {
            initial.root = pane.currentURL
        }
        _query = State(initialValue: initial)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Mit Chips bekommt das Suchfeld eine eigene Zeile über den Knöpfen. AnyLayout statt if/else,
            // damit das Textfeld dabei dasselbe bleibt und den Fokus behält.
            fieldRowLayout {
                // Suchfeld mit Bedingungen als „Chips“ wie in Apple Mail: Text eintippen, Vorschlag anklicken,
                // weitere Begriffe eintippen – alle Chips zusammen schränken die Suche ein.
                TokenFieldLayout(spacing: 4) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    ForEach($query.criteria) { $criterion in
                        if criterion.isComplete {
                            SearchToken(criterion: $criterion) { removeCriterion(criterion.id) }
                        }
                    }
                    TextField(fieldPrompt, text: $query.term)
                        .textFieldStyle(.plain)
                        .focused($termFocused)
                        .onSubmit(start)
                        .onKeyPress(.delete) {
                            // Rücktaste im leeren Feld entfernt den letzten Chip (wie in Mail)
                            guard query.term.isEmpty, let last = query.criteria.last else { return .ignored }
                            removeCriterion(last.id)
                            return .handled
                        }
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .textBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.secondary.opacity(0.35)))
                HStack(spacing: 6) {
                    Picker("Modus", selection: $query.mode) {
                        ForEach(SearchQuery.Mode.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                    if query.mode == .regex {
                        Menu {
                            Button("Assistent: Was suchst du? …", systemImage: "wand.and.stars") { regexHelperTab = .wizard }
                            Button("Werkstatt (Muster bauen und testen) …", systemImage: "hammer") { regexHelperTab = .workshop }
                            Button("Anleitung & Beispiele …", systemImage: "book") { regexHelperTab = .guide }
                        } label: {
                            Label("Regex-Hilfe", systemImage: "wand.and.stars")
                        }
                        .fixedSize()
                        .help("Regex-Hilfe: Assistent, Werkstatt mit Live-Test, Anleitung")
                    }
                    Toggle("Aa", isOn: $query.caseSensitive)
                        .toggleStyle(.button)
                        .help("Groß-/Kleinschreibung beachten")
                        .disabled(query.mode == .spotlight)
                    if pane.isSearchRunning {
                        Button("Stopp") { pane.cancelSearchTask() }
                    } else {
                        Button("Suchen", action: start)
                            .keyboardShortcut(.defaultAction)
                            .disabled(query.isEmpty)
                    }
                    if let editing = pane.editingSmartFolder {
                        Button("Änderungen sichern") {
                            browser.smartFolders.update(editing, query: query)
                            start()
                            browser.flash(String(localized: "Intelligenter Ordner aktualisiert"))
                        }
                        .disabled(query.isEmpty)
                        .help("Geänderte Kriterien im intelligenten Ordner speichern")
                    }
                    Button(pane.editingSmartFolder == nil ? String(localized: "Sichern …") : String(localized: "Als neuen sichern …"),
                           systemImage: "folder.badge.gearshape") {
                        var saved = query
                        if pane.editingSmartFolder == nil { saved.root = pane.currentURL }
                        saved.title = nil
                        browser.saveSearchQuery = saved
                        browser.saveSearchName = suggestedName
                    }
                    .disabled(query.isEmpty)
                    .help("Suche als intelligenten Ordner in der Seitenleiste sichern – er zeigt bei jedem Öffnen die aktuellen Treffer")
                    Button("Schließen", systemImage: "xmark.circle.fill") { pane.closeSearch() }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .keyboardShortcut(.cancelAction)
                        .help("Suche schließen (Esc)")
                }
                .layoutPriority(1)   // erst die Knöpfe, das Suchfeld nimmt den Rest
            }
            if !suggestions.isEmpty {
                FlowLayout(spacing: 6) {
                    Text("Suchen nach:").foregroundStyle(.secondary)
                    ForEach(Array(suggestions.enumerated()), id: \.offset) { _, suggestion in
                        Button(suggestion.label) { addToken(suggestion.criterion) }
                            .buttonStyle(.bordered)
                            .help("Als Bedingung hinzufügen – danach weitere Begriffe eintippen")
                    }
                }
            }
            HStack(spacing: 5) {
                Text("Suchen in:").foregroundStyle(.secondary)
                Picker("Suchen in", selection: $query.scope) {
                    Text("Dieser Mac").tag(SearchQuery.Scope.thisMac)
                    Text("„\(folderName)“").tag(SearchQuery.Scope.folder)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                if query.criteria.count > 1 {
                    Picker("Verknüpfung", selection: $query.matchAll) {
                        Text("Alle Bedingungen erfüllt").tag(true)
                        Text("Mindestens eine erfüllt").tag(false)
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                Spacer(minLength: 0)
                Toggle(isOn: $showConditions) {
                    Label("Bedingungen", systemImage: "line.3.horizontal.decrease.circle")
                }
                .toggleStyle(.button)
                .help("Alle Bedingungen als Zeilen bearbeiten (Datum, Größe … genau einstellen)")
                Button("Bedingung", systemImage: "plus.circle") {
                    showConditions = true
                    addCriterion(after: nil)
                }
                .help("Weitere Bedingung hinzufügen, z. B. Art, Datum, Größe, Tag")
            }
            if showConditions {
                ForEach($query.criteria) { $criterion in
                    SearchCriterionRow(criterion: $criterion,
                                       onAdd: { addCriterion(after: criterion.id) },
                                       onRemove: { removeCriterion(criterion.id) })
                        .onSubmit(start)
                }
            }
            HStack(spacing: 6) {
                Image(systemName: "doc.text.magnifyingglass").foregroundStyle(.secondary)
                TextField("Enthält Text (optional)", text: $query.contentText)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(start)
                if query.mode != .spotlight {
                    Picker("Kodierung", selection: $query.encoding) {
                        ForEach(SearchQuery.TextEncoding.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .disabled(query.contentText.isEmpty)
                    Toggle("Unsichtbare", isOn: $query.includeHidden)
                        .toggleStyle(.checkbox)
                }
            }
            Text(scopeDescription)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .controlSize(.small)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        // Nie breiter als das Fenster werden: Sonst verschiebt die Suchleiste die ganze Seite unter die Seitenleiste
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .clipped()
        .background(.bar)
        .onAppear { termFocused = true }
        .task(id: query.criteria) {
            // Geänderte Bedingungen nach kurzer Pause automatisch suchen (wie in Mail)
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled, !query.isEmpty, pane.activeSearch?.criteria != query.criteria else { return }
            start()
        }
        .sheet(item: $regexHelperTab) { tab in
            RegexHelperSheet(purpose: .search, sampleNames: regexSamples, pattern: query.term,
                             caseSensitive: query.caseSensitive, initialTab: tab) { pattern, _, caseSensitive in
                query.term = pattern
                query.caseSensitive = caseSensitive
            }
        }
    }

    /// Namen zum Ausprobieren: aktueller Ordner (bzw. aktuelle Treffer) plus eine Ebene darunter.
    private var regexSamples: [String] {
        var names = pane.items.map(\.name)
        if names.count < 300 {
            for folder in pane.items.filter(\.isBrowsableFolder).prefix(20) {
                names += ((try? FileManager.default.contentsOfDirectory(atPath: folder.url.path)) ?? [])
                    .filter { !$0.hasPrefix(".") }.prefix(30)
            }
        }
        var seen = Set<String>()
        return names.filter { seen.insert($0).inserted }
    }

    private var fieldRowLayout: AnyLayout {
        query.criteria.contains(where: \.isComplete)
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 6))
    }

    private func start() {
        // Ab dem Ordner suchen, der gerade angezeigt wird (beim Bearbeiten eines intelligenten Ordners: dessen Ordner).
        if pane.editingSmartFolder == nil { query.root = pane.currentURL }
        pane.startSearch(query)
    }

    private var fieldPrompt: String {
        if query.mode == .wildcard { return String(localized: "z. B. *.jpg; *.png") }
        return query.criteria.isEmpty ? String(localized: "Suchbegriff – Name, Inhalt, Art, Tag, Datum …") : String(localized: "Weiteren Begriff eingeben …")
    }

    /// Vorschläge zum eingetippten Text, wie in Mail („Betreff enthält …“, „Von …“).
    private var suggestions: [(label: String, criterion: SearchCriterion)] {
        let text = query.term.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, query.mode == .contains || query.mode == .spotlight else { return [] }
        var result: [(label: String, criterion: SearchCriterion)] = []
        func textCriterion(_ attribute: SearchCriterion.Attribute,
                           _ op: SearchCriterion.TextOperator = .contains) -> SearchCriterion {
            var criterion = SearchCriterion(attribute: attribute)
            criterion.textOperator = op
            criterion.text = text
            return criterion
        }
        result.append((String(localized: "Name enthält „\(text)“"), textCriterion(.name)))
        result.append((String(localized: "Name beginnt mit „\(text)“"), textCriterion(.name, .begins)))
        result.append((String(localized: "Inhalt enthält „\(text)“"), textCriterion(.contents)))
        result.append((String(localized: "Tag „\(text)“"), textCriterion(.tag, .equals)))
        let lower = text.lowercased()
        // Art, wenn der Text dazu passt („bild“, „pdf“, „ordner“ …)
        for kind in SearchCriterion.Kind.allCases
        where lower.count >= 2 && (kind.title.lowercased().hasPrefix(lower) || kind.rawValue.hasPrefix(lower)) {
            var criterion = SearchCriterion(attribute: .kind)
            criterion.kind = kind
            result.append((String(localized: "Art: \(kind.title)"), criterion))
        }
        // Dateiendung bei kurzen Wörtern ohne Leerzeichen („pdf“, „.jpg“)
        let ext = lower.trimmingCharacters(in: CharacterSet(charactersIn: "."))
        if !ext.isEmpty, ext.count <= 5, !ext.contains(" "), ext.allSatisfy({ $0.isLetter || $0.isNumber }) {
            var criterion = SearchCriterion(attribute: .fileExtension)
            criterion.text = ext
            result.append((String(localized: "Endung .\(ext)"), criterion))
        }
        // Datumsangaben: „heute“, „gestern“, „woche“, „monat“, „jahr“ oder eine Jahreszahl
        let dateWords: [(String, SearchCriterion.DateOperator)] = [
            ("heute", .today), ("gestern", .yesterday), ("diese woche", .thisWeek),
            ("diesen monat", .thisMonth), ("dieses jahr", .thisYear),
            ("today", .today), ("yesterday", .yesterday), ("this week", .thisWeek),
            ("this month", .thisMonth), ("this year", .thisYear),
        ]
        for (word, op) in dateWords
        where lower.count >= 3 && (word.hasPrefix(lower) || word.split(separator: " ").last.map({ $0.hasPrefix(lower) }) == true) {
            var criterion = SearchCriterion(attribute: .modified)
            criterion.dateOperator = op
            result.append((String(localized: "Geändert \(op.title)"), criterion))
        }
        if let year = Int(text), (1970...2100).contains(year) {
            var criterion = SearchCriterion(attribute: .modified)
            criterion.dateOperator = .inYear
            criterion.amount = year
            result.append((String(localized: "Geändert im Jahr \(text)"), criterion))
            criterion.attribute = .created
            result.append((String(localized: "Erstellt im Jahr \(text)"), criterion))
        }
        return result
    }

    private func addToken(_ criterion: SearchCriterion) {
        query.criteria.append(criterion)
        query.term = ""
        termFocused = true
        start()
    }

    private func removeCriterion(_ id: SearchCriterion.ID) {
        query.criteria.removeAll { $0.id == id }
        if query.isEmpty {
            pane.stopSearch()
        } else {
            start()
        }
    }

    private var folderName: String {
        let url = pane.editingSmartFolder == nil ? pane.currentURL : query.root
        return FileManager.default.displayName(atPath: url.path)
    }

    private var scopeDescription: String {
        let base = query.scope == .thisMac
            ? String(localized: "Sucht auf diesem Mac (Spotlight-Index)")
            : String(localized: "Sucht in „\(folderName)“ und allen Unterordnern")
        let active = query.criteria.filter(\.isComplete).count
        return active == 0 ? base : base + " · " + (active == 1 ? String(localized: "1 Bedingung") : String(localized: "\(active) Bedingungen"))
    }

    private var suggestedName: String {
        if !query.term.isEmpty { return query.term }
        if !query.contentText.isEmpty { return query.contentText }
        return query.criteria.first.map(SearchCriterionRow.summary) ?? String(localized: "Suche")
    }

    private func addCriterion(after id: SearchCriterion.ID?) {
        // Nächste sinnvolle Eigenschaft vorschlagen (wie im Finder: Art, dann Datum …)
        let used = Set(query.criteria.map(\.attribute))
        let next = [SearchCriterion.Attribute.kind, .modified, .name, .size, .tag, .created, .lastOpened,
                    .fileExtension, .contents].first { !used.contains($0) } ?? .name
        let criterion = SearchCriterion(attribute: next)
        if let id, let index = query.criteria.firstIndex(where: { $0.id == id }) {
            query.criteria.insert(criterion, at: index + 1)
        } else {
            query.criteria.append(criterion)
        }
    }
}

/// Eine Bedingungszeile: [Eigenschaft] [Vergleich] [Wert]  (−) (+)
struct SearchCriterionRow: View {
    @Binding var criterion: SearchCriterion
    let onAdd: () -> Void
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Picker("Eigenschaft", selection: $criterion.attribute) {
                ForEach(SearchCriterion.Attribute.allCases) { Text($0.title).tag($0) }
            }
            .labelsHidden()
            .frame(width: 150)
            valueEditor
            Spacer(minLength: 0)
            Button("Entfernen", systemImage: "minus.circle", action: onRemove)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Bedingung entfernen")
            Button("Hinzufügen", systemImage: "plus.circle", action: onAdd)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Bedingung darunter hinzufügen")
        }
    }

    @ViewBuilder
    private var valueEditor: some View {
        switch criterion.attribute {
        case .kind:
            Text("ist").foregroundStyle(.secondary)
            Picker("Art", selection: $criterion.kind) {
                ForEach(SearchCriterion.Kind.allCases) { Text($0.title).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
        case .name, .contents, .tag:
            Picker("Vergleich", selection: $criterion.textOperator) {
                ForEach(SearchCriterion.TextOperator.allCases) { Text($0.title).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
            TextField(criterion.attribute == .tag ? String(localized: "z. B. Rot, Wichtig") : String(localized: "Text"), text: $criterion.text)
                .textFieldStyle(.roundedBorder)
                .frame(minWidth: 120, maxWidth: 260)
        case .fileExtension:
            Text("ist").foregroundStyle(.secondary)
            TextField("z. B. pdf", text: $criterion.text)
                .textFieldStyle(.roundedBorder)
                .frame(width: 90)
        case .modified, .created, .lastOpened:
            Picker("Zeitraum", selection: $criterion.dateOperator) {
                ForEach(SearchCriterion.DateOperator.allCases) { Text($0.title).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
            switch criterion.dateOperator {
            case .withinLast:
                TextField("Anzahl", value: $criterion.amount, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 50)
                Picker("Einheit", selection: $criterion.dateUnit) {
                    ForEach(SearchCriterion.DateUnit.allCases) { Text($0.title).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            case .inYear:
                TextField("Jahr", value: $criterion.amount, format: .number.grouping(.never))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 60)
            case .before, .after, .exactly:
                DatePicker("Datum", selection: $criterion.date, displayedComponents: .date)
                    .labelsHidden()
                    .datePickerStyle(.field)
            default:
                EmptyView()
            }
        case .size:
            Picker("Vergleich", selection: $criterion.sizeOperator) {
                ForEach(SearchCriterion.SizeOperator.allCases) { Text($0.title).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
            TextField("Größe", value: $criterion.size, format: .number)
                .textFieldStyle(.roundedBorder)
                .frame(width: 70)
            Picker("Einheit", selection: $criterion.sizeUnit) {
                ForEach(SearchCriterion.SizeUnit.allCases) { Text($0.title).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
        }
    }

    /// Kurzbeschreibung, z. B. „Art: Bild“ – als Namensvorschlag beim Sichern.
    static func summary(_ criterion: SearchCriterion) -> String {
        switch criterion.attribute {
        case .kind: return String(localized: "Art: \(criterion.kind.title)")
        case .fileExtension: return String(localized: "Endung .\(criterion.text.trimmingCharacters(in: CharacterSet(charactersIn: ". ")))")
        case .name, .contents, .tag:
            let quoted = AppLanguage.running == .english ? "“\(criterion.text)”" : "„\(criterion.text)“"
            return "\(criterion.attribute.title) \(criterion.textOperator.title) \(quoted)"
        case .modified, .created, .lastOpened:
            let when: String = switch criterion.dateOperator {
            case .withinLast: String(localized: "letzte \(criterion.amount) \(criterion.dateUnit.title)")
            case .inYear: String(localized: "im Jahr \(String(criterion.amount))")
            case .before, .after, .exactly:
                "\(criterion.dateOperator.title) \(criterion.date.formatted(date: .numeric, time: .omitted))"
            default: criterion.dateOperator.title
            }
            return "\(criterion.attribute.title) \(when)"
        case .size: return "\(criterion.sizeOperator.title) \(criterion.size.formatted()) \(criterion.sizeUnit.title)"
        }
    }
}

/// Eine Bedingung als Chip im Suchfeld. Klick öffnet ein Menü zum Umstellen (z. B. Name → Inhalt), × entfernt sie.
struct SearchToken: View {
    @Binding var criterion: SearchCriterion
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 2) {
            Menu {
                menuContent
                Divider()
                Button("Entfernen", role: .destructive, action: onRemove)
            } label: {
                Text(SearchCriterionRow.summary(criterion)).lineLimit(1)
            }
            .menuStyle(.button)
            .buttonStyle(.borderless)
            .fixedSize()
            Button("Entfernen", systemImage: "xmark.circle.fill", action: onRemove)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
        }
        .padding(.leading, 7)
        .padding(.trailing, 3)
        .padding(.vertical, 1)
        .background(Capsule().fill(Color.accentColor.opacity(0.18)))
    }

    @ViewBuilder
    private var menuContent: some View {
        switch criterion.attribute {
        case .name, .contents, .tag, .fileExtension:
            Picker("Suchen in", selection: $criterion.attribute) {
                Text("Name").tag(SearchCriterion.Attribute.name)
                Text("Inhalt").tag(SearchCriterion.Attribute.contents)
                Text("Tag").tag(SearchCriterion.Attribute.tag)
                Text("Dateiendung").tag(SearchCriterion.Attribute.fileExtension)
            }
            .pickerStyle(.inline)
            if criterion.attribute != .fileExtension {
                Picker("Vergleich", selection: $criterion.textOperator) {
                    ForEach(SearchCriterion.TextOperator.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.inline)
            }
        case .kind:
            Picker("Art", selection: $criterion.kind) {
                ForEach(SearchCriterion.Kind.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.inline)
        case .modified, .created, .lastOpened:
            Picker("Datum", selection: $criterion.attribute) {
                Text("Änderungsdatum").tag(SearchCriterion.Attribute.modified)
                Text("Erstellungsdatum").tag(SearchCriterion.Attribute.created)
                Text("Zuletzt geöffnet").tag(SearchCriterion.Attribute.lastOpened)
            }
            .pickerStyle(.inline)
            let quick: [SearchCriterion.DateOperator] = [.today, .yesterday, .thisWeek, .thisMonth, .thisYear]
            Picker("Zeitraum", selection: $criterion.dateOperator) {
                ForEach(quick.contains(criterion.dateOperator) ? quick : quick + [criterion.dateOperator]) { op in
                    Text(op == criterion.dateOperator && !quick.contains(op) ? SearchCriterionRow.summary(criterion) : op.title)
                        .tag(op)
                }
            }
            .pickerStyle(.inline)
        case .size:
            Picker("Größe", selection: $criterion.sizeOperator) {
                ForEach(SearchCriterion.SizeOperator.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.inline)
        }
    }
}

/// Suchfeld mit Chips: bricht um, wenn der Platz nicht reicht; das letzte Element (Textfeld) füllt den Rest seiner Zeile.
struct TokenFieldLayout: Layout {
    var spacing: CGFloat = 4
    /// Weniger Platz bekommt das Textfeld nicht, sonst rutscht es in die nächste Zeile
    var minFieldWidth: CGFloat = 90

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = max(proposal.replacingUnspecifiedDimensions(by: CGSize(width: 320, height: 0)).width, minFieldWidth + 24)
        let height = frames(width: width, subviews: subviews).map(\.maxY).max() ?? 0
        return CGSize(width: width.isFinite ? width : 320, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, frames(width: bounds.width, subviews: subviews)) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                          proposal: ProposedViewSize(frame.size))
        }
    }

    private func frames(width: CGFloat, subviews: Subviews) -> [CGRect] {
        var result: [CGRect] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, rowStart = 0
        /// Elemente einer Zeile senkrecht mittig ausrichten
        func finishRow() {
            for index in rowStart..<result.count { result[index].origin.y = y + (rowHeight - result[index].height) / 2 }
        }
        for index in subviews.indices {
            let isField = index == subviews.count - 1
            var size = subviews[index].sizeThatFits(.unspecified)
            size.width = isField ? min(minFieldWidth, width) : min(size.width, width)
            if x > 0, x + size.width > width {
                finishRow()
                y += rowHeight + spacing
                (x, rowHeight, rowStart) = (0, 0, result.count)
            }
            if isField, width.isFinite { size.width = max(width - x, 0) }
            result.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        finishRow()
        return result
    }
}
