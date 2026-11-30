# Searching
@symbol: magnifyingglass
@section: Search and Organize
@keywords: search, find, Spotlight, This Mac, criteria, tokens, content, tag, date, size, smart folder, recents, wildcards

## Starting a search

{{key:search}} (or the magnifying glass) opens the search bar in the active pane. The results temporarily replace the folder contents; “Back to Folder” in the status line ends the search.

- **Scope**: “This Mac” (via Spotlight, very fast) or the current folder with its subfolders.
- The search starts automatically shortly after you stop typing.
- View results as list, icons, thumbnails or gallery and open, copy, rename them … as usual.

## Criteria as tokens

Like Apple Mail, the search bar turns your input into **tokens**. Suggestions appear as you type, for example:

- name contains / begins with …
- content contains …
- tag, kind (image, PDF, folder …), extension
- today, yesterday, this week, this month, this year – or a year like `2024`

Click a token to change it (e.g. from name to content); × or Delete removes it. Several tokens narrow the search; switch between **All** and **Any** condition must match.

For more detail, turn on **Criteria**: each condition gets its own row with field, comparison and value (kind, name, extension, content, modification/creation date, last opened, size, tag). − and + remove or add rows.

## Names with wildcards or regex

Besides “contains”, name search understands wildcards (`*.jpg; *.png`) and regular expressions. For regex there is the [Regex Assistant](help:regex) (magic wand in the search bar).

## Smart folders

Save a search you need often with **Save …** in the search bar (or {{key:saveSearch}}). It appears in the sidebar under **Smart Folders** and shows the current results each time you click it.

- New smart folder: {{key:newSmartFolder}} or “New Smart Folder …” in the sidebar
- Change: right-click → **Edit Search Criteria …**, then “Save Changes”
- **Recents** ({{key:recents}}) and the **Tags** in the sidebar work the same way.

> Network shares are usually not indexed by Spotlight. There TwinFolders checks every file itself – slower, but reliable.
