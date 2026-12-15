import AppKit
import SwiftUI

/// Hilfe → „Problembericht erstellen …“: sammelt System- und App-Angaben, Einstellungen (ohne Lizenz,
/// Passwörter, Pfade), die letzten Einträge aus Protokoll und Kopier-Protokoll, Such- und Layout-Diagnose
/// und Absturzberichte der letzten 14 Tage. Der Benutzer sieht vorher alles und entscheidet, ob er den
/// Bericht per Mail schickt (neue Mail mit ZIP-Anhang). Die App sendet nie selbst etwas.
@MainActor
enum ProblemReport {
    static let actionLogLimit = 200
    static let crashDays = 14

    struct Built {
        var text: String
        /// Absturzberichte: Dateiname → anonymisierter Inhalt
        var crashes: [(name: String, text: String)]
    }

    // MARK: Sammeln

    static func build(description: String, plainNames: Bool, includeCrashes: Bool) -> Built {
        var sections: [(String, String)] = []
        let note = description.trimmingCharacters(in: .whitespacesAndNewlines)
        sections.append((String(localized: "Beschreibung"), note.isEmpty ? String(localized: "(keine Angabe)") : note))
        sections.append((String(localized: "System"), Feedback.systemInfo + "\n" + String(localized: "Erstellt: \(Date().formatted(date: .numeric, time: .standard))")))
        sections.append((String(localized: "Einstellungen"), settingsSummary()))
        sections.append((String(localized: "Protokoll (letzte \(actionLogLimit) Einträge)"), actionLogText()))
        sections.append((String(localized: "Kopier-Protokoll"), TransferLog.shared.report))
        if let browser = BrowserState.current {
            sections.append((String(localized: "Such-Diagnose"), browser.searchDiagnosticReport()))
        }
        sections.append((String(localized: "Layout-Diagnose"), MainSplitViewController.diagnosticReport()))

        let crashFiles = includeCrashes ? crashReports() : []
        var crashList = crashFiles.map { "- \($0.lastPathComponent)" }.joined(separator: "\n")
        if crashList.isEmpty {
            crashList = includeCrashes ? String(localized: "(keine in den letzten \(crashDays) Tagen)") : String(localized: "(nicht beigefügt)")
        }
        sections.append((String(localized: "Absturzberichte"), crashList))

        let raw = sections.map { "=== \($0.0) ===\n\($0.1)" }.joined(separator: "\n\n") + "\n"
        var anonymizer = Anonymizer(plainNames: plainNames)
        let crashTexts = crashFiles.compactMap { url -> (String, String)? in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return (url.lastPathComponent, String(decoding: data, as: UTF8.self))
        }
        // Namen aus allen Texten sammeln, damit derselbe Name überall denselben Platzhalter bekommt
        anonymizer.collect(from: raw)
        let text = anonymizer.apply(to: raw)
        let crashes = crashTexts.map { (name: anonymizer.apply(to: $0.0), text: anonymizer.apply(to: $0.1)) }
        return Built(text: text, crashes: crashes)
    }

    /// Einfache Einstellungen (Schalter, Zahlen, kurze Texte ohne Pfad). Alles andere nur mit Schlüsselnamen –
    /// Lizenz, Passwörter, Server, Verläufe, Favoriten und Pfade bleiben draußen.
    static func settingsSummary() -> String {
        guard let id = Bundle.main.bundleIdentifier,
              let domain = UserDefaults.standard.persistentDomain(forName: id) else { return "–" }
        let secret = ["license", "password", "passwort", "token", "key", "remote", "history", "verlauf", "favorite", "recent", "session", "workspace", "dropstack", "trash", "commandhistory", "toolbuttons", "smartfolder", "templates"]
        var lines: [String] = []
        var omitted: [String] = []
        for key in domain.keys.sorted() {
            let lower = key.lowercased()
            if key.hasPrefix("NS") || key.hasPrefix("SU") || key.hasPrefix("Apple") && key != "AppleLanguages" {
                continue
            }
            if secret.contains(where: { lower.contains($0) }) { omitted.append(key); continue }
            switch domain[key] {
            case let value as Bool: lines.append("\(key): \(value)")
            case let value as NSNumber: lines.append("\(key): \(value)")
            case let value as String where value.count <= 60 && !value.contains("/"): lines.append("\(key): \(value)")
            case let value as [String] where key == "AppleLanguages": lines.append("\(key): \(value.joined(separator: ", "))")
            default: omitted.append(key)
            }
        }
        if !omitted.isEmpty {
            lines.append(String(localized: "Ausgelassen (Inhalt nicht im Bericht): \(omitted.joined(separator: ", "))"))
        }
        return lines.joined(separator: "\n")
    }

