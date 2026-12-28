# Draft: App Privacy Label (C13)

- Status: draft. The operator has not selected the data types of §The Decision yet. They are a recommendation.
- Operator choice, 2026-12-24, relayed by the orchestrator session: the server stops the request log for the API
  routes. Thus the requests to the API give no data type.
- musicindex ADR 0172 R-PUSH-8 ends the label "Data Not Collected" with the first build that ships and can send a
  registration. Save the new label before that build ships.
- Owner: [the submission plan](../../plans/app-store-submission-plan.md) §The privacy label.
- Examined on 2026-12-24: Rainbrook `6cc6fe3`, musicindex-lib `2034e2d`, and the server log change of 2026-12-16 (D4).
- Examined on 2026-12-28: the push registration, from musicindex ADR 0172 R-PUSH-4 and the Apple pages in §Sources.
- When the code changes what leaves the phone, change this file in the same commit.

Apple's definition: "'Collect' refers to transmitting data off the device in a way that allows you and/or your
third-party partners to access it for a period longer than what is necessary to service the transmitted request in real
time."

## The Decision

The recommended answer is "Yes, we collect data from this app", with two data types. The push sender of
`api.musicindex.org` keeps these values only after a person turns on a notification. `NSPrivacyCollectedDataTypes` in
`Rainbrook/PrivacyInfo.xcprivacy` has the same two types.

| Data type | Stored values (R-PUSH-4 item 1) | Purpose | Linked to the user | Tracking |
| --- | --- | --- | --- | --- |
| **Identifiers > Device ID** | The device address (APNs token) with its environment, the random registration ID and the hash of the secret | App Functionality | Yes | No |
| **Usage Data > Product Interaction** | The GUIDs of the notified feeds, and the day of the last registration request | App Functionality | Yes | No |

The reasons, with the words of Apple:

- **Collect.** The push sender keeps the values for longer than one request. The optional disclosure does not apply:
  "data collected on an ongoing basis after an initial request for permission must be disclosed."
- **Device ID** is "Such as the device's advertising identifier, or other device-level ID". Inference: an APNs token is a
  device-level ID. The Apple pages that we read do not name a push token.
- **User ID** is not selected. It is an ID "that can be used to identify a particular user or account". Inference: the
  registration ID names one installation on a phone, and the app has no account.
- **Product Interaction** is "Such as app launches, taps, clicks, scrolling information, music listening data, video
  views, saved place in a game, video, or song, or other information about how the user interacts with the app".
  Inference: the selection of a show is such information, and the day of the last request is near to an app launch. The
  Apple pages that we read do not classify a list of follows.
- **App Functionality** is "Such as to authenticate the user, enable features, ...". The values only make the
  notifications operate. The push sender makes no statistics of them, so Analytics does not apply.
- **Linked.** Apple asks if the data is linked to the identity of the user "via their account, device, or other details".
  Inference: the answer is Yes, because the feeds are in one record with the address of the device. Apple also says that
  personal data under privacy laws is "considered linked to the user". The professional answer about the device address is
  open (musicindex ADR 0172 open point 2). Some other projects answer No for a token with no account.
- **Tracking** is the link of the data "with Third-Party Data for targeted advertising or advertising measurement
  purposes", or its transfer to a data broker. The app and the push sender do none of this.

Open for the operator:

1. The two data types. The alternative for the feeds is **Usage Data > Other Usage Data**, "Any other data about user
   activity in the app". **User Content > Other User Content** is a weaker alternative, because the person writes nothing.
2. The answer Yes for "linked to the user". It is the careful answer.

If an answer changes, change this file and the manifest in the same commit.

**Condition for the API:** the label has no data type for the requests to the API. This is correct only while the server
keeps no path of a request that can name a release or a cover:

- The API on `api.musicindex.org`, and its relay.
- The covers in `musicindex.org/art`. The path contains a part of the SHA-256 value of the cover address.

The server check passed on 2026-12-24 (store compliance record, item T3). If the server keeps such a path again,
**Product Interaction** also applies to these requests.

