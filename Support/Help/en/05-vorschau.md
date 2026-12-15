# Preview and Quick Look
@symbol: eye
@section: Basics
@keywords: Quick Look, space bar, XRay, extension, plug-in, qlgenerator, Markdown, preview column, preview area, viewer, hex, text, metadata

## Quick Look

Space or {{key:quickLook}} shows the selected file in macOS Quick Look. Use the arrow keys to move through the list; the preview follows.

For **folders**, Space shows TwinPanes's own fast overview of the contents (one level). Reason: Quick Look extensions such as XRay scan the whole folder tree, which can take minutes for large folders. You can still get the system Quick Look view:

- ⇧-Space or {{key:systemQuickLook}}
- the button in the preview window
- or permanently with the setting “Space on folders: Quick Look”

What Quick Look shows for folders depends on the extensions you have installed (see below). Without such an extension macOS only shows the folder’s icon, name, size and date.

## Extending Quick Look

TwinPanes uses the Quick Look built into macOS – in Quick Look itself, in the preview column and in the preview area. What you see there is therefore the same as in the Finder, and other apps can extend it: many apps include a **Quick Look extension** that teaches macOS to show more file types or to show familiar ones in more detail. Examples:

- **Folders and archives**: e.g. XRay by DEVONtechnologies shows the contents of folders and ZIP files, with sizes.
- **Markdown**: formatted view instead of plain text.
- **Source code and scripts**: syntax colouring, even for files macOS otherwise won’t preview.
- **Apps and packages**: signature, version and contents of an app.
- Plus extensions for specialist formats, for instance from graphics, layout or database apps.

How it works:

- The extension lives inside the app. Install the app and **open it once** so macOS registers the extension.
- To turn extensions on or off: on macOS 15 and later in **System Settings → General → Login Items & Extensions → Quick Look**, on macOS 14 in **System Settings → Privacy & Security → Extensions → Quick Look**.
- Old Quick Look plug-ins (files ending in `.qlgenerator`) are no longer supported since macOS 15; you need a current version of the app.
- The fast folder overview on Space and the built-in viewer belong to TwinPanes and aren’t affected by extensions.

> Extensions that scan large folders or archives can slow the preview down. That’s why TwinPanes first shows folders on Space with its own overview.

## Preview column on the right

{{key:toggleInspector}} shows a column on the right: a large preview of the selection plus details such as dimensions, duration, where it came from (download address), dates and folder size. The preview loads once you pause on an item for a moment – so clicking through stays fast.

## Preview area below

{{key:togglePanePreview}} shows a preview area below **each** of the two panes. Drag the divider to change its height.

## Text and hex viewer

{{key:viewer}} opens the selected file in the built-in viewer:

- **Text**: search with ⌘F, line wrapping, encoding and font size (up to 16 MB).
- **Hex**: byte view for files of any size, jump to an offset. Binary files open in hex automatically.

## Get Info

{{key:getInfo}} shows size (folders too), dates, path, tags, permissions, owner and group. From there, “Change Permissions and Owner …” leads to [Change Attributes](help:werkzeuge).
