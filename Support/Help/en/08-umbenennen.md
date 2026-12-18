# Renaming
@symbol: character.cursor.ibeam
@section: Files
@keywords: F2, rename, insert date, multiple, batch, text editor, regex, numbering, templates, history

## One item

- {{key:rename}} opens the rename dialog. **Insert Date** puts today's date, the modification or creation date in a format of your choice at the cursor.
- In list view it also works like in the Finder: **click the name of an item that is already selected** and wait a moment. Return confirms, Esc cancels.

## Several at once

With several items selected, the same **Rename** command ({{key:rename}}) opens **Rename Multiple** with a live preview. It opens in the mode you used last:

- **Replace text**: find and replace
- **Regex**: regular expressions with `$1`, `$2` … in the replacement – with the [Regex Assistant](help:regex). The **Templates** menu offers your last 15 patterns, your own templates (“Save as Template …”) and built-in examples.
- **Add text**: before or after the name
- **Format**: new name with a running number
- **Date**: modification, creation or today's date before or after the name

The whole operation is a single step and can be undone completely with {{key:undo}}.

## Rename in a text editor

{{key:renameInEditor}} shows all selected names as text, one line per name. Edit them like in an editor. Extensions can be protected. Before applying, TwinPanes checks the line count and empty or duplicate names.
