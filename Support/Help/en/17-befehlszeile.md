# Command Line, Button Bar and Terminal
@symbol: terminal
@section: Tools
@keywords: command line, shell, Terminal, button bar, programs, scripts, placeholders, Git, log

## Command line

Below the panes there is a command line (turn it on in [Settings](help:einstellungen), focus it with {{key:commandLine}}). Commands run in your shell in the active pane's folder; the output appears below.

Placeholders TwinPanes replaces before running:

| Placeholder | Becomes |
|---|---|
| `%s` | selected items (paths) |
| `%n` | names of the selected items |
| `%p` | folder of the active pane |
| `%o` | folder of the other pane |
| `%t` | selected items in the other pane |

- `cd folder` changes the pane's folder.
- ↑ / ↓ steps through earlier commands.
- ⌘↩ runs the command in Terminal (macOS asks for permission the first time).

## Button bar

The button bar above the panes ({{key:toggleButtonBar}}) starts programs and scripts with one click:

- Drag a program in to add a button; right-click to edit, move or remove it.
- A button can start a program (with or without the selection) or a shell command, optionally in Terminal.
- Drag files onto a button to hand them to the program.
- To reorder buttons, drag them left or right with the mouse (or right-click and choose Move Left/Move Right).

## Terminal

{{key:terminal}} opens Terminal in the active pane's folder.

## Git

If the folder is inside a Git project, the list shows each file's status and the pane title shows the branch. This needs Git (Xcode command line tools or Homebrew) – if it's missing, TwinPanes offers to install it.

## Log

{{key:actionLog}} shows all file actions, commands and errors with their time. Searchable, filterable by errors, copyable.
