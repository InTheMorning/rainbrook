# Draft: Notes For App Review

- Status: draft. The operator fills each field in angle brackets, then pastes the block below into App Store
  Connect, field "Notes" of App Review Information.
- Limit: 4000 bytes. The block below has 3607 bytes before the operator fills the fields.
- Examined on 2026-12-24: Rainbrook `6cc6fe3`.
- Owner: [the submission plan](../../plans/app-store-submission-plan.md) §The review notes and R6.

Before each submission:

1. Make sure that the test station plays and that the test wallet has a balance.
2. Add each new boost control or other new feature of the build to item 3 (Guideline 2.3.1).
3. Do not submit a build without the functions of item 6 (musicindex ADR 0164): the toggle, the mark and the report.
   The app has them from commit `7ee1e65`. The live node must also give the explicit flag for each list (R-EXPLICIT-4
   item 7), and on 2026-12-24 it does not. Compare each word of item 6 with the build. A live item in the lists of the
   Live tab has no ⋯ menu, so a person cannot report it there. The
   row **Report a Content Concern** in About is the contact for it (R-EXPLICIT-8).
4. Record a video of one manual boost, from the player to the paid result. Attach it as an App Review attachment.

The block (plain text, one paragraph on each line):

```text
Rainbrook plays internet radio stations and music and podcast RSS feeds (Podcasting 2.0). It has no account and no sign-in. It sells nothing and has no in-app purchase.

1. Test without a wallet:
- Live > Podcasts shows live shows from the public Music Index. Live > My Stations > the plus button at the right of Stations, with the stream <TEST STREAM URL>, adds a station.
- Search "<TEST SEARCH WORD>", open a release, play a track, add the release to the Library and download it.
- Library > Releases > Add Private Feed takes a feed address. The Shortcuts actions are Play Rainbrook and Stop Rainbrook.

2. Boosts are optional gifts. A boost asks the listener's own Lightning wallet to pay sats directly to the artists and podcasters that the feed names in its value block. The full amount goes to them. The developer receives nothing. A boost unlocks no content and no feature. Rainbrook is not a wallet and not an exchange. It holds no funds. It keeps only a Nostr Wallet Connect (NIP-47) connection string in the Keychain. The listener's wallet sets its own budget.

3. Each place with a boost or wallet control:
- Settings > Wallet: Paste, Scan QR Code, Test Connection, Disconnect.
- Settings > Boosts: Connect a Wallet, Your name, amount, message.
- Settings > Boosts > Auto-boost: OFF by default. When on, it pays the boost amount after 60 s of a song, once per song each day, with a daily Limit. The screen shows the sats sent today.
- Player and mini player: the heart opens the boost sheet, which shows the recipients before the listener sends. With no wallet, the gray heart opens Settings > Wallet.
- Release and artist pages, and the boost sheet: an Auto-boost amount or Off for that item.
- Settings > Boosts > Boost history, also in the boost sheet: the sent boosts. Retry sends a failed payment again.

4. Test wallet: Settings > Wallet > Paste this string:
<NWC TEST CONNECTION STRING>
Its budget is <N> sats. Then play "<TEST FEED TRACK>" and tap the heart. The attached video shows one boost.

5. Content: the app has no built-in station or feed. The publishers supply the streams and feeds for playback in any player. <STATION PERMISSIONS>. Downloads come only from the audio files that a feed publishes. The app does not record streams.

6. Explicit content: items that their publisher marks as explicit are hidden by default in Search, Live and the public lists. The listener can show them with Settings > Show explicit content, which is off after installation. Items that the listener saved stay in the Library. Each explicit item that shows has the mark "E". To report an item of the index, open its menu (...) and tap Report This Content, the last item. It opens an email to privacy@musicindex.org with the item and an empty line for the reason. The listener sends the email. Live shows are not reviewed. A show can have content that its feed does not mark as explicit. For each other concern, Settings > About > Report a Content Concern opens an email to the same address.

7. Background audio is for playback. The camera only scans the QR code of a wallet. Local network access is for a server on the listener's network. NSAllowsArbitraryLoadsForMedia is set because some publishers serve radio streams and audio files only over HTTP. It applies only to media playback.

8. Links in a feed, such as support pages, open in the browser. Settings > Node can select another index server. Settings > Diagnostics > Playback log stays on the phone unless the listener shares it.

9. Source code (AGPL-3.0 with an app store permission): https://github.com/InTheMorning/rainbrook

Contact: <NAME>, <EMAIL>, <PHONE>.
```
