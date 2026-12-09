# Design B Packet 4: Agent Visual Checks

- Task: [design B task 004](../tasks/design-b-task-004-auto-boost-heart.md).
- Rules: [ADR 0047](../adr/0047-boosts.md) §The signals.
- Device: x86sim iPhone 17 Pro, iOS 27.2, phone `p3`, dark and light.
- Build: commit `d97bf99`. The build stamp has no "-dirty".
- Screenshots: [the screenshot folder](2026-12-09-design-b-packet-4/).
- Feed answers: recorded, not live. See [Limits](#limits).

This file records agent checks. The human visual checks are open.

## Setup

- Release "Digital Dust" in the Library. The queue is "Lucky Dragon" (2:18) and then "San Pedro" (3:58).
- **Auto-boost** on, 100 sats. Launch arguments set these values:
  - `-rainbrook.autoBoost.isEnabled <true/>`.
  - `-rainbrook.autoBoost.minimumPlaySeconds <integer>20</integer>`, so that a check takes less time.
  - `-rainbrook.autoBoost.oncePerSongEachDay <false/>`. An earlier run of the same day had an auto-boost for
    "Lucky Dragon". With the default value, the result was "No boost. This song got an auto-boost today." That
    result is a skip, so it correctly gave no mark.
- No wallet is connected. See [Limits](#limits).

## Results

| Visual criterion | Result |
| --- | --- |
| The heart fills during the minimum play time and shows the amount. | Pass. At about 10 s the heart is half full and shows "100" (`heart-half-light.png`). After 20 s the heart is full (`heart-full-dark.png`). The play controls stay at the same position when the amount shows. |
| At the end of the track, the heart pulses and becomes empty. The next track fills from 0. | The heart becomes empty, and "San Pedro" fills from 0 (`heart-mark-dark.png`, `heart-mark-light.png`). The pulse is open, because it occurs only after a send starts with a wallet. |
| A failed auto-boost shows the red mark, and the boost sheet tells what failed. | Pass. The mark shows on the heart of "San Pedro" (`heart-mark-dark.png`, `heart-mark-light.png`). The sheet shows "Lucky Dragon. No boost. Connect a wallet." in the section **Auto-boost** (`sheet-result-light.png`). A new play of "Lucky Dragon" cleared the mark. |
| With Reduce Motion on, the heart fills in steps and does not pulse. | Pass for the steps. At about 7 s the fill is one quarter (`heart-reduce-motion-quarter.png`). At about 12 s the fill is one half (`heart-reduce-motion-half.png`). The pulse is open, as above. |
| With **Never auto-boost** for the release, the heart has no fill and no amount. | Pass. The VoiceOver value is "Auto-boost is off for this release" (`heart-never-light.png`). The play controls stay at the same position. |
| The player shows no auto-boost line. | Pass. Each player screenshot shows no auto-boost text. |

## Observations

- In `heart-never-light.png`, the red mark shows together with the empty heart. That play started after a failed
  auto-boost, and the override does not clear the mark. This agrees with §The signals item 5: the mark stays until
  the next play starts or the next result comes.
- A tap on a different song after the threshold is a boost moment (ADR 0047 §The boost moment item 3). The agent
  left "San Pedro" at 1:47 with a tap on "Lucky Dragon". The auto-boost of "San Pedro" failed, and the new play of
  "Lucky Dragon" showed the mark. This agrees with the rule.
- A tap on the row of the song that plays moves the position to 0 in the same play. The play time and the mark do
  not change. This agrees with §The boost moment item 3.

## Limits

- The simulator Keychain does not work. The app shows "Rainbrook cannot access the wallet connection in the
  Keychain", so no wallet can connect. The pulse and a real send are open.
- The heart does not know if a wallet is connected. With no wallet, the heart fills and shows the amount before
  the send fails. The task file records this as open.
- The simulator has no network route (see the
  [packet 3 review](2026-12-09-design-b-packet-3.md#network)). The agent used `curl` on the host to record the track
  value answers and the audio of "Lucky Dragon" and "San Pedro". The time was 2026-12-09, about 15:29Z. Then
  x86sim `net_mock` gave each answer for its URL only. No answer is changed or written by hand.
- The minimum play time was 20 s, not the default value.
- The pulse, the dark appearance of the boost sheet and Reduce Motion in dark were not examined.
