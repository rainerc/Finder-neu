import SwiftUI
import AppKit

/// Datum für Dateinamen (Umbenennen): Quelle und Format. Doppelpunkte sind in Dateinamen nicht erlaubt.
enum DateStamp {
    enum Source: String, CaseIterable, Identifiable {
        case today, modified, created
        var id: String { rawValue }
        var title: String {
            switch self {
            case .today: String(localized: "Heute")
            case .modified: String(localized: "Änderungsdatum")
            case .created: String(localized: "Erstellungsdatum")
            }
        }
        func date(for item: FileItem) -> Date {
            switch self {
            case .today: Date()
            case .modified: item.modified
            case .created: item.created
            }
        }
    }

    enum Format: String, CaseIterable, Identifiable {
        case isoDate = "yyyy-MM-dd"
        case compact = "yyyyMMdd"
        case german = "dd.MM.yyyy"
        case isoDateTime = "yyyy-MM-dd HH-mm"
        case yearMonth = "yyyy-MM"
        case year = "yyyy"
        var id: String { rawValue }

        func string(from date: Date) -> String {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = rawValue
            return formatter.string(from: date)
        }

        /// Beispiel fürs Menü, z. B. „2026-11-27“
        var example: String { string(from: Date()) }
    }
}

/// Einfaches Umbenennen (F2) mit „Datum einfügen“. Ersetzt den früheren Alert, weil ein Alert keine Menüs kann.
struct RenameSheet: View {
    @Environment(BrowserState.self) private var browser
    @Environment(\.dismiss) private var dismiss
    let item: FileItem

    /// Zuletzt bekannte Markierung im Namensfeld (Zeichen-Abstände; nur ab macOS 15 laufend aktualisiert)
    @State private var currentSelection: Range<Int>?
    /// Markierung, die das Namensfeld setzen soll
    @State private var selectionRequest: NameFieldSelection?
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var browser = browser
        VStack(alignment: .leading, spacing: 12) {
            Text("„\(item.name)“ umbenennen").font(.headline)
            NameField(text: $browser.renameText, current: $currentSelection, request: selectionRequest, focused: $focused)
                .textFieldStyle(.roundedBorder)
                .frame(minWidth: 380)
                .onSubmit(commit)
            HStack {
                Menu {
                    ForEach(DateStamp.Source.allCases) { source in
                        Section(source.title) {
                            ForEach(DateStamp.Format.allCases) { format in
                                Button(format.string(from: source.date(for: item))) {
                                    insert(format.string(from: source.date(for: item)))
                                }
                            }
                        }
                    }
                } label: {
                    Label("Datum einfügen", systemImage: "calendar.badge.plus")
                }
                .fixedSize()
                .help("Fügt das Datum an der Schreibmarke ein (ohne Schreibmarke vor dem Namen)")
                Spacer()
            }
            HStack {
                Button("Erweitert (Regex, Nummerieren, Datum) …") {
                    dismiss()
                    // Erst nach dem Schließen dieses Sheets das nächste zeigen
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(350))
                        browser.beginBatchRename()
                    }
                }
                Spacer()
                Button("Abbrechen", role: .cancel) {
                    browser.cancelRename()
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button("Umbenennen", action: commit)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .onAppear {
            focused = true
            // Wie im Finder: nur den Namen ohne Endung markieren
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(80))
                let text = browser.renameText
                selectionRequest = NameFieldSelection(range: 0..<text.distance(from: text.startIndex, to: stemEnd(of: text)))
            }
        }
    }

    private func commit() {
        browser.commitRename()
        dismiss()
    }

    /// Ende des Namens vor der Endung (bei Ordnern das Ende)
    private func stemEnd(of text: String) -> String.Index {
        guard !item.isBrowsableFolder, let dot = text.lastIndex(of: "."), dot != text.startIndex else { return text.endIndex }
        return dot
    }

    /// Text an der Schreibmarke einfügen (ersetzt eine Markierung); Leerzeichen zu Nachbarn ergänzen.
    private func insert(_ stamp: String) {
        var text = browser.renameText
        var lower = 0
        var upper = 0
        let selected: Range<Int>?
        if #available(macOS 15, *) {
            selected = currentSelection
        } else {
            selected = NameField.fieldEditorSelection()
        }
        if let selected, selected.lowerBound >= 0, selected.upperBound <= text.count {
            lower = selected.lowerBound
            upper = selected.upperBound
            // Ganzer Name ohne Endung markiert (Startzustand): nicht ersetzen, sondern davor einfügen
            if lower == 0, upper == text.distance(from: text.startIndex, to: stemEnd(of: text)), upper > 0 { upper = 0 }
        }
        let start = text.index(text.startIndex, offsetBy: lower)
        let end = text.index(text.startIndex, offsetBy: upper)
        let separators: Set<Character> = [" ", "-", "_", "."]
        var piece = stamp
        if start > text.startIndex, !separators.contains(text[text.index(before: start)]) { piece = " " + piece }
        if end < text.endIndex, !separators.contains(text[end]) { piece += " " }
        text.replaceSubrange(start..<end, with: piece)
        browser.renameText = text
        let caret = lower + piece.count
        selectionRequest = NameFieldSelection(range: caret..<caret)
    }
}