    static func actionLogText() -> String {
        let entries = ActionLog.shared.entries.suffix(actionLogLimit)
        guard !entries.isEmpty else { return String(localized: "(leer)") }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return entries.map { entry in
            var line = "\(formatter.string(from: entry.date))  \(entry.isError ? "[Fehler] " : "")\(entry.title)"
            for detail in entry.details.prefix(20) { line += "\n    \(detail)" }
            if entry.details.count > 20 { line += "\n    … (\(entry.details.count - 20) weitere)" }
            return line
        }.joined(separator: "\n")
    }

    /// Absturz- und Hängeberichte von TwinPanes der letzten Tage (in der Sandbox nicht lesbar → leer)
    static func crashReports() -> [URL] {
        let folder = UserHome.url.appending(path: "Library/Logs/DiagnosticReports")
        guard let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey]) else { return [] }
        let limit = Date().addingTimeInterval(-Double(crashDays) * 86_400)
        return files.filter { url in
            let name = url.lastPathComponent
            guard name.hasPrefix("FinderErsatz") || name.hasPrefix("TwinPanes") else { return false }
            let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return date >= limit
        }
        .sorted { $0.lastPathComponent > $1.lastPathComponent }
        .prefix(10)
        .map { $0 }
    }

    // MARK: Ausgeben

    /// Legt `Problembericht.txt` und die Absturzberichte in einen Ordner und packt ihn als ZIP.
    static func makeZip(_ built: Built) throws -> URL {
        let fm = FileManager.default
        let stamp = Date().formatted(.iso8601.year().month().day().dateSeparator(.dash).time(includingFractionalSeconds: false).timeSeparator(.omitted))
            .replacingOccurrences(of: "T", with: "-")
        let base = fm.temporaryDirectory.appending(path: "TwinPanes-Problembericht-\(UUID().uuidString.prefix(8))")
        let folder = base.appending(path: "TwinPanes-Problembericht-\(stamp)")
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        try built.text.write(to: folder.appending(path: "Problembericht.txt"), atomically: true, encoding: .utf8)
        if !built.crashes.isEmpty {
            let crashFolder = folder.appending(path: "Absturzberichte")
            try fm.createDirectory(at: crashFolder, withIntermediateDirectories: true)
            for crash in built.crashes {
                try crash.text.write(to: crashFolder.appending(path: crash.name), atomically: true, encoding: .utf8)
            }
        }
        let zip = base.appending(path: folder.lastPathComponent + ".zip")
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/ditto")
        process.arguments = ["-c", "-k", "--keepParent", folder.path, zip.path]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0, fm.fileExists(atPath: zip.path) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return zip
    }
}

// MARK: Anonymisieren

/// Ersetzt Benutzerordner und -namen und – ohne „Dateinamen im Klartext“ – Datei- und Ordnernamen aus Pfaden
/// durch Platzhalter (`Name-3.pdf`). Endungen und Ordnerstruktur bleiben erkennbar; derselbe Name bekommt
/// überall denselben Platzhalter, auch wo er außerhalb eines Pfads vorkommt (z. B. „Umbenannt: …“).
struct Anonymizer {
    let plainNames: Bool
    private(set) var map: [String: String] = [:]
    private var counter = 0

