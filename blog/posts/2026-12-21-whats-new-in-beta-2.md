---
title: What’s new in Beta 2
date: 2026-12-21
lang: en
summary: Build 327 brings drag and drop in every view, templates for regex patterns, simpler extracting and more reliable SFTP.
translation: neu-in-beta-2
tags: Beta, Versions
---
Beta 2 went online today, build 327. If you already have TwinPanes installed, you’ll get it via **Check for Updates …** in the TwinPanes menu. Many of the changes go back to your feedback, thank you! Here are four highlights.

## Drag and drop in every view

Until now you could only drop items onto a folder in the list. Now it works in the icon, thumbnail, gallery and column views too, with all selected items at once. The pointer tells you what will happen: with a plus sign the items are copied, without one they are moved. As in the Finder, ⌥ copies and ⌘ moves.

## Regex patterns you don’t have to type twice

If you rename files with regular expressions, you often need the same patterns again. The **Rename** dialog now has a **Templates** menu in the “Regex” tab: it remembers your last 15 patterns, stores your own named templates and comes with a few examples. The dialog also opens in the mode you used last.

## Archives as in the Finder

Double-clicking an archive now extracts it next to the archive, just as you know it from the Finder. If you’d rather look inside without extracting, you’ll find **Browse Archive as Folder** in the context menu. Password-protected ZIP files can be extracted as well: TwinPanes asks for the password.

## FTP and SFTP: fewer headaches

Quite a lot has changed here. Signing in to SFTP with a password works, and the file list no longer stays empty on Mac servers. TwinPanes no longer asks for the password every time you switch servers. You can now upload selected files to a saved server straight from the context menu, and right-clicking a server in the sidebar removes it together with its saved password.

One note: for older connections macOS asks the first time whether TwinPanes may access the keychain. Choose **Always Allow** and it won’t ask again.

## All changes since build 269

- **Drag and drop** onto folders in the icon, thumbnail, gallery and column views too, several items together; a plus sign at the pointer means copy.
- **Renaming with regex:** a “Templates” menu with your last 15 patterns, your own templates and examples; the dialog opens in the mode you used last.
- **Archives:** a double-click extracts next to the archive; browse it from the context menu.
- **Password-protected ZIPs** can be extracted.
- **Upload to a server** straight from the context menu of selected files.
- **Remove a server** by right-clicking it in the sidebar, including its password in the keychain.
- **Deleting protected items:** if an item belongs to the system, such as many App Store apps, the Finder asks for the administrator password and moves it to the Trash.

Fixed:

- SFTP: signing in with a password; empty file list on Mac servers.
- FTP/SFTP: password prompt on every server switch; cut-off buttons in the connection dialog.
- Compressing and extracting in expanded subfolders puts the result next to the items, no longer in the pane’s folder.

The list is also in the app under **Help → Version History**.

I’m happy to hear from you via **Help → Send Feedback …** or in the [forum](https://forum.twinpanes.com/).
