import Foundation
import Security

/// Gespeicherte FTP/SFTP-Verbindung. Das Passwort liegt im Schlüsselbund, nicht hier.
struct RemoteConnection: Codable, Identifiable, Hashable, Sendable {
    enum Kind: String, Codable, CaseIterable, Sendable {
        case sftp, ftp, ftps
        var title: String {
            switch self {
            case .sftp: "SFTP (SSH)"
            case .ftp: "FTP"
            case .ftps: String(localized: "FTPS (FTP mit TLS)")
            }
        }
        var defaultPort: Int { self == .sftp ? 22 : 21 }
    }

    var id = UUID()
    var name: String
    var kind: Kind
    var host: String
    var port: Int
    var user: String
    var path: String = ""

    /// Gespeicherte Verbindungen (dieselben wie im FTP/SFTP-Fenster, UserDefaults „remoteConnections“)
    static var saved: [RemoteConnection] {
        guard let data = UserDefaults.standard.data(forKey: "remoteConnections") else { return [] }
        return (try? JSONDecoder().decode([RemoteConnection].self, from: data)) ?? []
    }

    var keychainAccount: String { "\(kind.rawValue)://\(user)@\(host):\(port)" }
    var label: String { name.isEmpty ? "\(user)@\(host)" : name }
}

struct RemoteEntry: Identifiable, Hashable, Sendable {
    var id: String { name }
    let name: String
    let isDirectory: Bool
    let isLink: Bool
    let size: Int64
    let modified: Date?
}

/// Passwörter im Schlüsselbund (generisches Passwort, Dienst „Finder-Ersatz Verbindungen“)
/// Passwörter der FTP/SFTP-Verbindungen im Schlüsselbund.
///
/// Einträge aus früheren App-Versionen (z. B. der FileZilla-Übernahme unter `com.example.FinderErsatz`) erlauben
/// den Zugriff nur der App von damals: Lesen liefert dann nichts, Löschen + Neuanlegen scheiterte bisher still,
/// und das Passwort musste bei jedem Wechsel neu eingegeben werden (rainerc/twinpanes-issues#34). Deshalb:
/// eingegebene Passwörter gelten für die laufende Sitzung auch ohne Schlüsselbund, geschrieben wird per
/// Aktualisieren (macOS kann dabei um Erlaubnis fragen), Fehler landen im Protokoll und als Rückgabewert.
@MainActor
enum KeychainStore {
    // Name aus der Zeit vor der Umbenennung in Twinfold – bleibt, damit gespeicherte Passwörter gefunden werden
    private static let service = "Finder-Ersatz Verbindungen"
    /// In dieser Sitzung eingegebene Passwörter (nur im Speicher)
    private static var session: [String: String] = [:]
    /// Konten, deren Lesefehler schon protokolliert ist (nicht bei jedem Zugriff erneut)
    private static var reportedReadFailures: Set<String> = []

