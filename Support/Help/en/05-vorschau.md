# Preview and Quick Look
@symbol: eye
@section: Basics
@keywords: Quick Look, space bar, XRay, preview column, preview area, viewer, hex, text, metadata

## Quick Look

Space or {{key:quickLook}} shows the selected file in macOS Quick Look. Use the arrow keys to move through the list; the preview follows.

For **folders**, Space shows TwinFolders's own fast overview of the contents (one level). Reason: Quick Look extensions such as XRay scan the whole folder tree, which can take minutes for large folders. You can still get the full Quick Look view:

- ⇧-Space or {{key:systemQuickLook}}
- the button in the preview window
- or permanently with the setting “Space on folders: Quick Look/XRay”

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