    init(plainNames: Bool) { self.plainNames = plainNames }

    /// Bekannte System- und Programmordner bleiben im Klartext
    static let keep: Set<String> = [
        "Users", "Volumes", "Library", "Applications", "System", "private", "tmp", "var", "usr", "bin", "sbin", "opt", "etc",
        "homebrew", "local", "Desktop", "Documents", "Downloads", "Movies", "Music", "Pictures", "Public", "Shared",
        "Application Support", "Caches", "Logs", "Mobile Documents", "CloudStorage", "Containers", "Group Containers",
        ".Trash", ".Trashes", "Trash", "Preferences", "TwinPanes", "TwinPanes.app", "Contents", "MacOS", "Resources",
        "Frameworks", "FinderErsatz", "DiagnosticReports", "folders", "com~apple~CloudDocs", "Developer", "Xcode.app",
        "Aktionen.jsonl", "Vorlagen", "~", "<Benutzer>",
    ]

    static let pathPattern = try! NSRegularExpression(
        pattern: #"(?:~|/(?:Users|Volumes|private|tmp|var|Applications|Library|System|opt))(?:/[^/\n\t"“”→<>]+)+"#)

    private static let homePath = UserHome.path
    private static let userName = NSUserName()

    /// Benutzerordner → `~`, Benutzername → `<Benutzer>`
    static func base(_ text: String) -> String {
        var result = text.replacingOccurrences(of: homePath, with: "~")
        if userName.count >= 3 {
            result = result.replacingOccurrences(of: userName, with: "<Benutzer>")
        }
        return result
    }

    mutating func collect(from text: String) {
        guard !plainNames else { return }
        let text = Self.base(text)
        let range = NSRange(text.startIndex..., in: text)
        for match in Self.pathPattern.matches(in: text, range: range) {
            guard let r = Range(match.range, in: text) else { continue }
            // Pfad endet vor „ [“ (Größe/Datum im Kopier-Protokoll) und vor „: “ (Meldungstext)
            var path = String(text[r])
            for stop in [" [", ": "] {
                if let cut = path.range(of: stop) { path = String(path[..<cut.lowerBound]) }
            }
            path = path.trimmingCharacters(in: CharacterSet(charactersIn: " .,:;)"))
            for component in path.split(separator: "/").map(String.init) {
                let name = component.trimmingCharacters(in: .whitespaces)
                guard name.count >= 2, !Self.keep.contains(name), map[name] == nil else { continue }
                counter += 1
                let ext = (name as NSString).pathExtension
                let usesExt = !ext.isEmpty && ext.count <= 6 && !ext.contains(" ")
                map[name] = usesExt ? "Name-\(counter).\(ext)" : "Name-\(counter)"
            }
        }
    }

    func apply(to text: String) -> String {
        var result = Self.base(text)
        guard !plainNames, !map.isEmpty else { return result }
        // Längere Namen zuerst, nur ganze Wörter (nicht „main“ in „domain“)
        for name in map.keys.sorted(by: { $0.count > $1.count }) where name.count >= 3 {
            let pattern = #"(?<![\p{L}\p{N}_])"# + NSRegularExpression.escapedPattern(for: name) + #"(?![\p{L}\p{N}_])"#
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            result = regex.stringByReplacingMatches(in: result, range: NSRange(result.startIndex..., in: result),
                                                    withTemplate: NSRegularExpression.escapedTemplate(for: map[name]!))
        }
        return result
    }
}

// MARK: Fenster

@MainActor
final class ProblemReportWindowController {
    static let shared = ProblemReportWindowController()
    private var window: NSWindow?

