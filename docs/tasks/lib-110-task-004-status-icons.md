# Library Pin 110a0a3 Task 004: The Status Icons And The Play Button Of A Live Row

musicindex ADR 0179 R-LIBRARY-1 item 4, R-LIBRARY-2, R-CHECK-1 and R-FOLLOW-1 own the icons. musicindex ADR 0140 R-LIVETAB-5 item 10 owns
the **Play** button. Read these rules first, and read `/home/citizen/.agents/skills/asd-ste100/SKILL.md` before you write a comment.

- `/home/citizen/build/musicindex/docs/adr/0179-*.md`
- `/home/citizen/build/musicindex/docs/adr/0140-*.md`, the rules R-LIVETAB-3 and R-LIVETAB-5

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Library state | extend | Rainbrook/Core/DownloadQueue.swift | It gives the symbol of each state. |
| State icon | extend | Rainbrook/ListControls.swift | `LibraryStateIcon` draws the icon column of the rows. |
| Follow control | extend | Rainbrook/Core/ItemRow.swift | `FollowControl.symbolName` gives the two symbols. |
| Page menu glyphs | extend | Rainbrook/Core/PageMenuGlyph.swift | It gives the glyph of the Follow entry. |
| Round Play button | reuse | Rainbrook/FeedLiveRowView.swift | `RoundLiveButton` is the button of R-LIVETAB-5 item 7. |

## Work

1. The symbol of `.inLibrary` is `square.stack.fill` in each place. `pageSymbol` is then equal to `symbol`, so delete `pageSymbol` and the code that
   only it needs.
2. In a Library list, a row with the state "In the Library" shows no icon.
   - The Library lists are the segments of the tab **Library** (also **New**, where a row has the slot), the Library page of a show, the page of a private
     release and the page of a personal playlist. The page of a public release is not a Library list.
   - The empty slot keeps its width, so the icons of the list stay in one column. It has no tap and no spoken word. ⋯ opens More.
   - Each other state shows its icon, also the plus. A tile of a Library list follows the same rule, with no space for the icon.
   - Outside the Library lists, also in **In your Library** of Search, the Library sign shows with its tap.
   - Put the rule in one function of Core that a test can call. Give the fact "this is a Library list" one time for each list, for
     example in the environment.
3. `FollowControl.symbolName`: **Follow** is `person.badge.plus` in the usual color, and **Following** is `person.fill` in the accent color.
   - The words, the taps and the spoken labels do not change.
   - In a ⋯ menu, the glyph has the text color of the menu. The entry of a followed artist shows `person.fill` and the word **Following**.
     The filled person replaces the check mark of the menu, so the entry is not a `Toggle`. Give VoiceOver the word of the state.
4. No other check mark changes: the current entry of a menu or a setting, the marks of **Select**, the **Added** state of the Live tab, and
   "Played".
5. `LiveItemLabel` and `LiveItemPlaybackRow`: a live row of a followed feed in **My Stations** and a row of the Live section of an artist page
   show `RoundLiveButton` at the end when the item is live now and has a stream. The gray triangle goes out, and so does `LivePlayGlyph`.
   - The button is its own control, with the spoken name that `RoundLiveButton` gives. The tap on the row stays as it is now.
   - One row must not read its title two times as two equal Play buttons. If the tap on the row and the button do the same, VoiceOver
     gets one control.
   - A row with no stream, an upcoming row and a **Recently live** row have no button.
6. Update the tests and the UI tests that read these symbols or labels. Delete a test only when its rule went out.

## Choices of the main session

- A release in rows of the Library gets ⋯, and its arrow goes out. Before, the state icon opened **More**, and the empty slot
  has no tap. musicindex ADR 0179 R-LIBRARY-1 item 4 says that ⋯ of the row opens **More**. A tile has a long press for **More**.

## Acceptance criteria (mechanical)

1. A Core test gives the symbol of each state, in agreement with the table of ADR 0179 R-LIBRARY-2.
2. A Core test gives "no icon, no tap, no word" for the state "In the Library" in a Library list, and the sign in each other list. Each other
   state has its icon in the two kinds of list.
3. A Core test gives the two follow symbols and the glyph of the menu entry for the two states.
4. No file in `Rainbrook/` contains `pageSymbol` or `LivePlayGlyph`.
5. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

## Acceptance criteria (visual, the main session examines them on the simulator)

1. Each SF Symbol draws: `square.stack.fill`, `person.badge.plus` and `person.fill`.
2. In a Library list, a saved row with no download has an empty slot, and the icons of the other rows stay in one column.
3. The live rows of **My Stations** and of an artist page show the round button, at the default text size and at an accessibility text size.

## Rules for the delegate

- Keep the change small where a small change is sufficient. Add no option that no row uses.
- Do not commit, push or stage. Leave the change in the working tree and report it.
- Do not change `docs/` or `AGENTS.md`. The main session changes them.
- Put no file larger than 100 MB in `/tmp`. Delete your temporary files at the end.
