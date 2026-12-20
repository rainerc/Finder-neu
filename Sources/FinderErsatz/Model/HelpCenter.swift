import SwiftUI
import AppKit

/// Ein Baustein eines Hilfethemas (aus einer einfachen Markdown-Datei gelesen).
enum HelpBlock: Hashable {
    case heading(level: Int, text: String)
    case paragraph(String)
    case bullets([String])
    case numbered([String])
    /// `> …` – hervorgehobener Hinweis
    case note(String)
    /// `| a | b |` – Tabelle, erste Zeile ist der Kopf
    case table([[String]])
    /// `@generated shortcuts` – an dieser Stelle die aktuelle Kürzel-Liste einsetzen
    case shortcutList
}

/// Ein Hilfethema = eine Datei in `Support/Help/<Sprache>/NN-id.md`.
struct HelpTopic: Identifiable, Hashable {
    let id: String
    let title: String
    let symbol: String
    let section: String
    let keywords: [String]
    let blocks: [HelpBlock]

    /// Gesamter Text für die Suche (ohne Markdown-Zeichen)
    var searchableText: String {
        var parts = [title] + keywords
        for block in blocks {
            switch block {
            case .heading(_, let text), .paragraph(let text), .note(let text): parts.append(text)
            case .bullets(let items), .numbered(let items): parts.append(contentsOf: items)
            case .table(let rows): parts.append(contentsOf: rows.flatMap { $0 })
            case .shortcutList: parts.append(contentsOf: ShortcutAction.available.map(\.title))
            }
        }
        return HelpCenter.plain(parts.joined(separator: "\n"))
    }
}

/// Hilfe-System: lädt die Themen, merkt Auswahl, Suche und Verlauf des Hilfefensters.
///
/// Inhalte liegen als Markdown in `Support/Help/de` und `Support/Help/en` (`build-app.sh` kopiert sie nach
/// `Contents/Resources/Help`). Unterstützt: `# Titel`, Kopfzeilen `@symbol:`, `@section:`, `@keywords:`,
/// `##`/`###`, Absätze, `- ` Listen, `1. ` Aufzählungen, `> ` Hinweise, `| … |` Tabellen, `@generated shortcuts`,
/// Inline-Markdown (fett, kursiv, `Code`, Links; `[Text](help:id)` springt zu einem anderen Thema) und
/// `{{key:aktion}}` → aktuelles Tastenkürzel der `ShortcutAction` (also auch eigene Belegungen).
@MainActor
@Observable
final class HelpCenter {
    static let shared = HelpCenter()
    static let windowID = "help"

    private(set) var topics: [HelpTopic] = []
    var selectedID: String? {
        didSet {
            guard !navigatingHistory, let oldValue, oldValue != selectedID else { return }
            backStack.append(oldValue)
            forwardStack.removeAll()
        }
    }
    var searchText = ""
    private(set) var backStack: [String] = []
    private(set) var forwardStack: [String] = []
    @ObservationIgnored private var navigatingHistory = false
    /// Das Hilfefenster (⌘W soll es schließen statt einen Tab, siehe AppDelegate)
    @ObservationIgnored weak var window: NSWindow?

    private init() {
        reload()
    }

    var selectedTopic: HelpTopic? {
        topics.first { $0.id == selectedID }
    }

    struct TopicSection: Identifiable {
        let title: String
        var topics: [HelpTopic]
        var id: String { title }
    }

    /// Abschnitte der Seitenleiste in der Reihenfolge der Dateien
    var sections: [TopicSection] {
        var result: [TopicSection] = []
        for topic in topics {
            if let index = result.firstIndex(where: { $0.title == topic.section }) {
                result[index].topics.append(topic)
            } else {
                result.append(TopicSection(title: topic.section, topics: [topic]))
            }
        }
        return result
    }

    // MARK: Öffnen

    /// Zeigt ein Thema (oder das erste) – das Fenster öffnet der Aufrufer per `openWindow(id: HelpCenter.windowID)`.
    func show(topic id: String? = nil, search: String? = nil) {
        if let search {
            searchText = search
        } else if id != nil {
            searchText = ""   // bestimmtes Thema → Seitenleiste wieder mit allen Themen
        }
        if let id, topics.contains(where: { $0.id == id }) {
            selectedID = id
        } else if selectedID == nil {
            selectedID = topics.first?.id
        }
        window?.makeKeyAndOrderFront(nil)
    }

