import Foundation

/// Englische Fassung der Regex-Anleitung (`RegexGuideChapter.german`), mit englischen Beispielnamen.
/// Gleiche Kapitel-ids wie die deutsche Fassung.
extension RegexGuideChapter {
    static let english: [RegexGuideChapter] = [
        RegexGuideChapter(
            id: "intro", title: "What Is a Regular Expression?", symbol: "questionmark.circle",
            paragraphs: [
                "A regular expression (**regex** for short) is a *search pattern* for text. Instead of searching for a fixed word, you describe **what** the text you are looking for looks like – e.g. “four digits”, “starts with IMG” or “ends in .jpg”.",
                "Most characters simply stand for themselves: `Vacation` finds exactly “Vacation”. Only a few characters have a special meaning: `. * + ? ^ $ ( ) [ ] { } | \\`. To use one of them literally, put `\\` in front of it – a real dot is `\\.`.",
                "When **renaming** there is also the **replacement**: everything the pattern matches is replaced by it. With `$1`, `$2` … you insert parts there that you “remembered” in the pattern with parentheses.",
                "Upper/lower case: with the **i** switch (default) case doesn’t matter – `jpg` also finds “JPG”.",
            ],
            examples: [
                RegexGuideExample(title: "Find a fixed word", pattern: "Invoice",
                                  sample: "2025 Invoice Electricity.pdf",
                                  explanation: "Without special characters the text is simply searched for – anywhere in the name."),
            ]),
        RegexGuideChapter(
            id: "chars", title: "Characters and Placeholders", symbol: "character.cursor.ibeam",
            paragraphs: [
                "Placeholders stand for **one** character of a certain kind. With square brackets you build your own character sets.",
            ],
            table: [
                (".", "any character (exactly one)"),
                ("\\d", "a digit 0–9"),
                ("\\D", "a character that is not a digit"),
                ("\\w", "a letter, a digit or _"),
                ("\\s", "a space (or tab)"),
                ("[abc]", "a, b or c"),
                ("[a-z]", "a lowercase letter from a to z"),
                ("[^0-9]", "anything except digits (^ right after [ negates)"),
                ("\\.", "a real dot"),
            ],
            examples: [
                RegexGuideExample(title: "Three digits in a row", pattern: #"\d\d\d"#,
                                  sample: "Scan_042.pdf",
                                  explanation: "Each `\\d` stands for one digit. Shorter: `\\d{3}` (see next chapter)."),
                RegexGuideExample(title: "Underscore or hyphen", pattern: "[_-]", replacement: " ",
                                  sample: "my_new-picture.png",
                                  explanation: "`[_-]` matches every single _ or -. A hyphen at the end of the brackets is meant literally."),
            ]),
        RegexGuideChapter(
            id: "quantifiers", title: "How Often? (Repetition)", symbol: "repeat",
            paragraphs: [
                "A repetition character applies to the character (or group) **directly before it**.",
                "**Greedy and lazy:** `.*` takes as much as possible, `.*?` as little as possible. This is the most common reason for surprising results – see the example.",
            ],
            table: [
                ("*", "any number of times, including none"),
                ("+", "at least once"),
                ("?", "optional: zero times or once"),
                ("{4}", "exactly 4 times"),
                ("{2,4}", "2 to 4 times"),
                ("{2,}", "at least 2 times"),
                ("*?  +?", "lazy: as little as possible"),
            ],
            examples: [
                RegexGuideExample(title: "A year", pattern: #"(19|20)\d{2}"#,
                                  sample: "Vacation Italy 2024.jpg",
                                  explanation: "19 or 20, followed by exactly two digits."),
                RegexGuideExample(title: "Greedy: up to the LAST dot", pattern: #"^.*\."#, isRename: true,
                                  sample: "Report.v2.final.pdf",
                                  explanation: "`.*` eats as much as possible – the match reaches the last dot. Only the extension remains."),
                RegexGuideExample(title: "Lazy: up to the FIRST dot", pattern: #"^.*?\."#, isRename: true,
                                  sample: "Report.v2.final.pdf",
                                  explanation: "With `.*?` the match already stops at the first dot."),
            ]),
        RegexGuideChapter(
            id: "anchors", title: "Start, End, Word Boundaries", symbol: "arrow.left.and.right",
            paragraphs: [
                "Anchors don’t match a character but a **position**. They let you say *where* something has to be.",
                "Especially important for file names: `$` is the end of the **whole** name – i.e. after the extension. If you mean “ends with _final”, you have to allow for the extension: `_final(\\.[^.]+)?$`.",
            ],
            table: [
                ("^", "start of the name"),
                ("$", "end of the name (after the extension!)"),
                ("\\b", "word boundary (between a letter and a non-letter)"),
                ("\\.[^.]+$", "the file extension: dot + everything without a dot up to the end"),
            ],
            examples: [
                RegexGuideExample(title: "Starts with IMG", pattern: "^IMG",
                                  sample: "IMG_0815.HEIC",
                                  explanation: "Only at the start – “My IMG.jpg” doesn’t match."),
                RegexGuideExample(title: "Only PDFs and Word files", pattern: #"\.(pdf|docx?)$"#,
                                  sample: "Contract.docx",
                                  explanation: "`docx?` means “doc, optionally with x”. The `$` makes sure it really is the extension."),
                RegexGuideExample(title: "Whole word “Test”", pattern: #"\bTest\b"#,
                                  sample: "Test Report.txt",
                                  explanation: "Finds “Test”, but not “Testament” or “Attest”."),
            ]),
        RegexGuideChapter(
            id: "groups", title: "Groups and Replacing with $1", symbol: "rectangle.3.group",
            paragraphs: [
                "Parentheses `( )` group something **and remember it**. The first parenthesis is group 1, the second group 2 and so on (counting the opening parentheses from the left).",
                "In the replacement, `$1` inserts the content of group 1, `$0` the whole match. This lets you keep, reorder or wrap parts.",
                "`(?:…)` groups without remembering – handy when you only need `|` or a repetition. `|` means “or”.",
                "Whatever is not part of the match stays unchanged. To rebuild the **whole** name, the pattern has to reach from `^` to `$`.",
            ],
            examples: [
                RegexGuideExample(title: "Keep the number, replace the rest", pattern: #"^IMG_(\d+)"#, replacement: "Vacation $1",
                                  sample: "IMG_0815.jpg",
                                  explanation: "`(\\d+)` remembers the digits as `$1`. The extension is outside the match and is kept."),
                RegexGuideExample(title: "Reorder a date", pattern: #"(\d{2})\.(\d{2})\.(\d{4})"#, replacement: "$3-$2-$1",
                                  sample: "Invoice 14.03.2025.pdf",
                                  explanation: "Day, month, year as groups 1–3, put back together as year-month-day – so the files sort correctly."),
                RegexGuideExample(title: "Swap artist and title", pattern: #"^(.+?) - (.+?)(\.[^.]+)?$"#, replacement: "$2 - $1$3",
                                  sample: "Beatles - Help.mp3",
                                  explanation: "Group 3 is the extension. Because the pattern covers the whole name, everything is rebuilt."),
                RegexGuideExample(title: "Put the match in parentheses", pattern: #"(19|20)\d{2}"#, replacement: "($0)",
                                  sample: "Vacation 2024.jpg",
                                  explanation: "`$0` is the whole match – here the year is put in parentheses."),
            ]),
        RegexGuideChapter(
            id: "lookaround", title: "Lookahead: Must / Must Not Follow", symbol: "eye",
            paragraphs: [
                "A **lookahead** checks what follows at a position without making it part of the match. `(?=…)` means “followed by …”, `(?!…)` means “NOT followed by …”.",
                "There is lookbehind too: `(?<=…)` “preceded by …” and `(?<!…)` “not preceded by …”.",
                "Typical trick for searching: `^(?=.*A)(?=.*B)` finds names that contain A **and** B – in any order. `^(?!.*copy)` finds all names **without** “copy”.",
            ],
            examples: [
                RegexGuideExample(title: "Contains Invoice AND 2025", pattern: "^(?=.*Invoice)(?=.*2025)",
                                  sample: "2025-01 Electricity Invoice.pdf",
                                  explanation: "Two lookaheads at the start – both must match somewhere in the name."),
                RegexGuideExample(title: "Everything except copies", pattern: "^(?!.*copy)",
                                  sample: "Picture.jpg",
                                  explanation: "Matches every name that doesn’t contain “copy”."),
                RegexGuideExample(title: "Number only if € follows", pattern: #"\d+(?=\s?€)"#,
                                  sample: "Receipt 45 €.pdf",
                                  explanation: "The € is not part of the match but has to follow directly."),
            ]),
        RegexGuideChapter(
            id: "pitfalls", title: "Common Pitfalls", symbol: "exclamationmark.triangle",
            paragraphs: [
                "**Forgot to escape the dot:** `.jpg` also matches “xjpg”, because `.` is any character. Correct: `\\.jpg$`.",
                "**Extension destroyed:** `^.*$` with the replacement “New” turns “Photo.jpg” into just “New” – without an extension. Take the extension along as a group: `^.*?(\\.[^.]+)?$` → `New$1`.",
                "**Too greedy:** `\\(.*\\)` in “A (1) B (2)” matches “(1) B (2)” in one piece. Better: `\\([^)]*\\)` – “opening parenthesis, anything except a closing one, closing parenthesis”.",
                "**All names the same:** If the replacement contains no `$` group and matches the whole name, all files get the same name. The assistant warns about duplicate names in that case.",
                "**Forbidden characters:** `/` and `:` are not allowed in macOS file names.",
                "**Literal $ in the replacement:** Write a real dollar sign as `\\$`.",
            ],
            examples: [
                RegexGuideExample(title: "Remove parentheses lazily", pattern: #"\s*\([^)]*\)"#, isRename: true,
                                  sample: "Movie (2019) Final (HD).mkv",
                                  explanation: "Each parenthesis is removed separately, the text in between stays."),
                RegexGuideExample(title: "Replace the whole name, keep the extension", pattern: #"^.*?(\.[^.]+)?$"#, replacement: "New$1",
                                  sample: "whatever.jpg",
                                  explanation: "Group 1 is the (optional) extension and is appended again."),
            ]),
        RegexGuideChapter(
            id: "recipes", title: "Recipes for File Names", symbol: "book",
            paragraphs: [
                "Ready-made patterns for common tasks. Take them over with “Try in the Workshop” and adapt them to your own names.",
            ],
            examples: [
                RegexGuideExample(title: "Photos from iPhones / cameras", pattern: #"^(IMG|DSC|DSCN|PXL)_?\d+"#,
                                  sample: "PXL_20250314_101530.jpg",
                                  explanation: "Typical prefixes of cameras and smartphones, followed by a number."),
                RegexGuideExample(title: "Rename screenshots",
                                  pattern: #"^Screenshot (\d{4}-\d{2}-\d{2}) at (\d{2})\.(\d{2})\.(\d{2})"#,
                                  replacement: "$1 $2-$3-$4 Screenshot",
                                  sample: "Screenshot 2025-03-14 at 10.15.30.png",
                                  explanation: "Takes date and time from the macOS name, shorter and sortable."),
                RegexGuideExample(title: "Recognize episodes", pattern: #"S(\d{1,2})E(\d{1,2})"#, replacement: "Season $1 Episode $2",
                                  sample: "Series.S01E05.mkv",
                                  explanation: "S01E05 becomes “Season 01 Episode 05”."),
                RegexGuideExample(title: "Make a leading number two digits", pattern: #"^(\d)(?=\D)"#, replacement: "0$1",
                                  sample: "7 Track.mp3",
                                  explanation: "A single digit at the start gets a 0 in front, so that 07 sorts before 10."),
                RegexGuideExample(title: "Remove “copy” and “(1)”", pattern: #"( copy( \d+)?| \(\d+\))(\.[^.]+)?$"#, replacement: "$3",
                                  sample: "Contract copy 2.pdf",
                                  explanation: "The addition right before the extension is dropped, the extension ($3) stays."),
                RegexGuideExample(title: "Several spaces to one", pattern: #"\s{2,}"#, replacement: " ",
                                  sample: "My    Document.txt",
                                  explanation: "Two or more spaces become one."),
            ]),
    ]
}
