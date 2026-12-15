# New Folders, Files and Templates
@symbol: doc.badge.plus
@section: Files
@keywords: new folder, new file, text file, template, templates, script, permissions, default template

## New folder

{{key:newFolder}} creates a new folder in the active pane and starts renaming it right away.

## New file

- {{key:newFile}} creates a file from the **default template** (initially an empty text file).
- **File → New from Template**, the context menu (on an empty area and on selected items; the file is always created in the current folder) or the “New File” button in the action bar offer all templates.

The new file is selected and renaming starts. If you cancel there, the file you just created is removed again.

## Templates

Every file and folder in the templates folder is a template – the template's name is also the name of the new file. Included are templates for text, Markdown, RTF, HTML, CSV, JSON and Python and shell scripts (executable).

**Manage Templates …** (File menu) lets you:

- create new text or folder templates, take over existing files or drag them in
- edit the content of text templates directly (saved automatically)
- set the **permissions** of each template (e.g. 755 for scripts) – new files keep them
- build folder templates with any content, e.g. a ready-made project structure
- set the default template for {{key:newFile}} and show the templates folder in the Finder

Turn selected files into templates with **File → Save as Template**.