## The Steps In App Store Connect

The role is Account Holder, Admin or App Manager. The answers apply to the app, not to one build. Do these steps before a
build that can register ships. The new privacy policy must also be live before that (R-PUSH-8 item 2).

1. In **Apps**, select **Rainbrook**. In the sidebar, click **App Privacy**.
2. Click **Get Started**.
3. Select **Yes, we collect data from this app**. Click **Next**.
4. Below **Identifiers**, select **Device ID**. Below **Usage Data**, select **Product Interaction**. Select no other
   type. Click **Save**.
5. In the section **Data Types**, click **Device ID**. Give these answers:
   - Purpose: only **App Functionality**.
   - Linked to the identity of the user: Yes.
   - Used for tracking: No.
6. Click **Save**.
7. Do steps 5 and 6 again for **Product Interaction**, with the same answers.
8. Examine **Product Page Preview**. It must show the two types as data that is linked to the user, and no tracking.
9. Click **Publish**. In the dialog, click **Publish** again.

If **Get Started** does not show, the page possibly has a saved answer. Click **Edit** next to **Data Types**, then continue with
step 4. The Apple page does not tell how to change a saved "No" to "Yes".

The Apple page gives each bold control name, but these labels are not on it:

- the text of the first question
- the texts of the questions about the purpose, the identity and the tracking, and the words of their answers
- a button between these questions, for example **Next**
- the heading for linked data in the preview

## The Answer For Each Data Type

"No" means that the developer and its partners do not collect the type. §The Decision gives the details of each "Yes".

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
| Identifiers | Yes: Device ID | A push registration has the device address. The app makes no user ID and reads no advertising ID. Each boost has a new random ID. |
| Purchases | No | The app has no purchase. |
| Usage Data | Yes: Product Interaction | A push registration has the notified feeds and the day of the last request. The server keeps no other path of a request (the condition in §The Decision). The app has no analytics code. |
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
| Push sender on `api.musicindex.org` | Only after a person turns on a notification: the device address, its environment and the GUIDs of the notified feeds. It sends no private feed and no typed station (musicindex ADR 0172 R-PUSH-7 item 9). | The developer |
| Relay on `api.musicindex.org` | The connection for a live station, and the number of the last event | The developer |
| Cover runner, `musicindex.org/art` | A part of the SHA-256 value of the cover address, only for a cover from the index (`Core/Cover.swift:62`). The request has no cookie. | The developer |
| Hosts of feeds, audio files, streams and covers | The request for the file | The publisher of each feed |
| Other live value relays | The connection for the station | The publisher of the station |
| Relay of the wallet (Nostr Wallet Connect) | Encrypted and signed wallet messages (`URLSessionRelayConnection.swift`) | The wallet provider |
| Hosts of Lightning addresses | The amount, and the comment and payer name if the host accepts them | The host of each recipient |

- A listener can select a different node in Settings > Node. The requests then go to that node.
- Apple delivers each notification and can read the feed title and the live item title (R-PUSH-6 item 5). Apple says: "You
  are not responsible for disclosing data collected by Apple."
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
- The index, the relay and the push sender keep it in memory for a short time to limit the number of requests.
- A line in the error log can contain it after a serious server error. Such lines are rare, and the server deletes them
  after approx. 5 weeks.

Inference: this security use needs no data type in the label. The privacy policy tells the reader about each item.

## Sources

Read on 2026-12-28.

- The definitions of Apple: collect, optional disclosure, data types, purposes, linked data and tracking.

  ```text
  https://developer.apple.com/app-store/app-privacy-details/
  ```

- The steps and the roles in App Store Connect.

  ```text
  https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/
  ```

- The keys of the manifest. The page gives no list of the permitted values. The three values in the manifest come from the
  published manifests of other apps and SDKs, so the first upload is their check.

  ```text
  https://developer.apple.com/documentation/bundleresources/describing-data-use-in-privacy-manifests
  ```
