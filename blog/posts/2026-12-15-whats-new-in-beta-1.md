---
title: What’s new in Beta 1
date: 2026-12-15
lang: en
summary: Build 269 brings the English version, tidier menus and a problem report for testers.
translation: neu-in-beta-1
tags: Beta, Versions
draft: true
---
Build 269 of Beta 1 went online this evening. If you already have TwinPanes installed, you’ll get it via **Check for Updates …**, this time with a list of what’s new right in the update window. Here are three highlights.

## TwinPanes speaks English

The interface, all dialogs, the help and even the regex guide are now fully available in English. TwinPanes normally follows the system language, but you can also set it in **Settings → Appearance → Language**. TwinPanes then offers to restart and keeps your panes and tabs.

## Menus that make sense

With every new feature the menu bar had become a little more cluttered. Now each menu has one clear job:

- **File**: everything that happens to files: create, view, copy, rename, archive, delete
- **Edit**: clipboard, selection and search
- **Tools**: inspect and compare: compare folders and files, duplicates, size browser, checksums
- **View**: how things look
- **Go**: where to, and which pane

Some smaller tidying goes with it: there is now just one **Rename** command (F2), which opens the dialog for several names by itself when more than one file is selected.

## A problem report in one click

When something goes wrong, one thing helps me most: seeing what just happened. **Help → Create Problem Report …** collects the log, diagnostics and crash reports and opens a ready-made mail to support. File and folder names are replaced by placeholders, and you see exactly what goes out beforehand. TwinPanes itself never sends anything.

## All changes since build 224

- **English:** the complete interface, help and regex guide; choose the language in Settings → Appearance → Language.
- **Reorganised menus:** File, Edit, Tools, View, Go; archive commands in File → Archive.
- **Problem report:** Help → “Create Problem Report …”.
- **Website, blog and forum** straight from the Help menu.
- **Version history** in the help, release notes in the update window.
- **Rename:** one command (F2) for one or several files; “Rename Multiple” (⇧F2) is gone.
- **Tabs:** when one pane has several tabs, both show a tab bar so titles and columns line up. The “New Tab” button then lives in the bar’s “+”.
- **Action bar:** “Switch Pane” and “Next Tab” buttons instead of the hint text.
- **Stash:** “All”, “Copy Here” and “Move Here” as buttons side by side.
- **New Folder and New File** also in the context menu of selected items.
- **Join:** “Join Parts Here” in the same folder, not only into the other pane.
- **Git:** items ignored by Git appear in italics instead of grey and can be hidden from the View menu.
- **Quick Look:** the command is now called “System Quick Look”; the help explains how other apps extend Quick Look.
- Edit menu: a separator between clipboard and selection.

The list is also in the app under **Help → Version History**.

I’m happy to hear from you via **Help → Send Feedback …** or in the [forum](https://forum.twinpanes.com/).
