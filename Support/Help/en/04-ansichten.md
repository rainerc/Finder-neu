# Views
@symbol: list.bullet.rectangle
@section: Basics
@keywords: list, brief, thumbnails, columns, gallery, folder tree, expand, choose columns, sort, folder sizes, hidden files, quick filter, branch view

Each pane (and each tab) has its own view. Switch with the icons in the pane header or from the keyboard:

| View | Shortcut | Good for |
|---|---|---|
| List | {{key:viewList}} | details, sorting, expanding folders |
| Brief | {{key:viewBrief}} | many names in several columns |
| Thumbnails | {{key:viewIcons}} | preview images (photos, PDFs) |
| Columns | {{key:viewColumns}} | like the Finder, ←/→ moves between columns |
| Gallery | {{key:viewGallery}} | large image with a strip below |
| Folder tree | {{key:viewTree}} | tree from the current folder |

## List

- **Sort**: click a column header; click again to reverse the order.
- **Choose columns**: right-click the column header (e.g. Created, Last Opened, Extension, Tags, Permissions, Owner). Columns can be dragged; widths and order are remembered.
- **Fit column width**: double-click the divider in the column header to fit the longest entry.
- **Expand folders** like in the Finder: click the triangle in front of a folder, or press → / ←. Hold ⌥ to expand all subfolders too.

## Folder tree

Shows the current folder as a tree. Clicking a folder shows it in the **other** pane – structure on one side, contents on the other. Double-click or Return opens it in the same pane.

## What is shown

- **Hidden files** on/off: {{key:toggleHidden}}
- **Folders first** or mixed in: View menu or Settings.
- **Folder sizes** are calculated in the background (local drives only). Packages such as apps or databases always show their full size.
- **Git status**: in Git projects the list colors modified (M), new (U/A), renamed (R) and ignored files; the pane title shows the branch and the number of changes. **Italic with an “I”** are items excluded by the project’s `.gitignore` (e.g. `__pycache__`) – ordinary files, not invisible ones (those appear as a faded row), so “Invisible files” doesn’t affect them. Hide them with {{key:hideGitIgnored}} (View menu, also in Settings).

## Filtering

- **Quick filter** {{key:quickFilter}}: a bar above the list hides everything that doesn't match. `*` and `?` are allowed. Esc closes it.
- **Branch view** {{key:branchView}}: shows all files from all subfolders in one list (up to 20,000) – handy for sorting a whole tree by size or date.
- **Show only selected** {{key:showOnlySelected}}: hides everything except the selection.

More on previews: [Preview and Quick Look](help:vorschau).
