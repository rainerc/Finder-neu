# Settings
@symbol: gearshape
@section: Settings and Help
@keywords: settings, quit, last window, menu bar, preferences, appearance, layout, calm, classic, colors, font size, Hookmark, AppleScript, Dock, language, German, updates, update, Sparkle, new version

Open Settings with `⌘,`.

## Appearance

- **Appearance** light, dark or system; **font size** of the lists
- **Layout**: *Classic* (each pane with its own bar for back, view, search) or *Calm* (these buttons once in the toolbar for the active pane, slim pane headers)
- What is shown: function key bar, folder name above each pane, button bar, command line, Stash, floating shelf
- Alternating row colors, hidden files dimmed, folders first, folder sizes
- Space on folders: fast overview or Quick Look/XRay
- Restore panes and tabs on launch
- **Quit TwinPanes when the last window is closed** (on by default): only file windows count, not Settings, Help or the floating shelf. If copy or move jobs are still running, TwinPanes asks first (also on ⌘Q): *Quit When Finished*, *Keep Running* or *Cancel and Quit*. The menu bar icon and floating shelf go away with the app; to use them without a window, turn this setting off.
- **Menu bar icon**: folders and commands while TwinPanes is running
- **Language**: German, English or system language (see below)
- **Colors**: highlight of the active pane, color of folder names

## Keyboard shortcuts

Click a field and press the new key combination. ⌫ removes the shortcut, Esc cancels. If the combination is already taken, it is removed there. Overview: [Keyboard Shortcuts](help:tastenkuerzel).

## Updates

Only in the version from twinpanes.com. **TwinPanes → Check for Updates …** looks for a new version right away. On the second launch TwinPanes asks once whether it should check by itself; you can change this in **Settings → Updates**:

- **Automatically check for updates**: once a day
- **Automatically download updates**: the new version is downloaded in the background and installed when you quit

The update check is the only connection TwinPanes makes on its own. The app loads the list of versions from twinpanes.com. The server learns your IP address and the version of TwinPanes, but nothing about your files. Updates are digitally signed; TwinPanes only installs versions with a matching signature.

During the beta you receive new beta versions and finally version 1.0. The App Store version is updated through the App Store.

## Language

TwinPanes follows the macOS language (German or English). In **Settings → Appearance → Language** you can choose *Deutsch* or *English* for TwinPanes only; *System Language* goes back to the macOS language.

The new language takes effect after a restart. TwinPanes asks whether to restart right away; with *Later* the language changes on the next launch. If copy or move jobs are still running, TwinPanes does not restart by itself. Panes and tabs come back after the restart if “Restore panes and tabs on launch” is on.

The same setting is also available in macOS: System Settings → General → Language & Region → Applications.

> The English translation is almost complete: only the regular expression help (assistant, workshop and guide) is still in German.

## Working with other apps

- **Hookmark** and other tools ask TwinPanes via AppleScript for the selected files (`selected paths`) and the current folder (`current folder`).
- **Dock**: right-click the TwinPanes icon to open Downloads, favorites and recently visited folders; drag folders onto the icon to open them.
- **Floating shelf** with menu bar icon: see [Stash](help:sammelablage).
