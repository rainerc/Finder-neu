# Selecting
@symbol: checklist
@section: Files
@keywords: selection, select, pattern, invert, extension, restore, numeric keypad, properties

## With mouse and keyboard

- Click selects an item, ⌘-click adds or removes, ⇧-click selects a range.
- Arrow keys move the selection; with ⇧ they extend it.
- Select all {{key:selectAll}}, select none {{key:deselectAll}}.

## Select by properties

{{key:selectPattern}} opens the **Select …** dialog, {{key:deselectPattern}} the **Deselect …** dialog. You can combine:

- name patterns like `*.jpg` or `IMG_*` (separate several with `;`)
- kind (files and folders, files only, folders only)
- size (larger / smaller than)
- modification date: within / more than N days ago, after or before a date
- content contains (text inside the file – checked in the background)

On the numeric keypad, `+` (select), `−` (deselect) and `*` (invert) work too.

## More selection commands

| Command | Shortcut |
|---|---|
| Invert selection | {{key:invertSelection}} |
| All with the same extension | {{key:selectSameExtension}} |
| Restore selection | {{key:restoreSelection}} |
| Show only selected | {{key:showOnlySelected}} |
| Mark differences to the other pane | {{key:markDifferences}} |

> **Restore selection** brings back your last selection – for example after copying, after deleting, after changing folders, or when you accidentally clicked elsewhere.

## Copying names and paths

- Copy path: {{key:copyPath}} (in the context menu: “Copy” while holding ⌥)
- Copy names only: {{key:copyNames}}
