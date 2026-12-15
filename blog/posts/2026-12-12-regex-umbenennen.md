---
title: Dateien mit regulären Ausdrücken umbenennen
date: 2026-12-12
lang: de
summary: Mit dem Stapel-Umbenennen und einem regulären Ausdruck stellt TwinPanes ein Datum in vielen Dateinamen in einem Schritt um, etwa 2026-12-12 zu 12.12.2026.
translation: rename-files-with-regular-expressions
tags: Funktionen, RegEx
---
Kleine Hilfe zum Arbeiten mit regulären Ausdrücken:

Beispiel mit Code: `^(\d{4})-(\d{2})-(\d{2})` wird zu `$3.$2.$1`.

```
2026-12-12 Rechnung.pdf  ->  12.12.2026 Rechnung.pdf
```

1. Dateien auswählen
2. „Stapel-Umbenennen“ öffnen
3. Modus „Regex“ wählen
