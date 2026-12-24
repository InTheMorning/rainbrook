# Draft: Rainbrook Privacy Policy

- Status: draft for the web page that App Store Connect and the app link to (Guideline 5.1.1(i)). It is not legal
  advice. The operator or counsel approves it before publication.
- Open: each line that starts with "D4:" depends on decision D4 of
  [the submission plan](../../plans/app-store-submission-plan.md). Remove the marker after the decision.
- Each statement below comes from the code of Rainbrook `0a635ee`. When the code changes what leaves the phone,
  change this text in the same commit.

The page text:

---

## Rainbrook Privacy Policy

Effective date: <DATE>. Publisher: <NAME OR ORGANIZATION>, <CONTACT EMAIL>.

### Summary

Rainbrook has no account, no advertising, no analytics and no tracking. It does not sell data. Your library, your
stations, your settings and your wallet connection stay on your iPhone.

### Data that stays on your iPhone

- Your Library, playlists, follows, stations, downloads, play position and settings.
- Your boost history and the count of sats sent today.
- Your wallet connection string. It is in the iPhone Keychain, only on this device.
- The playback log in Settings > Diagnostics. It does not leave the phone unless you copy it.

### Data that leaves your iPhone

Rainbrook sends these requests to do what you ask. Each server receives the IP address of your iPhone, as with any
internet request.

1. **The MusicIndex service** (`api.musicindex.org`), operated by <PUBLISHER>: your search words and the requests for
   releases, artists, tracks and playlists.
   D4: <State how long the server keeps request logs and IP addresses, or state that it keeps none.>
2. **Feed and stream servers**: Rainbrook loads the feeds, the cover images, the audio files and the radio streams
   from the servers of their publishers. Each publisher has its own privacy policy.
3. **Station relays**: for a station with a live value address, Rainbrook connects to the relay of that station to
   show the track and the payment recipients.
   D4: <State the logs of the relay that the publisher operates.>
4. **Your wallet**: when you connect a wallet, Rainbrook sends encrypted Nostr Wallet Connect messages through the
   relay that your wallet names. Your wallet provider receives the payment requests.
5. **Boost recipients**: a boost sends the amount to the artists and podcasters that receive the payment. It also
   sends the boost message and your name, if you entered them, and the app name Rainbrook. The recipients can keep and show
   this text. Keep the fields empty to send no name and no message.

### Camera and local network

Rainbrook uses the camera only to scan the QR code of a wallet connection. It stores no image. It uses the local
network only to connect to a stream server or a node on your network.

### Children

Rainbrook is not directed at children under 13 and does not knowingly collect data from them.

### Your choices

- Disconnect your wallet in Settings > Wallet. This removes the connection string from the Keychain.
- Delete the app to delete all of its data on your iPhone.

### Changes

We publish each change on this page with a new effective date.

### Contact

<CONTACT EMAIL>
