# Copying and Moving
@symbol: doc.on.doc
@section: Files
@keywords: F5, F6, copy, move, queue, progress, conflict, replace, skip, clipboard, drag and drop, duplicate, alias, undo, log

## To the other pane

The fastest way: select items in the active pane, then

- {{key:copy}} – **copy** into the other pane's folder
- {{key:move}} – **move** into the other pane's folder

A short dialog shows the destination and name; you can change both before starting (e.g. to rename while copying).

## Queue and progress

Copying and moving run in the background. At the bottom of the window you see each job with its progress and can cancel it. Meanwhile you can keep working and start more jobs.

## When the destination already exists

If items with the same name exist at the destination, the **Replace dialog** appears: thumbnails, size and date of both sides, and which one is newer. For each row choose Replace, Skip or Keep Both – or for all at once, e.g. “Replace unless newer”. “Compare” shows the content difference of two text files.

Replaced files go to the Trash (on drives without a Trash, such as network shares, they are deleted directly).

## Clipboard like in the Finder

| Command | Shortcut |
|---|---|
| Copy | {{key:copyFiles}} |
| Paste | {{key:pasteFiles}} |
| Move here | {{key:moveFilesHere}} |
| Duplicate | {{key:duplicate}} |
| Make alias | {{key:makeAlias}} |

When the cursor is in a text field, these commands act on the text as usual.

## Drag and drop

Items can be dragged between the panes, onto folders, into the [Stash](help:sammelablage) and into other apps. On the same drive they are moved, onto another drive they are copied – just like in the Finder. Hold ⌥ to always copy, ⌘ to always move. A plus sign at the pointer means the items will be copied.

Items dropped onto a folder go into that folder (it is highlighted); this also works for aliases to folders and in every view except the folder tree. Dropped onto empty space or onto a file, they go into the folder being shown, or in column view into the folder of that column. If several items are selected, you drag them all together.

## Undo and log

- Almost every file action can be undone with {{key:undo}}; the Edit menu names the step, e.g. “Undo Rename”.
- The **log** {{key:actionLog}} lists all file actions and errors with their time – searchable and copyable.
