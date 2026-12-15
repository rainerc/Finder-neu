---
title: Rename files with regular expressions
date: 2026-12-12
lang: en
summary: With batch rename and a regular expression, TwinPanes reorders a date in many file names in one step, for example 2026-12-12 to 12.12.2026.
translation: regex-umbenennen
tags: Funktionen, RegEx
---
Little help to work with regular expressions:

Example with code: `^(\d{4})-(\d{2})-(\d{2})` becomes `$3. $2. $1`.

```

2026-12-12 Invoice.pdf -> 12.12.2026 Invoice.pdf

```

1. Select files
2. Open "Stacle Rename"
3. Choose "Regex" mode
