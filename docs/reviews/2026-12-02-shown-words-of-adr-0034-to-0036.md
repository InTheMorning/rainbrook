# Shown Words Of ADR 0034 To ADR 0036

- Date: 2026-12-02
- Decisions: [ADR 0034](../adr/0034-the-playback-queue.md), [ADR 0035](../adr/0035-transport-seek-and-the-hls-window.md)
  and [ADR 0036](../archive/adr/0036-boosts.md), commit `af8e386`
- Glossary: `~/build/musicindex/docs/glossary.md`, as on 2026-12-02
- Rule: musicindex ADR 0087 R-WORD-13
- Request: the website session, which owns the glossary

The three decisions add words that Rainbrook will show. No code shows them yet. This review puts each word into one
of three groups:

- A word that names feed data or a bLIP-10 field. It needs a row.
- A row with a meaning that must change.
- A word of the app only. It goes into "Shown Words With No Row".

The website session decides each row. This review states no rule.

## Words That Need A Row

| Shown word | Where Rainbrook shows it | Data | Proposed meaning |
| --- | --- | --- | --- |
| Song, Songs | The song list of an episode, the seek bar marks, Previous and Next in an episode (ADR 0035 §The songs of an episode) | A `podcast:valueTimeSplit` of an episode with a `podcast:remoteItem`, and its start time | A music track that plays in a podcast episode. The glossary has no "Song" row. The rows "Title (of a song)" and "Artist (of a song)" already use the word. |
| Songs in podcast episodes | Auto-boost settings, §Where it applies (ADR 0036 §Where auto-boost applies) | The value time splits of an episode | The switch for the auto-boost of each song in an episode. |
| Episodes without songs | Auto-boost settings, §Where it applies | An episode with no value time split | The switch for the auto-boost of an episode with no songs. Default off. |
| Stations and live items | Auto-boost settings, §Where it applies | A station of the app, and a `podcast:liveItem` | The switch for the auto-boost of a station track and of a live item. "Live item" has a row. "Station" is in "Shown Words With No Row". |

## A Row Whose Meaning Must Change

| Row | Meaning now | Proposed meaning | Reason |
| --- | --- | --- | --- |
| Auto-boost | A payment with the bLIP-10 field `action` `auto`, that the app sends at the end of a track | A payment with the bLIP-10 field `action` `auto`. The app sends it when the listener leaves a track after the minimum play time. | ADR 0036 §Auto-boost of an on-demand item: the boost moment is the end of the track, **Next**, a seek out of the track, or a different item. The bLIP-10 field does not change. |

## Words Of The App Only

These words name a control or a list of the app. No feed field or bLIP-10 field holds them. Rainbrook proposes them
for "Shown Words With No Row":

| Shown word | Decision | Reason |
| --- | --- | --- |
| Up Next, Playing from, Play Next, Add to Queue, Clear, History | ADR 0034 | The local play queue of the app. |
| Then play the station | ADR 0034 | A setting of the app at the end of the queue. |
| Previous, Next, Pause, Back 15 s, Forward 30 s | ADR 0035 | Controls of the player. |
| Go live, behind live | ADR 0035 §The HLS window | The position in the HLS window of a stream. It is not a `podcast:liveItem`. The 2026-11-22 review noted that Rainbrook uses "live" for the stream state. |
| Once per song each day, Where it applies | ADR 0036 | Settings of the app. |
| Overrides, Use the default, A different amount, Never auto-boost | ADR 0036 §Overrides | The local amount for one artist, show or station. |

## Requested Result

The website session adds the rows, changes the "Auto-boost" meaning, and adds the app words to "Shown Words With No
Row", or gives a different decision for each word. It sends the commit hash to the Rainbrook session. It sends each
conflict with an existing row to the operator.

## Result

musicindex commit `78d20a0` gives the decision of the website session:

- A new row "Song, Songs", with Rainbrook ADR 0035 §The songs of an episode as its owner.
- The row "Auto-boost" gives the boost moment of ADR 0036.
- "Songs in podcast episodes", "Episodes without songs" and "Stations and live items" get no row. They are switches
  of the app, so they are in "Shown Words With No Row". Their parts "Song", "Episode" and "Live item" have rows.
- The queue words, the player controls and the override words are in "Shown Words With No Row".
- "Go live" and "behind live" are in "Shown Words With No Row" from musicindex commit `1ff7d96`. They give the
  position in the HLS window, not a `podcast:liveItem`, so the row "Live" does not apply (operator choice,
  2026-12-02).
