# Live Look Task 004: Music Rows Have The Look Of Podcasts Rows

Status: complete. C1 to C4 passed on 2026-12-31. The visual criteria passed on x86sim and are open for the operator.

## Source

- Sender: the orchestrator session, 2026-12-31. It relayed an operator report from an iPhone with build `f3f3bdf`.
- The rule is in musicindex `9a895bf` and `082810c`.

## Owning Records

- musicindex ADR 0140 R-LIVETAB-3 item 3 and R-LIVETAB-5. musicindex ADR 0179 R-CHECK-1 item 5.
- ADR 0058 item 82 gives the rule for this app.

## Goal

The segments **Music** and **Podcasts** of the Live tab show their rows with one layout.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Live row with icons | reuse | Rainbrook/LiveView.swift | `iconRow` of `LiveStationAddRow` has the layout of the rule. |
| Route of a feed | reuse | Rainbrook/Core/BrowserRoute.swift | `feed(feedGuid:title:group:)` gives a release page for the group `music`. |
| Tests of the Live rows | extend | Tests/RainbrookCoreTests/LiveItemLinesRuleTests.swift | It has the tests with crate rows. |
| Accessibility baseline | extend | UITests/RainbrookUITests/AccessibilityAuditBaseline.swift | It lists the issues of the screen `live-reminders-music`. |

## Design

1. In `Rainbrook/LiveView.swift`, **Music** uses the row that **Podcasts** uses. Delete `wordRow`, `showsIcons` and the
   case `words`. Give the enum only the cases that stay, with correct comments.
2. The early cover reads of **Music** use the artwork width of 56 points, as **Podcasts** does. **My Stations** keeps 44.
3. The release name is a link to the release page. The row gives `feedGuid` and `group`.
4. The rows with `playOnly` do not change. Their gray triangle is an open point of musicindex ADR 0140.
5. ADR 0058 item 82 states that the two segments have the look of R-LIVETAB-5. The sentence "**Music** keeps the words."
   goes out. Correct the same statement in `AGENTS.md`,
   and remove the open point on the word **Added** there.
6. The UI tests that open **Music** find the new controls. The baseline of `live-reminders-music` loses each issue that
   does not occur now. A new issue is a defect. Report it, and do not add it to the baseline.

7. The rows of **Music** are taller, so the mini player covers other rows of the test data. The baseline gets a COVERED line
   for each covered text. The test sets the time zone, because the length of the start time changes the row height.
8. At an accessibility text size, the list can cut the start time to one line. `LiveRowTime` asks for its full height.

## Mechanical Criteria

1. C1: a test in `RainbrookCoreTests` takes a crate row of **Music** and a crate row of **Podcasts**, each in **Live now**
   and in **Starting soon**. `BrowserRoute.feed` gives the release page for Music and the show page for Podcasts.
2. C2: no code of the app contains `wordRow`, `showsIcons` or `LiveRowControls.words`.
3. C3: the UI tests of the Live reminders pass on the simulator.
4. C4: `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

## Visual Criteria

An agent examines these on the simulator at the default text size and at one accessibility text size. The operator
examines them on the iPhone.

1. A row of **Music** has the same layout as a row of **Podcasts**. Its title uses the full text width.
2. A feed in **My Stations** shows the check mark in the accent color. No row shows the word "Added".
3. A tap on the release name opens the release page and starts no playback.
4. **My Stations** does not change.

## Limits For The Delegate

- Read `/home/citizen/.agents/skills/asd-ste100/SKILL.md` before you write prose or a comment.
- Do not commit, stage or push. Leave the change in the working tree and report each changed file.
- Delete only your own temporary files, each by its full name. Do not use a wildcard in a delete command.
- Do not run a simulator. The main session does C3 and the visual checks, and it runs the full gate again.
