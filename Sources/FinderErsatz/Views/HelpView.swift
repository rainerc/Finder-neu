import SwiftUI
import AppKit

/// Das Hilfefenster (Hilfe → TwinFolders-Hilfe, ⌘?): Themen links, durchsuchbar, Inhalt rechts.
struct HelpView: View {
    @Environment(AppSettings.self) private var settings
    @State private var help = HelpCenter.shared

    private var searchWords: [String] { HelpCenter.searchWords(help.searchText) }

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 200, ideal: 250, max: 340)
        } detail: {
            detail
        }
        .searchable(text: $help.searchText, placement: .sidebar, prompt: Text("Hilfe durchsuchen"))
        .onChange(of: help.searchText) {
            // Beim Suchen das beste Thema zeigen, solange das aktuelle nicht passt
            let hits = help.searchHits
            if let first = hits.first, !hits.contains(where: { $0.topic.id == help.selectedID }) {
                help.selectedID = first.topic.id
            }
        }
        .environment(\.openURL, OpenURLAction { url in
            help.handle(url) ? .handled : .systemAction
        })
        .background(HelpWindowAccessor())
        .frame(minWidth: 680, minHeight: 420)
    }

    // MARK: Seitenleiste

    private var sidebar: some View {
        List(selection: $help.selectedID) {
            if searchWords.isEmpty {
                ForEach(help.sections) { section in
                    Section(section.title) {
                        ForEach(section.topics) { topic in
                            Label(topic.title, systemImage: topic.symbol)
                                .tag(topic.id as String?)
                        }
                    }
                }
            } else {
                let hits = help.searchHits
                if hits.isEmpty {
                    Text("Keine Treffer")
                        .foregroundStyle(.secondary)
                } else {
                    Section("Treffer") {
                        ForEach(hits) { hit in
                            VStack(alignment: .leading, spacing: 2) {
                                Label(hit.topic.title, systemImage: hit.topic.symbol)
                                Text(verbatim: hit.snippet)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                                    .padding(.leading, 26)
                            }
                            .tag(hit.topic.id as String?)
                        }
                    }
                }
            }
        }
        .listStyle(.sidebar)
    }

    // MARK: Inhalt

    @ViewBuilder
    private var detail: some View {
        if let topic = help.selectedTopic {
            ScrollView {
                HelpTopicContent(topic: topic, highlight: searchWords)
                    .padding(.horizontal, 32)
                    .padding(.vertical, 24)
                    .frame(maxWidth: 780, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(topic.id)   // neues Thema → wieder oben anfangen
            .navigationTitle(topic.title)
            .toolbar {
                ToolbarItemGroup(placement: .navigation) {
                    Button("Zurück", systemImage: "chevron.left") { help.goBack() }
                        .disabled(help.backStack.isEmpty)
                    Button("Vorwärts", systemImage: "chevron.right") { help.goForward() }
                        .disabled(help.forwardStack.isEmpty)
                }
            }
        } else {
            ContentUnavailableView("Thema auswählen", systemImage: "questionmark.circle")
        }
    }
}

/// Ein Thema: Titel und Bausteine.
private struct HelpTopicContent: View {
    @Environment(AppSettings.self) private var settings
    let topic: HelpTopic
    let highlight: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: topic.symbol)
                    .font(.system(size: 30))
                    .foregroundStyle(.tint)
                    .frame(width: 40)
                Text(verbatim: topic.title)
                    .font(.largeTitle.bold())
            }
            .padding(.bottom, 4)
            ForEach(Array(topic.blocks.enumerated()), id: \.offset) { _, block in
                blockView(block)
            }
        }
        // Bewusst ohne .textSelection: auswählbarer Text kann Links (help:…) auf macOS schlucken
    }

    @ViewBuilder
    private func blockView(_ block: HelpBlock) -> some View {
        switch block {
        case .heading(let level, let text):
            Text(inline(text))
                .font(level == 2 ? .title2.bold() : .headline)
                .padding(.top, level == 2 ? 10 : 4)
        case .paragraph(let text):
            Text(inline(text))
                .fixedSize(horizontal: false, vertical: true)
        case .bullets(let items):
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(verbatim: "•").foregroundStyle(.secondary)
                        Text(inline(item)).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        case .numbered(let items):
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(verbatim: "\(index + 1).")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 18, alignment: .trailing)
                        Text(inline(item)).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        case .note(let text):
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: "lightbulb.fill")
                    .foregroundStyle(.orange)
                Text(inline(text))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
        case .table(let rows):
            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 7) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    GridRow {
                        ForEach(Array(row.enumerated()), id: \.offset) { column, cell in
                            Text(inline(cell))
                                .fontWeight(index == 0 ? .semibold : nil)
                                .fixedSize(horizontal: column == 0, vertical: true)
                        }
                    }
                    if index == 0 { Divider() }
                }
            }
            .padding(12)
            .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
        case .shortcutList:
            ShortcutOverview(highlight: highlight)
        }
    }

    /// Inline-Markdown mit aktuellen Tastenkürzeln und markierten Suchwörtern.
    private func inline(_ text: String) -> AttributedString {
        HelpTextStyle.attributed(text, settings: settings, highlight: highlight)
    }
}