    func show() {
        if window == nil {
            let hosting = NSHostingController(rootView: ProblemReportView { [weak self] in self?.window?.close() })
            let window = NSWindow(contentViewController: hosting)
            window.styleMask = [.titled, .closable, .resizable]
            window.title = String(localized: "Problembericht")
            window.setContentSize(NSSize(width: 720, height: 640))
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}

struct ProblemReportView: View {
    var close: () -> Void
    @State private var description = ""
    @State private var plainNames = false
    @State private var includeCrashes = true
    @State private var built = ProblemReport.Built(text: "", crashes: [])
    @State private var crashCount = 0
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Der Bericht hilft, ein Problem nachzuvollziehen. Du siehst unten genau, was er enthält. „Per Mail senden“ öffnet eine neue Mail mit dem Bericht als ZIP-Anhang – abschicken musst du sie selbst.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("Was hast du gerade gemacht, was ist passiert?")
                .font(.headline)
            TextEditor(text: $description)
                .font(.body)
                .frame(height: 80)
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.secondary.opacity(0.3)))

            HStack(spacing: 20) {
                Toggle("Dateinamen im Klartext", isOn: $plainNames)
                    .help("Sonst werden Datei- und Ordnernamen durch Platzhalter wie „Name-3.pdf“ ersetzt. Den Benutzernamen ersetzt TwinPanes immer.")
                Toggle(crashCount == 0 ? String(localized: "Absturzberichte beifügen (keine gefunden)") : String(localized: "Absturzberichte beifügen (\(crashCount))"), isOn: $includeCrashes)
                    .disabled(crashCount == 0)
            }

            Text("Inhalt")
                .font(.headline)
            ScrollView {
                Text(verbatim: built.text)
                    .font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
            }
            .background(Color(nsColor: .textBackgroundColor))
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.secondary.opacity(0.3)))

            if let error {
                Text(verbatim: error).foregroundStyle(.red).font(.callout)
            }

            HStack(spacing: 6) {
                Text("Empfänger:").foregroundStyle(.secondary)
                Text(verbatim: Beta.feedbackAddress).textSelection(.enabled)
                Button("Adresse kopieren") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(Beta.feedbackAddress, forType: .string)
                }
                .buttonStyle(.link)
            }
            .font(.callout)

            HStack {
                Button("Abbrechen", action: close)
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Per Mail senden", action: mail)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(minWidth: 600, minHeight: 520)
        .onAppear {
            crashCount = ProblemReport.crashReports().count
        }
        .onChange(of: plainNames) { rebuild() }
        .onChange(of: includeCrashes) { rebuild() }
        // Beim Tippen erst nach einer kurzen Pause neu zusammenstellen (Anonymisieren kostet etwas)
        .task(id: description) {
            try? await Task.sleep(for: .milliseconds(built.text.isEmpty ? 0 : 400))
            if !Task.isCancelled { rebuild() }
        }
    }

    private func rebuild() {
        built = ProblemReport.build(description: description, plainNames: plainNames, includeCrashes: includeCrashes && crashCount > 0)
    }

    private func mail() {
        do {
            let zip = try ProblemReport.makeZip(built)
            let subject = String(localized: "Problembericht zu TwinPanes \(Beta.displayVersion)")
            if let service = NSSharingService(named: .composeEmail), service.canPerform(withItems: [zip]) {
                service.recipients = [Beta.feedbackAddress]
                service.subject = subject
                service.perform(withItems: [String(localized: "Problembericht im Anhang."), zip])
                close()
                return
            }
            // Kein Mailprogramm, das Anhänge annimmt: ZIP im Finder zeigen, Adresse nennen
            NSWorkspace.shared.activateFileViewerSelecting([zip])
            error = String(localized: "Kein Mailprogramm gefunden. Die ZIP-Datei ist im Finder markiert – bitte an \(Beta.feedbackAddress) schicken.")
        } catch {
            self.error = String(localized: "Der Bericht ließ sich nicht erstellen: \(error.localizedDescription)")
        }
    }
}
