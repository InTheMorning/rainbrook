# The browser, the queue and on-demand playback: phase plan

- Status: in progress, 2026-12-04. Wave 1 to wave 3 and wave 4 step A have code. Wave 4 step B runs. The packets of the later waves are written after the review
  of the wave before them, because they use its API.
- Decision: this plan does not make rules. These records own them:
  - [ADR 0037](../adr/0037-the-musicindex-browser.md): the browser, the follows and the sources of a context.
  - [ADR 0034](../adr/0034-the-playback-queue.md): the queue.
  - [ADR 0035](../adr/0035-transport-seek-and-the-hls-window.md): the transport and the seek of an on-demand item.
  - [ADR 0036](../adr/0036-boosts.md) §Auto-boost of an on-demand item, §The value of an on-demand item,
    §Overrides and §The signals.
- Review: [browser and queue review checklist](../reviews/browser-and-queue-review-checklist.md).
- Before: the [auto-boost scope plan](auto-boost-scope-plan.md). Wave 5 extends its Auto-boost screen.

## Goal

The listener opens the app on the **Live** tab and sees the live items of the artists, playlists and curators that
the listener follows. The listener can search musicindex, follow, open an album or a playlist and play it. The
tracks play from a queue with **Up Next**. Each track gets the transport of ADR 0035 and the auto-boost of
ADR 0036, with an override for each target.

## Non-goals

- No episode. ADR 0037 §The sources of a context item 4 puts the episode out of this phase. Thus some parts of
  ADR 0035 and ADR 0036 wait for a subsequent plan:
  - the songs of an episode, the song list and **Forward 30 s**
  - the switches **Songs in podcast episodes** and **Episodes without songs**
  - the override targets episode and show
- No RSS read. The browser reads only the stophammer JSON API (ADR 0037 §The data source).
- No push notice, no sync of the follows, and no setting for the base URL (ADR 0037).
- No change in stophammer, the relay or the publisher.

## Assumptions

- The live node runs stophammer ADR 0120, so a live item row gives `enclosure_url`. Until that deploy, a live item
  shows with no **Play** (ADR 0037 §Consequences).
- Inference: `GET /v1/feeds/{guid}/tracks/{track_guid}?include=payment_routes` gives the recipients of a track.
  Stophammer `docs/API.md` lists `payment_routes` as an include option of that route (line 2174). Wave 5 checks this
  against a real answer, and names the route as ADR 0036 §The value of an on-demand item item 5 asks.
- The glossary gives a row, or an entry in "Shown Words With No Row", for each shown word before its screen ships
  (musicindex ADR 0087 R-WORD-13). The words of ADR 0034 and ADR 0035 have entries (musicindex commits `78d20a0` and
  `1ff7d96`). Of the browser words, only **Follow** and **Following** have entries (musicindex commit `0ccdec8`).

## Affected modules

| Module | Change |
| --- | --- |
| `RainbrookCore` | The API client and decoders, the follows, the Live tab model, the context model, `PlaybackQueue`, the on-demand sources of `TransportModel`, `PlayedAudio` and the overrides. |
| App target | The tabs and the mini player, Search, Live, Library and the pages, the on-demand player path in `RadioPlayer`, the queue screen, the seek bar, the override sheet and the auto-boost line. |
| Assets | A copy of `tokens.json` and its check, for the live dot (ADR 0035 §Open points). |
| Documents | The status lines of ADR 0034 to ADR 0037, the ADR index, `AGENTS.md`, the architecture overview and the device checks of the runbook. |

## Sequence

Each Core task runs on Linux with tests. Each app task needs the iOS build and a person for its visual criteria.
A maximum of two ChatGPT runs at the same time. Two tasks never change the same file at the same time. The main
session adds each new file to `Rainbrook.xcodeproj/project.pbxproj` at the commit, so the tasks of one wave do not
share that file. The tasks of one step of wave 4 change different files. A step starts after the
commit of the step before it.

