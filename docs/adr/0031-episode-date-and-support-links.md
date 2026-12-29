# ADR 0031: The episode date and the support links

- Status: accepted
- Date: 2026-11-26
- Changed by: [ADR 0058](0058-the-tabs-settings-live-tab-pages-player-and-boost-sheet.md), which restates [ADR 0048](../archive/adr/0048-the-tabs-settings-pages-player-and-boost-sheet.md) and ADR 0040.
- Revised: 2026-12-06. Rules 17 and 18 add the play of a queue track (ADR 0036 §Manual boost, operator choice of
  2026-12-06).
- Bar: crosses repositories. Publisher ADR 0042 and ADR 0043 send the keys `pubDate` and `funding`, and they wait for
  this record to know where the app shows them. Without this record, an agent can put the date on the album line, or
  show the links as a list that pushes the buttons down.
- Changes: [ADR 0014](../archive/adr/0014-player-screen-with-boost-button.md) §Decision, the list of player screen items. The screen
  also shows the date line and the **Support links** button. The **Boost** button is larger.
- Operator choice, 2026-11-26: the date is a line below the album, with no label (option "Date A" of the mockups).
- Operator choice, 2026-11-26: the links open from a button in the button row. That button is not larger than the
  **Boost** button. The **Boost** button gets a larger size than before.
- Operator choice, 2026-11-26: **Support links** and **Boost** agree for the current track. When a segment has only
  funding links or only value routes, the other button stays visible but is not active. The orchestrator session
  relayed this choice. The source is `research_notes/music-feeds/funding-and-podroll.md` §Funding And Boost Stay In
  Step (musicindex-research commit `d9dd4cb`).
- Class: situational. Supersede this record when the display track gets the date or the links from a different
  source. Also supersede it when the player screen changes its track lines or its button row.
- Related:
  - Publisher ADR 0042 (`~/build/musicindex-live-publisher/docs/adr/0042-an-episode-sends-its-publication-date.md`):
    an episode sends `pubDate` in the display state only.
  - Publisher ADR 0043 (`~/build/musicindex-live-publisher/docs/adr/0043-the-display-state-carries-the-funding-links.md`):
    the display track carries `funding`.
  - Relay ADR 0013 (`~/build/musicindex-live-relay/docs/adr/0013-the-optional-keys-of-the-display-track.md`) §The Form
    Of `pubDate` and §The Form Of `funding`: the relay refuses a key that does not have its form.
  - musicindex ADR 0100: the website shows the label of a link as its text. With no label, it shows the host name.
    It shows only `http` and `https` links.
  - [ADR 0019](0019-album-in-the-display.md): the album line. The date line is below it.
  - [ADR 0047](0047-boosts.md): the boost sheet. This record changes only the size of the **Boost** button.

## Context

- On 2026-11-26, the operator asked for two new items on the player screen. They are the publication date of an
  episode and the funding links of the track that plays.
- The publisher sends `pubDate` for each segment of an episode file: each chapter, each gap and the part after the
  last chapter. A song, a jingle and a Mixxx track have no `pubDate` key (publisher ADR 0042).
- `pubDate` has the form `YYYY-MM-DD`, for example `2026-11-12` for Homegrown Hits episode 158. It is a calendar day
  with no time and no time zone (relay ADR 0013).
- `funding` is an array of 1 to 3 objects. Each object has a `url` (`http` or `https`, up to 512 characters) and an
  optional `label` (up to 128 characters). A track with no link has no key (publisher ADR 0043, relay ADR 0013).
- The live value payload does not get `pubDate` or `funding`.
- The operator selected the positions from six phone mockups on 2026-11-26.

## Decision

### The display track

1. `TrackDisplay` decodes the optional `pubDate`. A string with the form `YYYY-MM-DD` gives the date when the day
   exists in the Gregorian calendar. A missing key, a value that is not a string and each other string give no
   date. The decode never makes the state invalid.
2. `TrackDisplay` decodes the optional `funding`. It keeps each entry that has a `url` with the scheme `http` or
   `https` and a host. It keeps the `label` of an entry when the label is a string that is not empty. It ignores
   each other entry, and each entry after the third. A missing key, a value that is not an array and an array with
   no kept entry give no links. The decode never makes the state invalid.
3. The date and the links come from the relay track only. A track from the ICY title has no date and no links.
4. The date and the links are not part of the ICY key (ADR 0011, ADR 0024).
5. The app does not read the date or the links from the live value payload.

### The date line

6. `TrackLines` has an optional date. The player screen shows it below the title of the show, on one line, in a smaller
   secondary style than the album.
7. The line has the date only, with no label. The app formats the day in the medium date style of the iPhone
   language, for example "Nov 12, 2026". The format uses the Gregorian calendar in UTC, so the shown day is the day
   of `pubDate` in each time zone.
8. The accessibility label of the line is "Publication date" and the date (musicindex `docs/glossary.md` at
   `708daf9`, row "Publication date").
9. Now Playing and the lock screen do not show the date.

### The Support links button

10. The button row has three buttons in this sequence: the AirPlay route button, the **Support links** button and
    the **Boost** button.
11. The **Support links** button shows a link icon. It has the same size as the AirPlay route button. Its
    accessibility label is "Support links" (musicindex `docs/glossary.md` at `708daf9`, row "Support links").
