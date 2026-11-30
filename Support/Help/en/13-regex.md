# Regex Assistant
@symbol: wand.and.stars
@section: Search and Organize
@keywords: regular expression, regex, pattern, replace, groups, workshop, assistant, guide

Regular expressions are search patterns for text – such as “all names that start with a date”. TwinFolders helps you build them without knowing the syntax.

## Where to find it

- in the search bar in **Regex** mode (magic wand)
- in **Rename Multiple** in **Regex** mode

## Three tabs

1. **Workshop**: pattern with colored syntax, replacement, and your real file names as test text. On the right, TwinFolders explains every part of the pattern and shows matches with their groups. Insert building blocks and templates with a click; TwinFolders can also derive a pattern from example names. Warnings point out problems (no match, duplicate or empty names, missing group).
2. **Assistant**: pick a goal such as “reorder a date”, “swap parts” or “contains both words”, fill in a few fields – and get the pattern with explanation and preview. “Refine in Workshop” hands it over for further editing.
3. **Guide & Examples**: an introduction in eight chapters with examples you can try right on your file names.

> Parts of the Regex Assistant are currently only available in German.

## A small example

Turn `Invoice 2024-03-15.pdf` into `2024-03-15 Invoice.pdf`:

- Pattern: `^(.+) (\d{4}-\d{2}-\d{2})`
- Replacement: `$2 $1`

`(…)` creates a group; `$1` and `$2` insert the groups again in the replacement.