| Task | Wave | Owner ADR | Depends on |
| --- | --- | --- | --- |
| [browser 001: API client, decoders, cursor and 429](../tasks/browser-task-001-api-client.md) | 1 | 0037 | none |
| [queue 001: `PlaybackQueue` and its file](../tasks/queue-task-001-playback-queue.md) | 1 | 0034 | none |
| [browser 002: the follow store and the followed feeds](../tasks/browser-task-002-follows.md) | 2 | 0037 | browser 001 |
| [browser 003: the context model of an album and a playlist](../tasks/browser-task-003-context.md) | 2 | 0037 | browser 001 |
| [transport 001: the track source in `TransportModel`, Previous and Next](../tasks/transport-task-001-track-source.md) | 2 | 0035 | queue 001 |
| [boost 001: `PlayedAudio` for a track](../tasks/boost-task-001-played-audio.md) | 2 | 0036 | none |
| [browser 004: the Live tab model](../tasks/browser-task-004-live-tab.md) | 3 | 0037 | browser 002 |
| [boost 002: the overrides of a release, an artist and a station](../tasks/boost-task-002-overrides.md) | 3 | 0036 | boost 001 |
| [app 001: the tabs, the mini player and the Settings button](../tasks/app-task-001-tabs.md) | 3 | 0037 | none |
| [app 002: the player path of a track, Now Playing, the lock screen and the seek bar](../tasks/app-task-002-on-demand-player.md) | 4, step A | 0035 | transport 001 |
| [app 006: the live dot, the copy of `tokens.json` and its check](../tasks/app-task-006-live-dot-and-tokens.md) | 4, step A | 0035 | none |
| [app 003: Search, the pages and **Follow**](../tasks/app-task-003-search-pages-follow.md) | 4, step B | 0037 | browser 002, browser 003, app 001, app 002 |
| [app 005: the queue screen and **Then play the station**](../tasks/app-task-005-queue-screen.md) | 4, step B | 0034 | queue 001, app 002 |
| app 004: the Live tab, the Library and the play of a live item | 4, step C | 0037 | browser 004, app 003, app 006 |
| app 008: **Play Next** and **Add to Queue** on a track row, the title of a context, the kind **Live** of Search and the live items of an artist page | 4, step D | 0034, 0037 | app 004, app 005 |
| app 007: the on-demand auto-boost, the override sheet and the auto-boost line | 5 | 0036 | boost 002, app 002 |
| docs 001: the ADR status lines, the index, `AGENTS.md`, the overview and the runbook | 5 | all | each task |

Delegates: a Core task goes to ChatGPT `gpt-6-luna` with medium effort. An app task is feature work, so it goes to
ChatGPT `gpt-6.1-sol` with medium effort, and with high effort after two failures (the global `CLAUDE.md`). A small
task with no logic, such as app 006, goes to `gpt-6-luna` with high effort. The main session
reviews each diff and commits.

## The order of value

Wave 1 to wave 4 give a listener the browser and the playback of an album with no auto-boost. Wave 5 adds the
payment. A failure in wave 5 does not block the use of the browser.

## API implications

- New reads from `https://api.musicindex.org`: `/v1/live-items`, `/v1/search`, `/v1/artist-names`,
  `/v1/feeds/{guid}`, `/v1/feeds/by-name`, `/v1/feeds/recent`, `/v1/feeds/{guid}/tracks/{track_guid}` and the
  publisher view of stophammer ADR 0102. Stophammer `docs/API.md` owns each field.
- New files in the Application Support folder: the follows and the queue.
- New `UserDefaults` keys: **Then play the station** and the overrides.
- `TransportModel` gets the track source. `RadioPlayer` gets a second player path.

## Risks

- **`RadioPlayer` size.** It has the station path, the HLS window and the lock screen in one file. The on-demand path
  adds to it. App 002 keeps the station path as it is, and puts the item path behind the `TransportModel` source.
- **A rate limit.** The Live tab reads three views each 60 s, and a playlist reads one track for each entry. The 429
  rule of ADR 0037 §The data source item 4 applies to each read. Browser 001 tests it.
- **The shown words.** App 003 and app 004 cannot ship before the glossary entries of the browser words. The main
  session asks the website session for them before wave 4.
- **The stophammer deploy.** Without ADR 0120 on the live node, the Live tab plays nothing. The device check of a
  live item waits for that deploy.
- **The value route.** If `payment_routes` of a track is not sufficient, app 007 stops, and the main session asks the
  operator for a decision.

## Test strategy

- Each Core rule has a test that names its ADR. The acceptance criteria of each ADR list the test files:
  `PlaybackQueueTests`, `TransportModelTests`, `PlayedAudioTests`, `BoostOverrideTests`, and the browser tests of
  ADR 0037.
- The decoders use the examples of stophammer `docs/API.md` as fixtures. A fixture records the stophammer commit of
  its source.
- Each app task gives its visual criteria to the operator as open. The runbook gets one device check for each.

## Rollback

Each task is one commit. A revert of an app task removes its screen and keeps the Core models. The tabs of app 001
are the only change to the start of the app. A revert of app 001 brings back the single player screen.

## Open points

- The packets of app 004, app 008 and wave 5 are not written. The main session writes each one after the commit of
  the step before it, because the base components guard needs the files of that step.
- The episode, the song list and their switches need a later plan after an ADR change of ADR 0037 §The sources of a
  context item 4.
- ADR 0037 §Search item 4: stophammer `docs/API.md` at `cf56387` confirms the inference. `from` starts the list at
  the first row with a sort key equal to or after the order key of the text, and a request with a cursor ignores
  `from`. So a list read continues past the names that start with the text. App task 003 shows only the rows whose
  sort key starts with the sort key of the text, and records this result in ADR 0037.
