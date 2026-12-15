import AppKit

/// Links aus dem Hilfe-Menü auf Website, Blog und Forum – Website und Blog in der Sprache, in der die App läuft.
/// Das Forum (Discourse) hat nur eine Adresse für beide Sprachen.
@MainActor
enum WebLinks {
    private static var german: Bool { AppLanguage.running == .german }

    static var website: URL { URL(string: german ? "https://twinpanes.com/de/" : "https://twinpanes.com/")! }
    static var blog: URL { URL(string: german ? "https://twinpanes.com/de/blog/" : "https://twinpanes.com/blog/")! }
    static let forum = URL(string: "https://forum.twinpanes.com/")!

    static func open(_ url: URL) {
        NSWorkspace.shared.open(url)
    }
}
