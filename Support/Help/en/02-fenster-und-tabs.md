# Two Panes and Tabs
@symbol: rectangle.split.2x1
@section: Basics
@keywords: dual pane, active pane, tabs, swap, synchronized, workspace, session, restore

## The active pane

One of the two panes is always **active** (colored border). Menu commands, shortcuts and sidebar clicks act on the active pane; the other one is the **destination** for copying and moving.

- Switch: click into the pane or {{key:switchPane}}
- Show the same folder in the other pane: {{key:syncPanes}}
- Swap both panes: {{key:swapPanes}}
- Each pane shows its folder name above it (can be turned off in Settings).

## Tabs

Each pane can have any number of tabs. The tab bar appears as soon as one pane has more than one tab – then in both panes, so titles and lists stay level.

| Task | Shortcut |
|---|---|
| New tab | {{key:newTab}} |
| Close tab (the last one stays open) | `⌘W` |
| Next / previous tab | {{key:nextTab}} / {{key:previousTab}} |
| Open folder in new tab | Context menu → “Open in New Tab” |

## Synchronized browsing

With {{key:syncBrowsing}} (Go menu) both panes follow each other: open a subfolder on the left and the right pane opens the subfolder with the same name; go up and the other pane goes up too. Handy for walking two similar folder trees (say, original and backup) together. The pane title then shows “Synchron”.

## Workspaces

A workspace stores both sides with all tabs, views, sort orders, the active pane and the preview settings.

1. Set up folders and tabs the way you need them.
2. Choose **Window → Workspaces → Save Workspace …** and give it a name.
3. Load it later from the same menu, the sidebar (“Workspaces”) or with `⌃⌘1` to `⌃⌘9`.

If a saved folder no longer exists, TwinPanes opens the nearest existing parent folder. Rename, reorder and delete workspaces under **Manage Workspaces …**.

## Restore on launch

When you quit, TwinPanes remembers both panes with all tabs (including view and sort order) and restores them on the next launch. You can turn this off in [Settings](help:einstellungen).
