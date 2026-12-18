import Foundation
import Observation

/// Regex-Einstellungen einer Umbenennung, ohne Dateinamen.
struct RegexRenameRule: Codable, Hashable {
    var pattern: String
    var replacement: String
    var caseSensitive: Bool
    var keepExtension: Bool

    /// Kurzform fürs Menü: „Muster → Ersetzung“
    var summary: String {
        let target = replacement.isEmpty ? String(localized: "(leer)") : replacement
        return Self.shortened(pattern) + " → " + Self.shortened(target)
    }

    private static func shortened(_ text: String) -> String {
        text.count > 45 ? text.prefix(44) + "…" : text
    }
}

/// Eigene, benannte Vorlage fürs Umbenennen mit Regex.
struct RegexRenameTemplate: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var rule: RegexRenameRule
}

/// Eigene Vorlagen und zuletzt benutzte Muster, gespeichert in den UserDefaults.
/// Beide Schlüssel stehen im Problembericht nur mit Namen (Muster können Teile von Dateinamen enthalten).
@MainActor
@Observable
final class RegexRenameStore {
    static let shared = RegexRenameStore()
    static let historyLimit = 15

    private(set) var templates: [RegexRenameTemplate]
    private(set) var history: [RegexRenameRule]

    private let defaults: UserDefaults
    private static let templatesKey = "regexRename.templates"
    private static let historyKey = "regexRename.history"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        func load<T: Decodable>(_ key: String) -> [T] {
            defaults.data(forKey: key).flatMap { try? JSONDecoder().decode([T].self, from: $0) } ?? []
        }
        templates = load(Self.templatesKey)
        history = load(Self.historyKey)
    }

    /// Benutzte Regel an den Anfang des Verlaufs stellen, ohne Doppelte.
    func remember(_ rule: RegexRenameRule) {
        guard !rule.pattern.isEmpty else { return }
        history = Array(([rule] + history.filter { $0 != rule }).prefix(Self.historyLimit))
        save(history, Self.historyKey)
    }

    func clearHistory() {
        history = []
        defaults.removeObject(forKey: Self.historyKey)
    }

    func addTemplate(name: String, rule: RegexRenameRule) {
        guard let name = cleaned(name) else { return }
        templates.append(RegexRenameTemplate(name: unique(name, except: nil), rule: rule))
        save(templates, Self.templatesKey)
    }

    func renameTemplate(_ id: RegexRenameTemplate.ID, to name: String) {
        guard let name = cleaned(name), let index = templates.firstIndex(where: { $0.id == id }) else { return }
        templates[index].name = unique(name, except: id)
        save(templates, Self.templatesKey)
    }

    func removeTemplate(_ id: RegexRenameTemplate.ID) {
        templates.removeAll { $0.id == id }
        save(templates, Self.templatesKey)
    }

    private func cleaned(_ name: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Gleicher Name wird zu „Name 2“, damit keine Vorlage unbemerkt verschwindet.
    private func unique(_ name: String, except id: RegexRenameTemplate.ID?) -> String {
        let taken = Set(templates.filter { $0.id != id }.map(\.name))
        var result = name
        var number = 2
        while taken.contains(result) {
            result = "\(name) \(number)"
            number += 1
        }
        return result
    }

    private func save<T: Encodable>(_ value: [T], _ key: String) {
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }
}