    func goBack() {
        guard let previous = backStack.popLast() else { return }
        if let selectedID { forwardStack.append(selectedID) }
        navigatingHistory = true
        selectedID = previous
        navigatingHistory = false
    }

    func goForward() {
        guard let next = forwardStack.popLast() else { return }
        if let selectedID { backStack.append(selectedID) }
        navigatingHistory = true
        selectedID = next
        navigatingHistory = false
    }

    /// Behandelt `help:thema`-Links im Hilfetext.
    func handle(_ url: URL) -> Bool {
        guard url.scheme == "help" else { return false }
        let id = String(url.absoluteString.dropFirst("help:".count))
        if topics.contains(where: { $0.id == id }) { selectedID = id }
        return true
    }

    // MARK: Suche

    struct SearchHit: Identifiable {
        let topic: HelpTopic
        let snippet: String
        var id: String { topic.id }
    }

    /// Themen, die alle Suchwörter enthalten; Treffer im Titel zuerst.
    var searchHits: [SearchHit] {
        let words = Self.searchWords(searchText)
        guard !words.isEmpty else { return [] }
        var hits: [(score: Int, hit: SearchHit)] = []
        for topic in topics {
            let text = topic.searchableText
            guard words.allSatisfy({ text.contains($0) }) else { continue }
            let title = Self.plain(topic.title)
            let score = words.filter { title.contains($0) }.count * 10
                + words.filter { Self.plain(topic.keywords.joined(separator: " ")).contains($0) }.count * 3
            hits.append((score, SearchHit(topic: topic, snippet: Self.snippet(in: topic, for: words[0]))))
        }
        return hits.sorted { $0.score > $1.score }.map(\.hit)
    }

    nonisolated static func searchWords(_ text: String) -> [String] {
        plain(text).split(whereSeparator: \.isWhitespace).map(String.init)
    }