/// Gewünschte Markierung im Namensfeld (Zeichen-Abstände). Die `id` sorgt dafür, dass auch eine gleiche
/// Markierung erneut gesetzt wird.
struct NameFieldSelection: Equatable {
    var range: Range<Int>
    var id = UUID()
}

/// Namensfeld mit steuerbarer Markierung. Ab macOS 15 über `TextSelection`, unter macOS 14 direkt über den
/// Feld-Editor (NSTextView) des Fensters – `TextSelection` gibt es dort noch nicht.
private struct NameField: View {
    @Binding var text: String
    @Binding var current: Range<Int>?
    let request: NameFieldSelection?
    var focused: FocusState<Bool>.Binding

    var body: some View {
        if #available(macOS 15, *) {
            SelectionNameField(text: $text, current: $current, request: request, focused: focused)
        } else {
            TextField("Neuer Name", text: $text)
                .focused(focused)
                .onChange(of: request) { _, new in
                    guard let new else { return }
                    // Kurz warten, bis SwiftUI den neuen Text ins Feld übernommen hat
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(30))
                        Self.setFieldEditorSelection(new.range)
                    }
                }
        }
    }

    /// Feld-Editor des Schlüsselfensters (bei einem Sheet dessen Fenster), wenn ein Textfeld den Fokus hat
    private static var fieldEditor: NSTextView? {
        NSApp.keyWindow?.firstResponder as? NSTextView
    }

    /// Aktuelle Markierung im Feld-Editor als Zeichen-Abstände
    static func fieldEditorSelection() -> Range<Int>? {
        guard let editor = fieldEditor else { return nil }
        let string = editor.string
        guard let range = Range(editor.selectedRange(), in: string) else { return nil }
        return string.distance(from: string.startIndex, to: range.lowerBound)
            ..< string.distance(from: string.startIndex, to: range.upperBound)
    }

    static func setFieldEditorSelection(_ offsets: Range<Int>) {
        guard let editor = fieldEditor else { return }
        let string = editor.string
        let count = string.count
        let lower = string.index(string.startIndex, offsetBy: min(max(offsets.lowerBound, 0), count))
        let upper = string.index(string.startIndex, offsetBy: min(max(offsets.upperBound, 0), count))
        editor.setSelectedRange(NSRange(lower..<max(lower, upper), in: string))
    }
}

@available(macOS 15, *)
private struct SelectionNameField: View {
    @Binding var text: String
    @Binding var current: Range<Int>?
    let request: NameFieldSelection?
    var focused: FocusState<Bool>.Binding
    @State private var selection: TextSelection?

    var body: some View {
        TextField("Neuer Name", text: $text, selection: $selection)
            .focused(focused)
            .onChange(of: offsets(of: selection)) { _, new in current = new }
            .onChange(of: request) { _, new in
                guard let new else { return }
                let count = text.count
                let lower = text.index(text.startIndex, offsetBy: min(max(new.range.lowerBound, 0), count))
                let upper = text.index(text.startIndex, offsetBy: min(max(new.range.upperBound, 0), count))
                selection = lower < upper ? TextSelection(range: lower..<upper) : TextSelection(insertionPoint: lower)
            }
    }

    private func offsets(of selection: TextSelection?) -> Range<Int>? {
        guard let selection, case let .selection(range) = selection.indices,
              range.lowerBound >= text.startIndex, range.upperBound <= text.endIndex else { return nil }
        return text.distance(from: text.startIndex, to: range.lowerBound)
            ..< text.distance(from: text.startIndex, to: range.upperBound)
    }
}
