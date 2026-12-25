# Language task 001: The app text moves to a String Catalog

- Decision: musicindex ADR 0162 R-LANG-1 to R-LANG-8, and musicindex ADR 0163 R-DATE-1.
- Source: messages from the orchestrator session on 2026-12-24.
- Status: the code is complete, 2026-12-24. The checks of the section "Open checks" remain.
- Operator choice, 2026-12-24, through the orchestrator session: xtool does not compile a String Catalog. The
  repository thus has the catalogs in `Rainbrook/` and the compiled `.lproj` folders in `Configuration/Localization/`.
  The catalogs are the only source. The gate compiles them again and fails when a folder is different.
- Operator choice, 2026-12-24: "Track" is "Piste" and "Song" is "Morceau" in `fr` and `fr-CA`.
- Operator choice, 2026-12-24: `fr-CA` is a separate language, and only its differences have a source. "Playlist" is
  "Playlist" in `fr` and "Liste de lecture" in `fr-CA`. "Scan" is "Scanner" and "Balayer". "Podcast" is "Podcast" and
  "Balado".
- Test, 2026-12-24, simulator with iOS 27.2: an app with one `fr-CA` text showed the English key for each other text,
  also with `fr` as the second language of the system. `fr-CA` in a catalog must thus be complete.

## Goal

Each text that the app owns comes from `Rainbrook/Localizable.xcstrings`. French is the first language, and Quebec French
(`fr-CA`) is the second.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Text function | new | Rainbrook/Core/AppText.swift | Searched Rainbrook/, Tests/ and ~/build/musicindex-lib on 2026-12-24. No code reads a translated text. |
| Guard and compile script | new | scripts/check-strings.py | Searched scripts/ and ~/build/musicindex-lib on 2026-12-24. No script reads a String Catalog. |
| Gate | extend | scripts/check.sh | It runs the guard and compares the compiled folders. |
| App labels | extend | Rainbrook/Core/SettingsRoot.swift | It and the other files of `Rainbrook/` keep their labels. Each label now comes from the catalog. |

## The Forms Of A Text

`python3 scripts/check-strings.py` finds the incorrect texts. It does not find a text of one word in a `String`.

1. The key is the English text. A literal in a SwiftUI call stays as it is, for example `Text("Save")` or
   `Text(on ? "On" : "Off")`. SwiftUI reads the catalog.
2. Each app text in a `String` uses `appText("Save")`. Examples are an enum label, a parameter of an app view, an
   error message, and the literal after `??` in a SwiftUI call.
3. A text with a value uses places: `appText("No results for %@.", query)`. Two or more values use `%1$@` and `%2$@`.
   In a SwiftUI call, use `Text(appText("No results for %@.", query))`. A string interpolation is not permitted.
4. A text with a count uses `appText("%lld attempts", count: part.attempts)`. The key has the plural form. The catalog
   has the form for one. With more values, the key is `%1$lld methods available in %2$@`, and the values follow the
   count. Delete each plural that the code selects.
5. One message has the full text. Do not join parts of a sentence with `+`, an interpolation or a separator.
   A list of independent facts with " · " between them can stay, for example an artist, a year and a count.
6. An English text with two meanings has a context: `appText("Show", context: "podcast")`.
   The unit after a number field is `unitWord(appText("%lld|sats", count: n))`. The code shows the word after `|`,
   because the string compiler refuses a plural form with no number.
7. Code never compares a displayed text, and an identifier never contains one. Use an enum or a stable word.
   Each existing `accessibilityIdentifier` keeps its present value, because the UI tests read it.
8. Do not translate log lines, diagnostics report text, text from a server or a feed, query field names, launch test
   data, and the app name. End the line of a log text that the guard reports with `// Log text`.
9. A date or a number that the app formats uses `appLocale`, not `.current` or a fixed locale.

## Acceptance criteria

Mechanical:

1. The guard finds no error. It fails when a source key has no catalog text, when a catalog key has no use, and when
   `fr` has no text for a key. It also fails when `fr-CA` is not `fr` plus `Configuration/fr-CA.json`.
2. `AppTextTests` (Linux) pass. The view model tests keep their English texts.
3. `scripts/check.sh` passes. A changed file in `Configuration/Localization/` makes it fail.
4. In the simulator with the languages `fr` and `fr-CA`, the app shows French labels, French usage texts and French App Intents.

Visual (a person):

1. A person who reads French examines each text.
2. On a real iPhone in French, the labels fit, and the Shortcuts app shows the French titles.

## Open checks

1. The simulator showed the labels of English, `fr` and `fr-CA`. The camera and local network prompts and the App
   Intents in French were not shown. The built app has their texts in `InfoPlist.strings` and `AppShortcuts.strings`.
2. The two visual criteria above. A reader from Quebec examines `fr-CA`.
3. Operator check: in the Settings root, the French values of "Auto-download on" and "Auto-boost on" are only
   "Activé", and the "off" values are only "Désactivé". The full texts did not fit in their rows. The orchestrator
   selected the short values on 2026-12-24.

## The Texts Of musicindex-lib

- The binding is musicindex-lib `d4f48c3`. Each boost text function gets `appLanguage`, the full tag of the labels.
- `CountUnit` of the binding replaces `ActionUnit`. The app words for the payment path are deleted, because
  `boostHistoryPathText` gives the full text.
- The saved queue keeps a name for the lists of the Library and of Search (`Rainbrook/Core/QueueContextTitle.swift`).
  The app shows the text in the language of the labels. The title of a release or of a playlist is data.

## Known limits

- The French texts of musicindex-lib (from `c481ec8`, changed in `525217c`, `5a95ccf`, `c865558`,
  `8b7b59d`, `be8b444` and `06b5e66`) are a draft that no French reader examined.
- A queue that an earlier version saved keeps its title in the language of its start.
