# File Tools
@symbol: wrench.and.screwdriver
@section: Tools
@keywords: archive, ZIP, compress, extract, 7z, tar, password, checksum, MD5, SHA-256, attributes, permissions, owner, group, split, join, tags, share, open with

## Archives

| Task | How |
|---|---|
| Quickly compress as ZIP | {{key:compress}} or context menu |
| Pack with options | {{key:packArchive}}: ZIP (with password, too), 7z, tar.gz, tar.bz2, tar.xz, tar |
| Extract here / to the other pane | Double-click the archive, or {{key:extractHere}} / {{key:extractToOther}} |
| Browse an archive like a folder | Context menu “Browse Archive as Folder” |
| List contents without extracting | {{key:listArchive}} |

TwinPanes can extract ZIP (password-protected too; TwinPanes asks for the password), tar variants, 7z, RAR and more.

## Checksums

{{key:checksums}} calculates MD5, SHA-1, SHA-256 or SHA-512 of the selected files. Copy the values, compare them with a pasted checksum (e.g. from a download page) or save them as a `.sha256` file. If a `.md5` or `.sha…` file is selected, TwinPanes verifies all files listed in it.

## Attributes, permissions and owner

{{key:changeAttributes}} changes for the selection – recursively for whole folders if you like:

- creation and modification date
- permissions (read/write/execute for owner, group, others)
- locked, hidden, hide extension
- **owner and group** – requires an administrator password if the files don't belong to you

## Split and join

{{key:splitFile}} splits a large file into parts of a fixed size (`.001`, `.002` …), e.g. for media with a size limit. {{key:joinFiles}} joins them again in the other pane. The context menu of a part also offers **Join Parts Here**, which creates the file in the same folder as the parts.

## From the context menu

- **Open With** another app
- set **Tags** (color dots appear in the list)
- **Share** via AirDrop, Mail, Messages …
- **Show Package Contents** ({{key:packageContents}})
- **Show in Finder** ({{key:reveal}})

## Get Info

{{key:getInfo}} shows all details of an item – see [Preview and Quick Look](help:vorschau).
