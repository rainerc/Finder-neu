# Troubleshooting
@symbol: stethoscope
@section: Settings and Help
@keywords: problem report, log file, crash, crash report, feedback, mail, error, permission, access denied, Full Disk Access, network volumes, slow, XRay, diagnostics, function keys, Spotlight

## “Access denied” or empty folders

macOS protects many locations (Desktop, Documents, external drives, network volumes). The easiest fix:

1. Open **System Settings → Privacy & Security → Full Disk Access**.
2. Turn on TwinPanes (if it's missing, add it with “+” from the Applications folder).
3. Quit and relaunch TwinPanes.

Full Disk Access also covers network volumes and removable drives.

## Space on a folder takes forever

Quick Look extensions such as XRay scan the whole folder tree. That's why Space shows TwinPanes's own fast overview; Quick Look is available with ⇧-Space or {{key:systemQuickLook}}. See [Preview](help:vorschau).

## Function keys do nothing

On Mac keyboards, F keys control brightness, volume etc. first. Hold **fn** as well, or turn on standard function keys in System Settings → Keyboard. All shortcuts can also be [reassigned](help:einstellungen).

## A shortcut doesn't work

Some combinations are taken system-wide by other apps (e.g. Alfred, Raycast, Hookmark). Assign the command to another shortcut in Settings; the menu item always works.

## Search finds nothing

- “This Mac” uses Spotlight. If a folder or drive is excluded from Spotlight, the search finds nothing there – search inside the folder instead.
- Network shares are searched directly and take longer.

## Problem report

**Help → Create Problem Report …** collects everything that helps with a bug:

- your description (“What were you doing, and what happened?”)
- app version, macOS, Mac model
- TwinPanes’s settings – without licence, passwords, servers, favourites, histories and paths
- the last 200 entries of the log and the copy log
- search and layout diagnostics
- TwinPanes crash reports from the last 14 days (can be turned off)

Your user name is always replaced. File and folder names are replaced by placeholders such as “Name-3.pdf”; extensions and folder structure stay recognisable. If the name itself is the problem (e.g. special characters), turn on “Include file names as they are”. The window shows the full content beforehand.

“Send by Email” opens a new mail to support@twinpanes.com with the report as a ZIP attachment; you send it yourself. Without a mail app set up, TwinPanes shows the ZIP file in the Finder so you can send it to that address, e.g. via webmail.

## Individual diagnostics

In the **Help → Diagnostics** menu, “Such-Diagnose”, “Kopier-Diagnose” and “Layout-Diagnose” copy technical details to the clipboard that you can attach to a bug report. The log (**Tools → File Action Log …**) shows all file actions and errors.

## Send feedback

**Help → Send Feedback …** opens a new message to support@twinpanes.com in your mail app. The app version, macOS version, Mac model and architecture (Apple Silicon or Intel) are already filled in at the bottom. You can change or delete anything before sending; TwinPanes itself sends nothing. If no mail app is set up, TwinPanes can copy the address and details to the clipboard.

@nur direkt
## Website, blog and forum

In the **Help** menu, “TwinPanes Website”, “TwinPanes Blog” and “TwinPanes Forum” open the page in your browser – website and blog in the language TwinPanes is running in. In the forum you can ask questions, suggest ideas and see what others report.
@ende
@nur store
## Forum

In the **Help** menu, “TwinPanes Forum” opens the forum in your browser. There you can ask questions, suggest ideas and see what others report.
@ende
