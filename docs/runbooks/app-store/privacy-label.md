# Draft: App Privacy Label (C13)

- Status: draft. The operator selected "Data Not Collected". The condition in §The Decision is open.
- Operator choice, 2026-12-24, relayed by the orchestrator session: the server stops the request log for the API
  routes, so the label is "Data Not Collected".
- Owner: [the submission plan](../../plans/app-store-submission-plan.md) §The privacy label.
- Examined on 2026-12-24: Rainbrook `6cc6fe3`, musicindex-lib `2034e2d`, and the server log change of 2026-12-16 (D4).
- When the code changes what leaves the phone, change this file in the same commit.

Apple's definition: "'Collect' refers to transmitting data off the device in a way that allows you and/or your
third-party partners to access it for a period longer than what is necessary to service the transmitted request in real
time."

## The Decision

The answer in App Store Connect > App Privacy is "No, we do not collect data from this app". The store page then shows
"Data Not Collected". `NSPrivacyCollectedDataTypes` in `Rainbrook/PrivacyInfo.xcprivacy` is empty, which agrees.

**Condition:** this answer is correct only after the operator does these two steps:

1. Deploy the `website` change that stops the request log.
2. Delete the old log files on the server.

The change must include each path of the server that the app requests and that can name a release or a cover:

- The API on `api.musicindex.org`, and its relay.
- The covers in `musicindex.org/art`. The path contains a part of the SHA-256 value of the cover address.

Do not enter the answer before the two steps are complete. If the server keeps such a path again, the answer changes to
**Usage Data > Product Interaction**, for App Functionality, not linked to the user, with no tracking. The privacy
manifest then needs the same entry.

## The Answer For Each Data Type

"No" means that the developer and its partners do not collect the type.

| Data type | Answer | Code fact |
| --- | --- | --- |
| Contact Info (name, email, phone, address) | No | The app has no account. The optional **Your name** text goes only in a boost (see §The Boost Text). |
| Health and Fitness | No | The app uses no health API. |
| Financial Info | No | The wallet of the listener pays. The connection string stays in the Keychain (`KeychainSecretStore.swift`). |
| Location | No | The app uses no location API. |
| Sensitive Info | No | The app asks for none. |
| Contacts | No | The app uses no contacts API. |
| User Content | No | The boost message goes only to the wallet and the recipients (see §The Boost Text). |
| Browsing History | No | The app has no web view. Links open in the system browser (`SupportLinksSheet.swift:17`). |
| Search History | No | Search words go to the index to get the results. The server log does not keep them. |
| Identifiers | No | The app makes no user ID and reads no advertising ID. Each boost has a new random ID. |
| Purchases | No | The app has no purchase. |
| Usage Data | No, with the condition in §The Decision | The server keeps no path of a request. The app has no analytics code. |
| Diagnostics | No | The playback log stays on the phone. A person can copy or share it (`PlaybackLogView.swift:42`). |
| Surroundings, Body | No | The app uses no such sensor. The camera reads only the QR code of a wallet, and the app stores no image. |
| Other Data | No | No other request exists (see the next section). |

Tracking: No. The app has no advertisement and no tracking code. The privacy manifest gives the same answer.

## Each Server That The App Contacts

Each server sees the IP address of the phone, as with each internet request.

| Server | What the app sends | Who operates it |
| --- | --- | --- |
| `musicindex.org` | The request for the service list (`/.well-known/musicindex.json`) | The developer |
| `api.musicindex.org` | Search words, and the requests for releases, artists, tracks, playlists and live items | The developer |
| Relay on `api.musicindex.org` | The connection for a live station, and the number of the last event | The developer |
| Cover runner, `musicindex.org/art` | A part of the SHA-256 value of the cover address, only for a cover from the index (`Core/Cover.swift:62`). The request has no cookie. | The developer |
| Hosts of feeds, audio files, streams and covers | The request for the file | The publisher of each feed |
| Other live value relays | The connection for the station | The publisher of the station |
| Relay of the wallet (Nostr Wallet Connect) | Encrypted and signed wallet messages (`URLSessionRelayConnection.swift`) | The wallet provider |
| Hosts of Lightning addresses | The amount, and the comment and payer name if the host accepts them | The host of each recipient |

- A listener can select a different node in Settings > Node. The requests then go to that node.
- The app requests a private feed directly from its own host. The index and the cover runner do not receive its address
  (ADR 0045 item 3, `Core/Cover.swift:62`).
- Inference: publishers, wallet providers and recipients are not "partners" of the developer. The app contains no code
  of theirs, and the listener selects them.

## The Boost Text

A boost sends the amount and the app name through the wallet to the recipients. It also sends a random ID, and the names
and identifiers of the feed and the track. It adds the message (maximum 200 characters) and the name of the listener
(maximum 64 characters) only if the listener entered them. The developer receives none of it.

Caution: if the operator is also a recipient in a feed, the operator receives the text of those boosts as an artist.
Inference: that is not collection by the app developer. If the operator wants the careful answer, declare also **Contact
Info > Name** and **User Content > Other User Content**. Use App Functionality, linked to the user, no tracking.

## The IP Address

- The request log does not contain it since 2026-12-16.
- The index and the relay keep it in memory for a short time to limit the number of requests.
- A line in the error log can contain it after a serious server error. Such lines are rare, and the server deletes them
  after approx. 5 weeks.

Inference: this security use needs no data type in the label. The privacy policy tells the reader about each item.
