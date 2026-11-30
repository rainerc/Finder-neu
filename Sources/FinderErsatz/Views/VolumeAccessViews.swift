import SwiftUI
import AppKit

/// Begrüßung der Store-Version (Sandbox): einmal die Festplatte freigeben, damit TwinFolders
/// wie ein Dateimanager überall arbeiten darf. Siehe `VolumeAccess`.
struct VolumeAccessWelcome: View {
    @Environment(BrowserState.self) private var browser
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "internaldrive")
                    .font(.system(size: 36))
                    .foregroundStyle(.tint)
                Text("Willkommen bei TwinFolders").font(.title2.bold())
            }
            Text("Apps aus dem App Store dürfen nur Ordner öffnen, die du ihnen freigibst. Damit TwinFolders als Dateimanager überall arbeiten kann, wähle im nächsten Fenster „Macintosh HD“ und klicke auf „Zugriff erlauben“.")
                .fixedSize(horizontal: false, vertical: true)
            Text("Externe Laufwerke und Netzwerkfreigaben gibst du beim ersten Öffnen genauso frei. Alle Freigaben findest du unter Einstellungen → Zugriff.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Geschützte Ordner wie Mail, Nachrichten oder der Papierkorb brauchen zusätzlich den Festplattenvollzugriff in den Systemeinstellungen.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                HelpButton(topic: "zugriff")
                Spacer()
                Button("Später") {
                    UserDefaults.standard.set(true, forKey: VolumeAccess.skippedKey)
                    VolumeAccess.shared.showWelcome = false
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button("Festplatte freigeben …") {
                    if VolumeAccess.shared.requestAccess() != nil {
                        dismiss()
                        browser.reloadAll()
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 500)
    }
}

/// Einstellungen → Zugriff (nur Store-Version): freigegebene Orte ansehen, hinzufügen, entfernen.
struct VolumeAccessSettings: View {
    @State private var selection: URL?
    private var access: VolumeAccess { .shared }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("TwinFolders darf diese Orte öffnen und bearbeiten. „Macintosh HD“ (/) deckt die ganze Startfestplatte ab; externe Laufwerke und Netzwerkfreigaben brauchen eine eigene Freigabe.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            List(access.grantedURLs, id: \.self, selection: $selection) { url in
                Label {
                    Text(url.path == "/" ? "Macintosh HD (/)" : url.path)
                } icon: {
                    Image(nsImage: IconCache.icon(for: url))
                        .resizable()
                        .frame(width: 16, height: 16)
                }
            }
            .frame(minHeight: 200)
            HStack {
                Button("Hinzufügen …", systemImage: "plus") {
                    access.requestAccess()
                    BrowserState.current?.reloadAll()
                }
                Button("Entfernen", systemImage: "minus") {
                    if let selection { access.remove(selection) }
                    selection = nil
                }
                .disabled(selection == nil)
                Spacer()
                Button("Festplattenvollzugriff …") { SystemSettings.open(.fullDiskAccess) }
                    .help("Für geschützte Ordner wie Mail, Nachrichten oder den Papierkorb")
                HelpButton(topic: "zugriff")
            }
        }
        .padding(20)
    }
}