12. The button is active only when the track that the listener hears has one link or more. It does not go away when
    it is not active, so the button row does not move.
13. The **Boost** button is larger than the other two buttons. The other two buttons are not larger than the
    **Boost** button.
14. A tap on the **Support links** button opens a sheet with the title "Support links". The sheet keeps the links of
    the moment that it opened, the same as the boost sheet (ADR 0047 §Manual boost).
15. The sheet shows one row for each link, in the sequence of `funding`. A row with a label shows the label and,
    below it, the host name. A row with no label shows the host name only.
16. A tap on a row opens the URL in the default browser of the iPhone. The app does not load the URL itself.

### The button states

17. The states of **Boost** and **Support links** come from one display state. That state is the relay track that
    ICY sync selected, with its value block. While a queue track plays, the state is the play of that track, and
    **Support links** is not active. The lib call `infoMenuSupportLinks` holds the rules for the links (musicindex
    ADR 0117 R-CORE-1). `TrackActions` in `RainbrookCore` gives the inputs of the call.
18. **Boost** is active only when ADR 0047 §Manual boost gives a payable payload for that track or that play. **Support links**
    is active only when that track has one link or more and its value block did not end (ADR 0028). Thus one
    button can be active while the other is not.
19. `BoostModel` publishes the two states in one value. A track change thus changes the two buttons in the same
    update.
20. The links come only from the `funding` key of that display state. The app makes no feed request for links. A
    later source of links must give them to the same display state, or a new record must change this rule.

## Options

- **The date on the album line ("Date B").** The screen keeps three lines, and the lock screen can show the date.
  But the line can be cut short, because it shows one line only.
- **The date with the label "Published" ("Date C").** The label makes the meaning clear. But it is a new shown word
  that needs a glossary row first, and the date form is clear without it.
- **The links as a list below the buttons ("Links A").** The links are always visible. But the list makes the
  artwork smaller, and it moves the buttons when a track has links and the next track has none.

## Consequences

- An episode shows four track lines. A song shows three lines, or fewer, as before.
- The button row has the same layout for each track. Only the active state of **Support links** changes.
- The larger **Boost** button needs a new size in `PlayerView`. The visual check of ADR 0014 for the **Boost**
  button stays open.
- Rule 2 ignores the case of the scheme, the same as the relay. Thus the app keeps each link that
  the relay accepts.
- The relay and the publisher send `pubDate` and `funding` on 2026-11-26. A missing key gives no date and no links,
  so the app also works with a relay that does not send them.

## Invariants

These rules apply while this decision is current.

- Rules 1 to 7 and 12. `TrackDisplayTests` (`testDecodesPubDate`,
  `testPubDateThatIsNotADayGivesNoDateAndKeepsTheState`, `testDateFormatGivesTheSameDayInEachTimeZone` and the
  funding tests) and `TrackLinesTests` (`testSelectGivesTheDateTextOfTheRelayTrack`, `testICYTrackHasNoDate`)
  enforce them.
- Rules 17 and 18. `PlayerScreenModelTests` enforces them:
  `testRoutesWithNoFundingGiveBoostOnAndSupportLinksOff`,
  `testFundingWithNoPayableRoutesGivesSupportLinksOnAndBoostOff`, `testTrackChangeChangesBothStatesInOneValue`,
  `testEndedValueBlockTurnsOffBothButtons` and `testNoTrackGivesBothButtonsOff`.
- Rules 19 and 20. Manual check: examine `BoostModel.updateActions` and make sure that only `decodeTrackDisplay` of
  `musicindex-relay-client` sets `funding`. A test cannot examine the iOS app target on Linux.
- Rules 10, 11, 13, 15 and 16 describe the view. Manual check: open the app on an iPhone while an episode with links
  plays. A test cannot examine the SwiftUI view tree on Linux.

## Acceptance criteria

### Mechanical

- `TrackDisplay` gives the date for `"2026-11-12"`, and no date for `"2026-02-30"`, `"2026-11-12T00:00:00Z"`, a
  number and a missing key. The state stays valid in each case.
- `TrackDisplay` keeps an `https` entry with a label and an `http` entry with no label. It ignores an `ftp` entry, an
  entry with no host, a fourth entry and a `funding` value that is not an array.
- A track from the ICY title has no date and no links.
- The date format gives the day `12` for `2026-11-12` with the time zones `Pacific/Kiritimati` and `Pacific/Pago_Pago`.
- The player screen model exposes the date text, and `nil` for a track with no date.
- The player screen model exposes the support links with the shown text: the label, or the host name with no label.
  It exposes the button as not active for a track with no links.
- `scripts/check.sh` passes.

### Visual

A person must examine these items on an iPhone, after the relay and the publisher deploy their changes. Report each
item as open until a person completes that check.

The operator completed each item on an iPhone with build `e42763d` on 2026-11-26.

- While an episode plays, the date shows below the title of the show, for example "Nov 12, 2026". While a song plays, no date
  line shows.
- The button row shows AirPlay, **Support links** and **Boost**, in that sequence. The **Boost** button is the
  largest of the three.
- **Support links** is active while a track with links plays, and not active while a track with no links plays.
- A tap on **Support links** opens the sheet. Each row shows the label or the host name. A tap on a row opens the
  link in the browser.
