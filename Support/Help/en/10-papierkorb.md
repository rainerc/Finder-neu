# Trash
@symbol: trash
@section: Files
@keywords: delete, trash, put back, empty, delete immediately, original location

## Deleting

- {{key:trash}} moves the selection to the Trash (can be undone).
@nur direkt
- If an item belongs to the system (such as many App Store apps), the Finder asks for the administrator password. This cannot be undone in TwinPanes; use “Put Back” in the Finder.
@ende
@nur store
- If an item belongs to the system (such as many App Store apps) and cannot be deleted directly, TwinPanes offers “Show in Finder”: press ⌘⌫ there and enter the administrator password.
- If TwinPanes is not allowed to delete an app you installed yourself, “Open App Management” opens the matching system setting: turn on TwinPanes there and delete the app again.
@ende
- {{key:deleteImmediately}} deletes **immediately and permanently** – after asking, cannot be undone.

## In the Trash

Open the Trash via **Places → Trash** in the sidebar or {{key:showTrash}}. A banner shows where the selected item came from.

- **Put back**: {{key:putBack}}, the button in the banner or the context menu (inside the Trash, {{key:trash}} does it too). Missing folders are recreated; if the name is taken, the item becomes “Name 2”.
- **Empty Trash**: {{key:emptyTrash}} – after asking, empties all Trash folders, including those on external drives.

> TwinPanes knows the original location of everything you deleted with TwinPanes or the Finder.