@MainActor
enum HelpTextStyle {
    static func attributed(_ text: String, settings: AppSettings, highlight: [String]) -> AttributedString {
        let expanded = HelpCenter.expandShortcuts(text, settings: settings)
        var result = (try? AttributedString(
            markdown: expanded,
            options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(expanded)
        for word in highlight where !word.isEmpty {
            var searchStart = result.startIndex
            while searchStart < result.endIndex,
                  let range = result[searchStart...].range(of: word, options: [.caseInsensitive, .diacriticInsensitive]) {
                result[range].backgroundColor = Color.yellow.opacity(0.45)
                searchStart = range.upperBound
            }
        }
        return result
    }
}

/// Alle Befehle mit ihren aktuellen Kürzeln (auch eigene Belegungen), nach Menü-Gruppen.
private struct ShortcutOverview: View {
    @Environment(AppSettings.self) private var settings
    let highlight: [String]

    /// Bei einer Suche nur passende Befehle zeigen (Titel oder Kürzel); passt keiner, alle.
    private var groups: [HelpCenter.ShortcutGroup] {
        let all = HelpCenter.groupedShortcutActions
        guard !highlight.isEmpty else { return all }
        let filtered = all.map { group in
            HelpCenter.ShortcutGroup(title: group.title, actions: group.actions.filter { action in
                let text = HelpCenter.plain(action.title + " " + (settings.shortcut(for: action)?.display ?? ""))
                return highlight.allSatisfy { text.contains($0) }
            })
        }.filter { !$0.actions.isEmpty }
        return filtered.isEmpty ? all : filtered
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Kürzel, die du in den Einstellungen geändert hast, sind hier schon berücksichtigt.")
                    .foregroundStyle(.secondary)
                Spacer()
                SettingsLink {
                    Text("Tastenkürzel ändern …")
                }
            }
            ForEach(groups) { group in
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: group.title)
                        .font(.headline)
                    Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 5) {
                        ForEach(group.actions) { action in
                            GridRow {
                                Text(HelpTextStyle.attributed(action.title, settings: settings, highlight: highlight))
                                    .frame(minWidth: 280, alignment: .leading)
                                Text(verbatim: settings.shortcut(for: action)?.display ?? "–")
                                    .monospaced()
                                    .foregroundStyle(settings.isCustom(action) ? Color.accentColor : Color.primary)
                            }
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }
}

/// Merkt sich das NSWindow der Hilfe (damit ⌘W dort das Fenster schließt statt eines Tabs).
private struct HelpWindowAccessor: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        Task { @MainActor [weak view] in HelpCenter.shared.window = view?.window }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if HelpCenter.shared.window == nil, let window = nsView.window {
            HelpCenter.shared.window = window
        }
    }
}

/// Kleiner „?“-Knopf, der die Hilfe bei einem bestimmten Thema öffnet (für Dialoge und Einstellungen).
struct HelpButton: View {
    @Environment(\.openWindow) private var openWindow
    let topic: String

    var body: some View {
        // Der runde „?“-Knopf von macOS
        HelpLink {
            HelpCenter.shared.show(topic: topic)
            openWindow(id: HelpCenter.windowID)
        }
        .help("Hilfe zu diesem Thema")
    }
}
