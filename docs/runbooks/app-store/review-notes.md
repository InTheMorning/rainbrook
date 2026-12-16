# Draft: Notes For App Review

- Status: draft. The operator fills each field in angle brackets, then pastes the block below into App Store
  Connect, field "Notes" of App Review Information.
- Limit: 4000 bytes. The block below has about 2700 bytes before the operator fills the fields.
- Owner: [the submission plan](../../plans/app-store-submission-plan.md) §The review notes and R6.

Before each submission:

1. Make sure that the test station plays and that the test wallet has a balance.
2. Add each new boost control or other new feature of the build to item 3 (Guideline 2.3.1).
3. Record a video of one manual boost, from the player to the paid result. Attach it as an App Review attachment.

The block (plain text, one paragraph on each line):

```text
Rainbrook is a player for internet radio stations and for music and podcast RSS feeds (Podcasting 2.0). It has no account and no sign-in. It sells nothing and has no in-app purchase.

1. What to test without a wallet: Live tab > tap the station "<TEST STATION NAME>" (or Live tab > Add Station, with the stream <TEST STREAM URL>). Library and Search: search "<TEST SEARCH WORD>", open a release, play a track, download a release (its page > Download).

2. Boosts are optional gifts. A boost asks the listener's own Lightning wallet to pay sats directly to the artists and podcasters that the feed names in its <podcast:value> block. 100% goes to those recipients. The developer receives nothing. A boost unlocks no content and no feature. Rainbrook is not a wallet and not an exchange. It stores no funds and no keys of funds. It stores only a Nostr Wallet Connect (NIP-47) connection string in the Keychain, which lets it ask the listener's wallet to pay. The listener's wallet sets its own budget.

3. Each place with a boost control:
- Settings > Wallet (also Settings > Boosts > Connect a Wallet): paste or scan the wallet connection. Disconnect removes it.
- Settings > Boosts: boost amount, boost message, sender name.
- Settings > Boosts > Auto-boost: OFF by default. When the listener turns it on, the app pays the boost amount after a song plays for the set time (60 s), a maximum of once per song each day, with an optional daily limit. The screen shows the sats sent today.
- Player: the heart button opens the boost sheet. The sheet shows the recipients and their shares before the listener confirms.
- Release page and artist page: Auto-boost > set an amount or Off for that release or artist (an override).
- Settings > Boosts > Boost history: the list of sent boosts.

4. Test wallet: Settings > Boosts > Connect a Wallet > paste this string:
<NWC TEST CONNECTION STRING>
It has a budget of <N> sats. Then open the player on "<TEST FEED TRACK>" and tap the heart. The attached video shows one boost.

5. Content: the station streams and the feeds are published by their owners for playback by any player. <STATION PERMISSIONS: for example "The stations of the default feed gave written permission; copies on request.">. Downloads come only from the audio files (enclosures) that a feed publishes for download. The app does not record or download radio streams.

6. Background audio is for playback. The camera is used only to scan the QR code of a wallet connection. Local network access is used only for a stream server on the listener's network.

7. Source code: Rainbrook is free software under AGPL-3.0 with an app store permission: <SOURCE URL>.

Contact: <NAME>, <EMAIL>, <PHONE>.
```
