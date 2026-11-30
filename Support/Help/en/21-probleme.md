# Troubleshooting
@symbol: stethoscope
@section: Settings and Help
@keywords: error, permission, access denied, Full Disk Access, network volumes, slow, XRay, diagnostics, function keys, Spotlight

## “Access denied” or empty folders

macOS protects many locations (Desktop, Documents, external drives, network volumes). The easiest fix:

1. Open **System Settings → Privacy & Security → Full Disk Access**.
2. Turn on TwinFolders (if it's missing, add it with “+” from the Applications folder).
3. Quit and relaunch TwinFolders.

Full Disk Access also covers network volumes and removable drives.

## Space on a folder takes forever

Quick Look extensions such as XRay scan the whole folder tree. That's why Space shows TwinFolders's own fast overview; Quick Look is available with ⇧-Space or {{key:systemQuickLook}}. See [Preview](help:vorschau).

## Function keys do nothing

On Mac keyboards, F keys control brightness, volume etc. first. Hold **fn** as well, or turn on standard function keys in System Settings → Keyboard. All shortcuts can also be [reassigned](help:einstellungen).

## A shortcut doesn't work

Some combinations are taken system-wide by other apps (e.g. Alfred, Raycast, Hookmark). Assign the command to another shortcut in Settings; the menu item always works.

## Search finds nothing

- “This Mac” uses Spotlight. If a folder or drive is excluded from Spotlight, the search finds nothing there – search inside the folder instead.
- Network shares are searched directly and take longer.

## Bug reports

In the **Help → Diagnostics** menu, “Such-Diagnose”, “Kopier-Diagnose” and “Layout-Diagnose” copy technical details to the clipboard that you can attach to a bug report. The [log](help:befehlszeile) shows all file actions and errors.
