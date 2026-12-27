# Live push task 002: The bells, the Settings page and the notification texts

- Decision: musicindex ADR 0172 R-PUSH-7 and R-PUSH-11 (`../../musicindex/docs/adr/`). The mockup is
  `../../musicindex-research/research_notes/ui-design/mockups/live-reminders/iphone.html`, frames 2 to 9.
- The shared logic is in musicindex-lib `a666786`.
- Before this task: [task 001](live-push-task-001-choices-and-registration.md) gave the choices and the registration.

## Goal

A listener can start the push of a show with a bell in the Live tab. The Settings page
**Notifications** has a switch for the stations and a switch for the artists.

## Requirements

1. New file `Rainbrook/LiveBell.swift` with the view `LiveBellButton(feedGuid:title:group:)`. It reads
   `PushDriver.shared.model.bell(feedGuid:)`. With `nil`, it shows nothing.
   - The glyph is `bell` when off, in the secondary color. It is `bell.fill` when on, in the accent color. The glyph has 20 points and scales with the
     text size. The target is 44 x 44 points or more. The button style is `.borderless`.
   - A tap calls `setBell(feedGuid:on:group:title:)` with the opposite state. When the result is true and the bell changed to on,
     it calls `UndoCenter.bellOn(...)`. A change to off shows no pill. A second tap has no effect while the first one
     waits.
   - VoiceOver reads it as a switch with the name `pushBellLabel(title:language:)` of the crate. Use
     `accessibilityRepresentation` with a `Toggle`.
2. `LiveStationAddRow` shows the bell between the play glyph and **Add**. The title is `row.feedTitle ?? row.title`,
   because the bell is for the feed. The rows of `LiveItemsSection` with `showsAdd` false get no bell.
3. The third line of an upcoming row is `startTimeText(start:language:)` of the crate. A new function in
   `Rainbrook/Core/` makes the `StartTime` from the start, the present time, a locale and a time zone:
   - `clock` uses the template `jmm`, and `date` uses `EEEdMMM`. Move the private `dateText` of `PageHeaderText` into a
     shared internal function, and use it. Do not copy it.
   - The UTC offset is that of the time zone at each of the two times.
   - The line is 15 points semibold (`.subheadline.weight(.semibold)`) in the primary color. The row grows with
     its lines. A `TimelineView(.everyMinute)` around the line keeps "in 40 min" correct.
   - The text has no year. This applies to each upcoming row, also in **My Stations**.
4. `UndoPills.bellOn(...)` sends `PillEvent.bellOn(undo:title:time:nowMs:)` with a number from `nextUndo`.
   `UndoEnd.putBack` gives `.putBack(.bell(feedGuid:group:title:))`, a new case of `ActionMessage.Undo`. `UndoCenter` then calls
   `setBell` with `on: false`. The end of a bell undo gives no `discard`. Thus `UndoPills` removes the data of a bell when its pill
   is no longer the pill in the view and its undo did not run. A pending removal keeps its data.
   `UndoCenter.bellOn` uses the same time selection as `removed` (VoiceOver).
5. `StationsSection.stationRow`: a station from a feed has the second line "From a feed". A typed station has its full
   stream URL there, on one line, with the middle cut when it is too long. The label ends with the play glyph of
   `LiveItemLabel` (`play.fill`, secondary, hidden for VoiceOver) when `canPlay` is true. A station from a feed then has
   `LiveBellButton`, before the ⋯ menu. The checkmark, the live dot, "Off air", the failure text, ⋯, the footer and the swipe stay.
6. `SettingsRoot` gets the kind `notifications`: title `appText("Notifications")`, no value, symbol `bell`, tile
   `ColorTokens.accent`, accessibility ID `settingsRow-Notifications`. It is alone in a new group between the group of **Show explicit content** and
   the group of **Wallet**. `SettingsRootTests` gets the new order.
7. New file `Rainbrook/NotificationsSettingsView.swift`, opened by the row. Use `LibrarySettingsView` as the example.
   - Two toggles, `appText("My stations")` and `appText("Artists I follow")`. They read `view.stationsOn` and
     `view.artistsOn`, and call `setStations` and `setArtists`. After a refusal, the toggle must go back to off on the
     screen, also when the model value did not change. The toggles have the IDs `notificationsStations` and
     `notificationsArtists`.
   - With `view.nodeHasPush` false, the text "This node sends no notifications." shows above the toggles, and the two
     toggles are disabled.
   - The text "Rainbrook sends a notification when a show goes live. The node keeps an address of this phone and the
     shows that you select. When you turn all of them off, the node deletes them." is the footer of the last section.
   - The list **Shows with the bell on** shows `PushView.bells` below the two toggles, also with no push. Each row has the
     title and **Remove**, which calls `removeBell(feedGuid:)`. It clears the stored choice, and the two switches
     control the show again (Operator choice, 2026-12-27). With no bell on, the title of the list does not show. The
     footer is then below the toggles.
   - `PushModel` asks for the permission only for a change to on. Thus **Remove** works with the permission off.
8. The catalog gets four keys that no source uses, because iOS reads them for a push. Give `scripts/check-strings.py` a
   constant with these keys and their English texts. The script then keeps them, adds their English text with `--update`,
   and reports an error when one of them is missing or has a different English text. The comment names musicindex ADR 0172 R-PUSH-10 item 10.

   | Key | English | French |
   | --- | --- | --- |
   | `push.live.title` | %@ is live | %@ est en direct |
   | `push.live.body` | %@ | %@ |
   | `push.live.body.untitled` | Live now | En direct |
   | `push.code.body` | Open Rainbrook to finish the notification setup. | Ouvrez Rainbrook pour terminer la configuration des notifications. |

   For the other French texts, use `../../musicindex/docs/glossary.md`
   lines 470 to 481. Use a `fr-CA` text only where it is different. Then run
   `scripts/check-strings.py --update` and `scripts/build-strings.sh`.
