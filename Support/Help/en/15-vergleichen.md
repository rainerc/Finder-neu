# Compare and Clean Up
@symbol: arrow.left.arrow.right.square
@section: Tools
@keywords: compare folders, synchronize, differences, compare files, diff, duplicates, duplicate files, size browser, disk space

## Compare folders

{{key:compareFolders}} compares the folders of both panes and shows each file with its status: left only, right only, newer on the left, newer on the right, different or equal.

- **Method**: date and size (default, ±2 seconds tolerance), size only, or content (exact but slower)
- **Recursive**: compare all subfolders too
- **Copy to right / to left**: bring the selected rows to the other side
- **Synchronize**: make both sides match – the newer file wins. Replaced files go to the Trash.

For a quick look without a dialog: {{key:markDifferences}} selects everything in both panes that exists on one side only or differs.

## Compare files by content

{{key:compareFiles}} shows two text files side by side with the differences highlighted. Use two selected files, one on each side, or a file whose namesake is in the other pane. ⌥⌘↑ / ⌥⌘↓ jump to the previous/next difference. Whitespace and case can be ignored. Binary files are compared byte by byte.

## Duplicate files

{{key:findDuplicates}} (Tools menu) searches the folders of both panes (including subfolders) for duplicate files – by content (exact), by name, or by name and size. Results are shown in groups; “Mark all except oldest/newest” selects the extra copies so you can move them to the Trash (can be undone). TwinPanes won't let you delete an entire group.

## Size browser

{{key:sizeBrowser}} shows what takes up space in a folder: largest first, with bars, percentages and counts. Double-click to go in, ⌘↑ to go up. From here you can show items in the pane or move them straight to the Trash.