    /// Kleinbuchstaben ohne Akzente, ohne Markdown-Zeichen
    nonisolated static func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "`", with: "")
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
    }

    private static func snippet(in topic: HelpTopic, for word: String) -> String {
        var lines: [String] = []
        for block in topic.blocks {
            switch block {
            case .paragraph(let text), .note(let text), .heading(_, let text): lines.append(text)
            case .bullets(let items), .numbered(let items): lines.append(contentsOf: items)
            case .table(let rows): lines.append(contentsOf: rows.map { $0.joined(separator: " – ") })
            case .shortcutList: lines.append(contentsOf: ShortcutAction.available.map(\.title))
            }
        }
        let line = lines.first { plain($0).contains(word) } ?? lines.first ?? ""
        let clean = line.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "`", with: "")
            .replacingOccurrences(of: #"\[([^\]]*)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
        return clean.count > 140 ? String(clean.prefix(140)) + " …" : clean
    }

    // MARK: Laden

    func reload() {
        topics = Self.loadTopics()
        if selectedID == nil || !topics.contains(where: { $0.id == selectedID }) {
            navigatingHistory = true
            selectedID = topics.first?.id
            navigatingHistory = false
        }
    }

    /// Sprache der Hilfe: wie die App-Oberfläche (Deutsch = Ausgangssprache, sonst Englisch)
    static var language: String {
        Bundle.main.preferredLocalizations.first?.hasPrefix("en") == true ? "en" : "de"
    }

    /// `Contents/Resources/Help` in der App, beim Testen ohne Bundle `Support/Help` im Projekt.
    static var helpRoot: URL? {
        let fileManager = FileManager.default
        if let resources = Bundle.main.resourceURL?.appendingPathComponent("Help"),
           fileManager.fileExists(atPath: resources.path) {
            return resources
        }
        let source = URL(fileURLWithPath: #filePath)   // …/Sources/FinderErsatz/Model/HelpCenter.swift
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Support/Help")
        return fileManager.fileExists(atPath: source.path) ? source : nil
    }

    private static func loadTopics() -> [HelpTopic] {
        guard let root = helpRoot else {
            return [HelpTopic(id: "fehlt", title: String(localized: "Hilfe nicht gefunden"), symbol: "exclamationmark.triangle",
                              section: "", keywords: [],
                              blocks: [.paragraph(String(localized: "Die Hilfedateien fehlen in der App. Bitte die App mit ./scripts/build-app.sh bauen."))])]
        }
        var folder = root.appendingPathComponent(language)
        if !FileManager.default.fileExists(atPath: folder.path) { folder = root.appendingPathComponent("de") }
        let files = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "md" }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        return files.compactMap { url in
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
            // „03-navigation.md“ → id „navigation“ (gleiche ids in allen Sprachen, damit Links passen)
            var id = url.deletingPathExtension().lastPathComponent
            if let dash = id.firstIndex(of: "-"), id[..<dash].allSatisfy(\.isNumber) { id = String(id[id.index(after: dash)...]) }
            // Store-Version: Befehlszeile, eigene Lizenz und der Verlauf der direkten Betas gibt es dort nicht
            if Distribution.isAppStore, ["befehlszeile", "lizenz", "versionsverlauf"].contains(id) { return nil }
            return parse(editionFiltered(text), id: id)
        }
    }

    /// Abschnitte nur für eine Ausgabe: Zeilen zwischen `@nur direkt` bzw. `@nur store` und `@ende` bleiben nur
    /// in dieser Ausgabe stehen (Marker in beiden Sprachen gleich). So verweist die Store-Hilfe nicht auf die
    /// direkte Version oder deren Website (Prüfung durch Apple, docs/APPSTORE.md).
    nonisolated static func editionFiltered(_ text: String) -> String {
        var keep = true
        var lines: [Substring] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            switch line.trimmingCharacters(in: .whitespaces) {
            case "@nur direkt": keep = !Distribution.isAppStore
            case "@nur store": keep = Distribution.isAppStore
            case "@ende": keep = true
            default: if keep { lines.append(line) }
            }
        }
        return lines.joined(separator: "\n")
    }

    nonisolated static func parse(_ text: String, id: String) -> HelpTopic {
        var title = id
        var symbol = "doc.text"
        var section = ""
        var keywords: [String] = []
        var blocks: [HelpBlock] = []
        var paragraph: [String] = []
        var list: [String] = []
        var listNumbered = false
        var note: [String] = []
        var table: [[String]] = []

        func flush() {
            if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: " "))); paragraph = [] }
            if !list.isEmpty { blocks.append(listNumbered ? .numbered(list) : .bullets(list)); list = [] }
            if !note.isEmpty { blocks.append(.note(note.joined(separator: " "))); note = [] }
            if !table.isEmpty { blocks.append(.table(table)); table = [] }
        }

        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { flush(); continue }
            if line.hasPrefix("<!--") { continue }
            if line.hasPrefix("@symbol:") { symbol = value(line); continue }
            if line.hasPrefix("@section:") { section = value(line); continue }
            if line.hasPrefix("@keywords:") {
                keywords = value(line).split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                continue
            }
            if line == "@generated shortcuts" { flush(); blocks.append(.shortcutList); continue }
            if line.hasPrefix("# ") { flush(); title = String(line.dropFirst(2)); continue }
            if line.hasPrefix("### ") { flush(); blocks.append(.heading(level: 3, text: String(line.dropFirst(4)))); continue }
            if line.hasPrefix("## ") { flush(); blocks.append(.heading(level: 2, text: String(line.dropFirst(3)))); continue }
            if line.hasPrefix("|") {
                if table.isEmpty { flush() }
                var cells = line.split(separator: "|", omittingEmptySubsequences: false)
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                if cells.first == "" { cells.removeFirst() }
                if cells.last == "" { cells.removeLast() }
                // Trennzeile |---|---| überspringen
                if cells.allSatisfy({ !$0.isEmpty && $0.allSatisfy { "-: ".contains($0) } }) { continue }
                table.append(cells)
                continue
            }
            if line.hasPrefix("> ") || line == ">" {
                if note.isEmpty { flush() }
                note.append(String(line.dropFirst(min(2, line.count))))
                continue
            }
            if line.hasPrefix("- ") || line.hasPrefix("* ") {
                if list.isEmpty || listNumbered { flush() }
                listNumbered = false
                list.append(String(line.dropFirst(2)))
                continue
            }
            if let match = line.firstMatch(of: #/^\d+\.\s+/#) {
                if list.isEmpty || !listNumbered { flush() }
                listNumbered = true
                list.append(String(line[match.range.upperBound...]))
                continue
            }
            // Fortsetzungszeile einer Liste/eines Hinweises oder normaler Absatz
            if !list.isEmpty, raw.hasPrefix("  ") {
                list[list.count - 1] += " " + line
            } else {
                if !list.isEmpty || !note.isEmpty || !table.isEmpty { flush() }
                paragraph.append(line)
            }
        }
        flush()
        return HelpTopic(id: id, title: title, symbol: symbol, section: section, keywords: keywords, blocks: blocks)
    }

    nonisolated private static func value(_ line: String) -> String {
        guard let colon = line.firstIndex(of: ":") else { return "" }
        return line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
    }

    // MARK: Tastenkürzel

    /// Ersetzt `{{key:aktion}}` durch das aktuell eingestellte Kürzel (als Code formatiert).
    /// Hat der Befehl keins, steht dort sein Name – sonst fehlte dem Satz das Wichtigste.
    static func expandShortcuts(_ text: String, settings: AppSettings) -> String {
        guard text.contains("{{key:") else { return text }
        return text.replacing(#/\{\{key:([A-Za-z]+)\}\}/#) { match in
            guard let action = ShortcutAction(rawValue: String(match.1)) else { return String(match.0) }
            if let shortcut = settings.shortcut(for: action) { return "`\(shortcut.display)`" }
            return "**\(action.title)**"
        }
    }

    /// Gruppen für die Kürzel-Übersicht (Reihenfolge wie in den Menüs)
    static let shortcutGroups: [(title: LocalizedStringResource, actions: [ShortcutAction])] = [
        ("Hilfe", [.help, .feedback, .problemReport, .website, .blog, .forum, .license, .checkForUpdates]),
        ("Neu und Ablage", [.newTab, .newFolder, .newFile, .manageTemplates, .saveAsTemplate, .duplicate, .makeAlias, .getInfo]),
        ("Bearbeiten und Auswahl", [.undo, .copyFiles, .pasteFiles, .moveFilesHere, .selectAll, .deselectAll, .selectPattern,
                                    .deselectPattern, .invertSelection, .selectSameExtension, .restoreSelection, .copyPath, .copyNames]),
        ("Dateiaktionen", [.copy, .move, .rename, .renameInEditor, .changeAttributes, .splitFile, .joinFiles,
                           .quickLook, .systemQuickLook, .packageContents, .viewer, .checksums]),
        ("Papierkorb", [.trash, .deleteImmediately, .putBack, .emptyTrash, .showTrash]),
        ("Archive", [.compress, .packArchive, .listArchive, .extractHere, .extractToOther]),
        ("Suchen", [.search, .newSmartFolder, .saveSearch, .recents]),
        ("Gehe zu", [.goToFolder, .connectServer, .connectRemote, .back, .forward, .up, .favoritesMenu, .addFavorite]),
        ("Zwei Fenster und Tabs", [.switchPane, .nextTab, .previousTab, .syncPanes, .syncBrowsing, .swapPanes,
                                   .saveWorkspace, .manageWorkspaces]),
        ("Vergleichen und Aufräumen", [.compareFolders, .markDifferences, .compareFiles, .findDuplicates, .sizeBrowser, .actionLog]),
        ("Ansicht", [.viewList, .viewBrief, .viewIcons, .viewColumns, .viewGallery, .viewTree, .toggleSidebar, .toggleInspector,
                     .togglePanePreview, .toggleHidden, .foldersFirst, .hideGitIgnored, .quickFilter, .branchView, .showOnlySelected, .reload]),
        ("Leisten und Ablagen", [.toggleButtonBar, .toggleDropStack, .toggleDropShelf, .addToDropStack, .commandLine]),
        ("Weitere", [.reveal, .terminal]),
    ]

    struct ShortcutGroup: Identifiable {
        let title: String
        let actions: [ShortcutAction]
        var id: String { title }
    }

    /// Alle Befehle, auch solche, die (noch) keiner Gruppe zugeordnet sind
    static var groupedShortcutActions: [ShortcutGroup] {
        var groups = shortcutGroups.map { group in
            // Store-Version: Befehlszeile, Lizenz und Updates ausblenden
            ShortcutGroup(title: String(localized: group.title),
                          actions: group.actions.filter(\.isAvailable))
        }
        let listed = Set(shortcutGroups.flatMap { $0.actions })
        let rest = ShortcutAction.available.filter { !listed.contains($0) }
        if !rest.isEmpty { groups.append(ShortcutGroup(title: String(localized: "Sonstige"), actions: rest)) }
        return groups
    }
}