9. Fixed data for the UI tests: the launch argument `-RainbrookUITestLiveReminders` (`UITestLaunchData.liveRemindersArgument`).
   - `UITestIndexHTTP` answers `/v1/live-items` with the shows of the mockup: "Needle & Pine" (feed "Cedar Signal") and
     "Side Street Stereo" (feed "Juniper Room Radio") live, and three upcoming shows: "Homegrown Hits" (feed "Homegrown Hits Radio") 40 minutes from now,
     "The Sunday Groove" (feed "Maple Loft Radio") tomorrow at 18:00, "Midnight on Vinyl" (feed "North Window FM") 6 days from now at 21:00.
     It makes the times from the present time and the local time zone. It also gives the services with a push base on the `.invalid` host.
   - `UITestLaunchData.reset` adds a station from the feed "Cedar Signal".
   - `PushDriver` uses a fixed `PushHTTP` in a debug build with this argument. It answers the key request with the
     bundle ID as `apns_topic`, and each other request fails. The system permission stays the real one.
   - Without the argument, the present screens do not change.
10. New `UITests/RainbrookUITests/LiveRemindersUITests.swift`, with `PlayerLineUITests` as the example. It opens **Music** and finds a bell between Play and
    **Add**, opens **My Stations** and finds "From a feed", and opens Settings, then **Notifications**. It takes a screenshot
    of each screen with `XCTAttachment`. Add each new file to the Xcode projects in the same way as the present files, when they need it.
    In `AccessibilityAuditBaseline.swift`, the element `test-station.invalid` changes to `https://test-station.invalid/stream`.

Each new text goes through `appText` or a SwiftUI literal, as `scripts/check-strings.py` requires. Do not write a push event, address or message in a log
(R-PUSH-9 item 7). Do not change ADRs, `AGENTS.md` or `docs/adr/0047-boosts.md`.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Push model | reuse | Rainbrook/Core/PushModel.swift | It has the state and the changes of each bell and switch. |
| Undo pills | extend | Rainbrook/Core/UndoPills.swift | They get the pill of a bell. |
| Undo center | extend | Rainbrook/UndoCenter.swift | It puts a bell back. |
| Live rows | extend | Rainbrook/LiveView.swift | They get the bell and the start time. |
| Station rows | extend | Rainbrook/StationsSection.swift | They get the second line and the bell. |
| Date format | extend | Rainbrook/Core/PageHeaderText.swift | Its private format function becomes shared. |
| Settings root | extend | Rainbrook/Core/SettingsRoot.swift | It gets one row. |
| String check | extend | scripts/check-strings.py | It keeps the keys that only iOS reads. |
| UI test data | extend | Rainbrook/Core/UITestIndexHTTP.swift | It gets the live rows and the push base. |
| Bell | new | Rainbrook/LiveBell.swift | Searched Rainbrook/LiveView.swift, Rainbrook/StationsSection.swift and Rainbrook/FollowsModel.swift. No button shows a switch state as a glyph. |
| Notifications page | new | Rainbrook/NotificationsSettingsView.swift | Searched Rainbrook/LibrarySettingsView.swift and Rainbrook/SettingsView.swift. Each page has its own file. |

## Session Choices

Each choice is open for the operator.

- The bell and its pill name the feed, because the push is for the feed (R-PUSH-7 item 2). The mockup has the feed title
  in some rows and the item title in others.
- **Add** gives the new station the feed title. Before this task, it gave the title of the live item. The mockup shows
  the feed title in **My Stations**, and the bell of the station then has the correct name. A stored station keeps its
  name.
- The checkmark of the selected station and the ⋯ button stay in the row of **My Stations**. The mockup shows neither.
- With no bell on, the page does not show the title **Shows with the bell on**. No frame shows an empty list.
- VoiceOver reads a row of the list as one button with the show title and "Remove". The mockup has the spoken name
  "Remove notifications for Homegrown Hits", and no record owns that text.

## Open point

**Undo** of a bell pill calls `setBell` with `on: false`. This stores an "off" that is stronger than the switches, also
for a show that had no stored choice. musicindex-lib gets an event that puts back the choice from before the tap. The
call is in one location, in `Rainbrook/UndoCenter.swift`.

## Mechanical acceptance criteria

Tests in `Tests/RainbrookCoreTests/` prove items 1 to 5. A person or an agent runs the script for item 6. The gate is `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`.

1. The `StartTime` has the correct clock, date and offsets, also across a change to summer time. The three forms of the
   text are correct in `en-GB` and `fr`.
2. A bell pill has the title, and its undo gives `.putBack(.bell(...))` one time. A new bell, a removal and an Up Next pill end the bell undo.
   A pending removal keeps its undo after a bell pill.
3. The Settings root has the row and the groups in the correct sequence.
4. The fixed answers give the five live rows and the push base only with the argument.
5. `PushModel` removes a bell with the permission off, and it shows no permission question. After **Remove**, the switch
   controls the show again. A bell that is off stays stronger than the switch.
6. `scripts/check-strings.py` gives no error, and gives an error when a push key is absent.

## Visual acceptance criteria

The screens agree with frames 2 to 9 of the mockup, in the light and the dark appearance and with a large text size.
