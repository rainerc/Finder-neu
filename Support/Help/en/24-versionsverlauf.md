# Version History
@symbol: clock.arrow.circlepath
@section: Settings and Help
@keywords: version, release notes, what's new, new, changes, build, beta, update, history, changelog

@nur direkt
**TwinPanes → About TwinPanes** shows which version you have. Get new versions with **TwinPanes → Check for Updates …**.
@ende
@nur store
**TwinPanes → About TwinPanes** shows which version you have. New versions come through the App Store.

## 1.0

The first version of TwinPanes in the Mac App Store. [Getting Started](help:erste-schritte) gives an overview.
@ende
@nur direkt

## 1.0 Beta 2 – build 327 (21 December 2026)

- **Drag and drop:** items can now be dropped onto folders in the icon, thumbnail, gallery and column views too, several selected ones together. A plus sign at the pointer means they will be copied.
- **Renaming with regex:** the “Templates” menu remembers your last 15 patterns, stores your own templates and includes examples. “Rename Multiple” opens in the mode you used last.
- **Archives:** a double-click now extracts next to the archive, just like in the Finder. You can still browse it from the context menu (“Browse Archive as Folder”).
- **Password-protected ZIPs** can be extracted; TwinPanes asks for the password.
- **Upload to a server** straight from the context menu of selected files.
- **Remove a server:** right-click a server in the sidebar to delete the saved connection and its password in the keychain.
- **Deleting protected items:** if an item belongs to the system (such as many App Store apps), the Finder asks for the administrator password and moves it to the Trash.

Fixed:

- SFTP: signing in with a password now works, and the file list no longer stays empty on Mac servers.
- FTP/SFTP: TwinPanes no longer asks for the password every time you switch servers. For older entries macOS asks once about the keychain: choose “Always Allow”.
- FTP/SFTP: the buttons in the connection dialog are fully readable again.
- Compressing and extracting in expanded subfolders puts the result next to the items, no longer in the pane’s folder.

## 1.0 Beta 1 – build 269 (15 December 2026)

- **English:** TwinPanes is now fully available in English. Choose the language in Settings → Appearance → Language.
- **Reorganised menus:** File, Edit, Tools, View, Go. Each menu has one clear job; archive commands are in File → Archive, comparing and checking in the new Tools menu.
- **Problem report:** Help → “Create Problem Report …” collects the log, diagnostics and crash reports, replaces names with placeholders and opens a mail to support. See [Troubleshooting](help:probleme).
- **Website, blog and forum** straight from the Help menu.
- **Rename:** one command (F2) for one or several files; “Rename Multiple” (⇧F2) is gone.
- **Tabs:** when one pane has several tabs, both show a tab bar – titles and columns stay aligned.
- **Action bar:** “Switch Pane” and “Next Tab” buttons.
- **Stash:** “All”, “Copy Here” and “Move Here” as buttons.
- **New Folder / New File** also in the context menu of selected items.
- **Join:** “Join Parts Here” in the same folder, not only into the other pane.
- **Git:** items ignored by Git appear in italics instead of grey and can be hidden from the View menu.
- **Quick Look:** the help explains how other apps extend Quick Look.

## 1.0 Beta 1 – build 224 (15 December 2026)

- **Path bar** below the list, small as in the Finder – the pane header is easy to read again.
- **Sort order per tab** is kept when quitting and in workspaces.
- **Button bar:** rearrange buttons by dragging; dropping files on a button now works reliably.
- The list no longer jumps back to the selection when you expand a folder.

## 1.0 Beta 1 – build 209 (14 December 2026)

- **New app icon** “Folder pair”, easy to recognise on macOS 14 and 15 too.

## 1.0 Beta 1 – build 202 (14 December 2026)

- App icon in the macOS 26 style (Liquid Glass).
- **Quit after the last window** (can be turned off), asking first if jobs are still running.
- **Aliases to folders** open in the same pane; files can be dropped straight onto folder rows.
- Action bar: the F5/F6 arrows point from the active to the other pane.

## 1.0 Beta 1 – build 176 (13 December 2026)

- **First beta.** It runs until 31 March 2027 and needs no licence.
- **Automatic updates:** TwinPanes → Check for Updates …; choose whether TwinPanes checks by itself in Settings → Updates.
- **Send Feedback …** in the Help menu opens a pre-filled mail.
- **Network shares** (e.g. FRITZ!Box): if the destination rejects metadata, TwinPanes copies the content only; on drives without a Trash it offers to delete immediately.

## 0.9 (4 December 2026)

First version for testers – universal (Apple silicon and Intel), macOS 14 or later, notarised. It included, among other things:

- two panes with tabs, list, icons, columns, gallery and folder tree
- copying and moving with a job queue, replace dialog and undo
- search with conditions, smart folders, regex workshop
- comparing folders and files, duplicates, size browser, checksums
- Stash, archives, FTP/SFTP, command line, button bar, workspaces
@ende