    private static func base(_ account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    static func password(for account: String) -> String? {
        if let known = session[account] { return known }
        var query = base(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecSuccess, let data = result as? Data, let text = String(data: data, encoding: .utf8) {
            session[account] = text
            return text
        }
        if status != errSecItemNotFound, reportedReadFailures.insert(account).inserted {
            ActionLog.shared.add("Schlüsselbund: Passwort nicht lesbar", details: [account, message(status)], isError: true)
        }
        return nil
    }

    /// Sichert das Passwort (leer = entfernen). Rückgabe: Fehlermeldung oder nil. Für die laufende Sitzung gilt
    /// das Passwort auch dann, wenn der Schlüsselbund es nicht annimmt.
    @discardableResult
    static func setPassword(_ password: String, for account: String) -> String? {
        if password.isEmpty {
            session[account] = nil
            let status = SecItemDelete(base(account) as CFDictionary)
            return status == errSecSuccess || status == errSecItemNotFound ? nil : report("nicht entfernt", account, status)
        }
        session[account] = password
        let data = Data(password.utf8)
        var status = SecItemUpdate(base(account) as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var item = base(account)
            item[kSecValueData as String] = data
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { return report("nicht gesichert", account, status) }
        reportedReadFailures.remove(account)
        return nil
    }

    private static func report(_ what: String, _ account: String, _ status: OSStatus) -> String {
        let text = message(status)
        ActionLog.shared.add("Schlüsselbund: Passwort \(what)", details: [account, text], isError: true)
        return text
    }

    private static func message(_ status: OSStatus) -> String {
        let text = SecCopyErrorMessageString(status, nil) as String? ?? ""
        return "\(text) (\(status))"
    }
}

/// FTP/FTPS über `curl`, SFTP über `sftp` (beide bei macOS dabei). SFTP nutzt zuerst SSH-Schlüssel/Agent,
/// sonst das Passwort (über SSH_ASKPASS, nicht in der Befehlszeile sichtbar).
enum RemoteFiles {
    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    // MARK: Öffentliche Aufrufe

    static func list(_ connection: RemoteConnection, path: String, password: String?) async throws -> [RemoteEntry] {
        let output: String
        switch connection.kind {
        case .sftp:
            output = try await sftp(connection, password: password, commands: ["cd \(quote(path.isEmpty ? "." : path))", "ls -la"])
        case .ftp, .ftps:
            output = try await curl(connection, password: password, arguments: [url(connection, path, directory: true)])
        }
        return parseListing(output)
    }

    /// Aktuelles Verzeichnis nach dem Anmelden (für den Start)
    static func home(_ connection: RemoteConnection, password: String?) async throws -> String {
        guard connection.kind == .sftp else { return connection.path.isEmpty ? "/" : connection.path }
        let output = try await sftp(connection, password: password, commands: ["pwd"])
        for line in output.components(separatedBy: .newlines) {
            if let range = line.range(of: "Remote working directory: ") {
                return String(line[range.upperBound...]).trimmingCharacters(in: .whitespaces)
            }
        }
        return "/"
    }

    static func download(_ connection: RemoteConnection, password: String?, remotePath: String, isDirectory: Bool, to local: URL) async throws {
        switch connection.kind {
        case .sftp:
            _ = try await sftp(connection, password: password,
                               commands: ["get \(isDirectory ? "-r " : "")-p \(quote(remotePath)) \(quote(local.path))"])
        case .ftp, .ftps:
            if isDirectory {
                // FTP kennt kein rekursives Laden – Ordner selbst durchlaufen
                try FileManager.default.createDirectory(at: local, withIntermediateDirectories: true)
                for entry in try await list(connection, path: remotePath, password: password) where !entry.isLink {
                    try Task.checkCancellation()
                    try await download(connection, password: password, remotePath: join(remotePath, entry.name),
                                       isDirectory: entry.isDirectory, to: local.appending(path: entry.name))
                }
            } else {
                _ = try await curl(connection, password: password, arguments: ["-o", local.path, url(connection, remotePath, directory: false)])
            }
        }
    }

    static func upload(_ connection: RemoteConnection, password: String?, local: URL, toFolder remoteFolder: String) async throws {
        let isDirectory = (try? local.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
        let target = join(remoteFolder, local.lastPathComponent)
        switch connection.kind {
        case .sftp:
            _ = try await sftp(connection, password: password,
                               commands: ["put \(isDirectory ? "-r " : "")-p \(quote(local.path)) \(quote(target))"])
        case .ftp, .ftps:
            if isDirectory {
                try? await makeFolder(connection, password: password, path: target)   // gibt es ihn schon, ist das kein Fehler
                let children = try FileManager.default.contentsOfDirectory(at: local, includingPropertiesForKeys: nil)
                for child in children {
                    try Task.checkCancellation()
                    try await upload(connection, password: password, local: child, toFolder: target)
                }
            } else {
                _ = try await curl(connection, password: password,
                                   arguments: ["--ftp-create-dirs", "-T", local.path, url(connection, target, directory: false)])
            }
        }
    }

    static func makeFolder(_ connection: RemoteConnection, password: String?, path: String) async throws {
        switch connection.kind {
        case .sftp:
            _ = try await sftp(connection, password: password, commands: ["mkdir \(quote(path))"])
        case .ftp, .ftps:
            _ = try await curl(connection, password: password,
                               arguments: ["-Q", "MKD \(path)", url(connection, "/", directory: true), "-o", "/dev/null"])
        }
    }

    static func delete(_ connection: RemoteConnection, password: String?, path: String, isDirectory: Bool) async throws {
        switch connection.kind {
        case .sftp:
            _ = try await sftp(connection, password: password, commands: ["\(isDirectory ? "rmdir" : "rm") \(quote(path))"])
        case .ftp, .ftps:
            _ = try await curl(connection, password: password,
                               arguments: ["-Q", "\(isDirectory ? "RMD" : "DELE") \(path)", url(connection, "/", directory: true), "-o", "/dev/null"])
        }
    }

    /// Löscht auch nicht leere Ordner (Inhalt zuerst, weil sftp/FTP nur leere Ordner entfernen)
    static func deleteRecursively(_ connection: RemoteConnection, password: String?, path: String, isDirectory: Bool) async throws {
        if isDirectory {
            for entry in try await list(connection, path: path, password: password) {
                try Task.checkCancellation()
                try await deleteRecursively(connection, password: password, path: join(path, entry.name),
                                            isDirectory: entry.isDirectory && !entry.isLink)
            }
        }
        try await delete(connection, password: password, path: path, isDirectory: isDirectory)
    }

    static func rename(_ connection: RemoteConnection, password: String?, from oldPath: String, to newPath: String) async throws {
        switch connection.kind {
        case .sftp:
            _ = try await sftp(connection, password: password, commands: ["rename \(quote(oldPath)) \(quote(newPath))"])
        case .ftp, .ftps:
            _ = try await curl(connection, password: password,
                               arguments: ["-Q", "RNFR \(oldPath)", "-Q", "RNTO \(newPath)", url(connection, "/", directory: true), "-o", "/dev/null"])
        }
    }

    static func join(_ folder: String, _ name: String) -> String {
        folder.isEmpty || folder == "." ? name : (folder.hasSuffix("/") ? folder + name : folder + "/" + name)
    }

    static func parent(of path: String) -> String {
        guard path != "/", !path.isEmpty else { return "/" }
        let parent = (path as NSString).deletingLastPathComponent
        return parent.isEmpty ? "/" : parent
    }

    // MARK: Werkzeuge

    /// sftp im Stapelbetrieb; Fehler bei Befehlen brechen ab (sftp -b)
    private static func sftp(_ connection: RemoteConnection, password: String?, commands: [String]) async throws -> String {
        let hasPassword = password?.isEmpty == false
        // „-b“ schaltet BatchMode ein, und ssh nimmt die erste Angabe: Ohne „BatchMode=no“ davor fragt ssh nie nach dem Passwort
        var arguments = hasPassword ? ["-o", "BatchMode=no"] : []
        arguments += ["-b", "-", "-P", String(connection.port),
                      "-o", "StrictHostKeyChecking=accept-new", "-o", "ConnectTimeout=15"]
        if let knownHosts = sandboxKnownHosts() { arguments += ["-o", "UserKnownHostsFile=\"\(knownHosts.path)\""] }
        var environment = ProcessInfo.processInfo.environment
        var askpass: URL?
        if let password, hasPassword {
            if Distribution.isSandboxed, let bundled = Bundle.main.url(forResource: "sftp-askpass", withExtension: "sh") {
                // In der Sandbox stehen selbst geschriebene Dateien unter Quarantäne und starten nicht → Skript aus dem Bundle
                environment["SSH_ASKPASS"] = bundled.path
            } else {
                let script = FileManager.default.temporaryDirectory.appending(path: "fe-askpass-\(UUID().uuidString).sh")
                try "#!/bin/sh\nprintf '%s\\n' \"$FE_REMOTE_PASSWORD\"\n".write(to: script, atomically: true, encoding: .utf8)
                try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: script.path)
                environment["SSH_ASKPASS"] = script.path
                askpass = script
            }
            environment["SSH_ASKPASS_REQUIRE"] = "force"
            environment["DISPLAY"] = environment["DISPLAY"] ?? ":0"
            environment["FE_REMOTE_PASSWORD"] = password
        } else {
            arguments += ["-o", "BatchMode=yes"]
        }
        defer { if let askpass { try? FileManager.default.removeItem(at: askpass) } }
        arguments.append("\(connection.user)@\(connection.host)")
        let output = try await run("/usr/bin/sftp", arguments, input: commands.joined(separator: "\n") + "\n", environment: environment)
        // sftp wiederholt die Befehle mit „sftp> “ – herausfiltern
        return output.components(separatedBy: .newlines).filter { !$0.hasPrefix("sftp>") }.joined(separator: "\n")
    }

    /// Store-Version ohne Zugriff auf ~/.ssh (nichts oder nur einzelne Ordner freigegeben): bekannte Server im
    /// Container merken, sonst würde jeder Serverschlüssel bei jeder Verbindung ungeprüft angenommen.
    /// ssh selbst nimmt auch in der Sandbox den echten Benutzerordner (getpwuid, nicht HOME).
    private static func sandboxKnownHosts() -> URL? {
        guard Distribution.isSandboxed else { return nil }
        let fm = FileManager.default
        let ssh = UserHome.folder(".ssh")
        let file = ssh.appending(path: "known_hosts")
        if fm.isReadableFile(atPath: file.path), fm.isWritableFile(atPath: file.path) { return nil }
        if !fm.fileExists(atPath: file.path), fm.isWritableFile(atPath: ssh.path) { return nil }
        guard let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let folder = support.appending(path: "TwinPanes")
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appending(path: "known_hosts")
    }

    /// curl mit Zugangsdaten aus einer temporären .netrc (nicht in der Befehlszeile sichtbar)
    private static func curl(_ connection: RemoteConnection, password: String?, arguments: [String]) async throws -> String {
        let netrc = FileManager.default.temporaryDirectory.appending(path: "fe-netrc-\(UUID().uuidString)")
        let login = connection.user.isEmpty ? "anonymous" : connection.user
        try "machine \(connection.host) login \(login) password \(password ?? "")\n".write(to: netrc, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: netrc.path)
        defer { try? FileManager.default.removeItem(at: netrc) }
        var base = ["-s", "-S", "--connect-timeout", "15", "--netrc-file", netrc.path]
        if connection.kind == .ftps { base.append("--ssl-reqd") }
        return try await run("/usr/bin/curl", base + arguments, input: nil, environment: ProcessInfo.processInfo.environment)
    }

    private static func url(_ connection: RemoteConnection, _ path: String, directory: Bool) -> String {
        var clean = path.hasPrefix("/") ? path : "/" + path
        if directory, !clean.hasSuffix("/") { clean += "/" }
        let encoded = clean.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? clean
        return "ftp://\(connection.host):\(connection.port)\(encoded)"
    }

    /// Für sftp-Befehle in doppelte Anführungszeichen
    private static func quote(_ text: String) -> String {
        "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    private final class Collector: @unchecked Sendable {
        private let lock = NSLock()
        private var data = Data()
        func append(_ chunk: Data) { lock.withLock { data.append(chunk) } }
        var text: String { lock.withLock { String(decoding: data, as: UTF8.self) } }
    }

    private static func run(_ executable: String, _ arguments: [String], input: String?, environment: [String: String]) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            let process = Process()
            process.executableURL = URL(filePath: executable)
            process.arguments = arguments
            process.environment = environment
            let stdout = Pipe(), stderr = Pipe(), stdin = Pipe()
            process.standardOutput = stdout
            process.standardError = stderr
            process.standardInput = input == nil ? FileHandle.nullDevice : stdin
            let out = Collector(), err = Collector()
            stdout.fileHandleForReading.readabilityHandler = { out.append($0.availableData) }
            stderr.fileHandleForReading.readabilityHandler = { err.append($0.availableData) }
            try process.run()
            if let input {
                stdin.fileHandleForWriting.write(Data(input.utf8))
                try? stdin.fileHandleForWriting.close()
            }
            while process.isRunning {
                if Task.isCancelled {
                    process.terminate()
                    throw CancellationError()
                }
                try? await Task.sleep(for: .milliseconds(50))
            }
            stdout.fileHandleForReading.readabilityHandler = nil
            stderr.fileHandleForReading.readabilityHandler = nil
            out.append(stdout.fileHandleForReading.readDataToEndOfFile())
            err.append(stderr.fileHandleForReading.readDataToEndOfFile())
            guard process.terminationStatus == 0 else {
                let message = err.text.trimmingCharacters(in: .whitespacesAndNewlines)
                throw Failure(message: message.isEmpty ? String(localized: "Verbindung fehlgeschlagen (Code \(Int(process.terminationStatus))).") : message)
            }
            return out.text
        }.value
    }

    // MARK: Verzeichnisliste

    /// Die Linkanzahl ist bei manchen Servern „?“ (z. B. SFTP auf einem Mac), deshalb nicht nur Ziffern.
    private static let listingPattern = try! NSRegularExpression(
        pattern: #"^([\-dlbcps])\S*\s+(?:\d+|\?)\s+\S+\s+\S+\s+(\d+)\s+(\w{3}\s+\d{1,2}\s+(?:\d{1,2}:\d{2}|\d{4}))\s(.+)$"#)

    /// Unix-„ls -l“-Format (sftp und die meisten FTP-Server)
    static func parseListing(_ text: String) -> [RemoteEntry] {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        let currentYear = Calendar.current.component(.year, from: .now)
        var entries: [RemoteEntry] = []
        for line in text.components(separatedBy: .newlines) {
            let range = NSRange(line.startIndex..., in: line)
            guard let match = listingPattern.firstMatch(in: line, range: range),
                  let typeRange = Range(match.range(at: 1), in: line),
                  let sizeRange = Range(match.range(at: 2), in: line),
                  let dateRange = Range(match.range(at: 3), in: line),
                  let nameRange = Range(match.range(at: 4), in: line) else { continue }
            let type = line[typeRange]
            var name = String(line[nameRange])
            if type == "l", let arrow = name.range(of: " -> ") { name = String(name[..<arrow.lowerBound]) }
            guard name != ".", name != ".." else { continue }
            let dateText = line[dateRange].split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
            var date: Date?
            if dateText.contains(":") {
                formatter.dateFormat = "MMM d HH:mm yyyy"
                date = formatter.date(from: "\(dateText) \(currentYear)")
                if let found = date, found > .now.addingTimeInterval(86_400) {
                    date = Calendar.current.date(byAdding: .year, value: -1, to: found)
                }
            } else {
                formatter.dateFormat = "MMM d yyyy"
                date = formatter.date(from: dateText)
            }
            entries.append(RemoteEntry(name: name, isDirectory: type == "d", isLink: type == "l",
                                       size: Int64(line[sizeRange]) ?? 0, modified: date))
        }
        return entries.sorted { lhs, rhs in
            if lhs.isDirectory != rhs.isDirectory { return lhs.isDirectory }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }
}
