# Plan: Submit Rainbrook To The App Store

- Date: 2026-12-16
- Status: draft for the operator. This plan is advisory. It makes no binding rule. Each decision in §Operator
  decisions needs an ADR before the code changes.
- Examined: Rainbrook `40d1fae`, musicindex-lib `7e6e943`, the binary `xtool/Rainbrook.app` of `b1dd9ea`.
- Operator actions of both phone apps: `musicindex-research/research_notes/client-apps/store-compliance-operator-actions.md`
  (the research repository has no remote).
- Drafts: [review notes](../runbooks/app-store/review-notes.md), [privacy policy](../runbooks/app-store/privacy-policy.md),
  [support page](../runbooks/app-store/support-page.md), [encryption](../runbooks/app-store/encryption.md),
  [privacy label](../runbooks/app-store/privacy-label.md), [age rating](../runbooks/app-store/age-rating.md),
  [store text](../runbooks/app-store/store-text.md), [station permission](../runbooks/app-store/station-permission.md).

## Sources And Their Limits

- The App Review Guidelines page shows "Last Updated: October 16, 2026". A research agent fetched it on
  2026-12-16 and gave the quoted text below. The agent could not read the last part of the page. Before the
  submission, compare each quote with the live page:

  ```text
  https://developer.apple.com/app-store/review/guidelines/
  ```

- The precedents come from public posts and App Store listings. Apple does not publish its review decisions, so a
  precedent is evidence of tolerance, not a promise.
- Each statement marked "Inference" comes from this plan, not from Apple.

## Summary

Rainbrook can probably pass review. Four items block a submission today, and each has a known fix. Three
features have a real review risk: the boosts, the radio streams and the downloads. Apple accepts similar apps
now, for example Castamatic, Podverse and Podcast Guru. The operator must also make five decisions
(§Operator decisions). The largest decision is the type of developer account.

## Blocking Items (Found In The Code)

### B1. The privacy manifest does not declare two API types

`Rainbrook/PrivacyInfo.xcprivacy` declares only `NSPrivacyAccessedAPICategoryUserDefaults` (CA92.1). The code
also uses these APIs:

| API type | Evidence | Reason code (secondary sources) |
| --- | --- | --- |
| System boot time | `ProcessInfo.processInfo.systemUptime` in about 20 places, for example `RadioPlayer.swift`, `BoostModel.swift`, `SearchListRunner.swift` | `35F9.1`: time between events in the app |
| File timestamp | `CoverDiskCache.swift` sets and reads `.modificationDate`. The binary imports `stat`, `fstat`, `fstatat` and `lstat` from the Rust lib | `C617.1`: files in the app container |

Since 2024-05-01, App Store Connect refuses an upload that uses a listed API with no reason. The manifest now has
the two entries. Next, read the privacy report of an Xcode archive on x86sim, and add each other API type that it
names.

### B2. The app has no privacy policy

Guideline 5.1.1(i) (quoted by the research): "All apps must include a link to their privacy policy in the App
Store Connect metadata field and within the app in an easily accessible manner." The app has no such link. Write
the policy, publish it at a stable URL, and add a **Privacy Policy** row in Settings.

### B3. Export compliance is not declared

The Info.plist has no `ITSAppUsesNonExemptEncryption` key. The binding `musicindex-ffi` links `secp256k1` and
`chacha20` for the NIP-44 wallet messages. Apple's operating system does not supply these algorithms.

Apple's text (quoted by the research): an app that uses "an industry standard algorithm, not provided within the
Apple operating system" must "Upload your French encryption declaration in App Store Connect", and the French form
"is only required if you're distributing your app on the App Store in France."

Inference: set the key to `YES`. Then select one of these steps:

- File the French declaration.
- Remove France from the countries of the app.

The annual US report (BIS self-classification) is possibly not necessary for a mass-market item after the 2021
rule. That statement comes from law-firm notes, not from BIS. Ask counsel.

### B4. One AGPL crate has no app store permission

`LICENSE-EXCEPTION` gives the permission to convey Rainbrook through an app store. The binary also contains
`stophammer-parser` (revision `af314fb`, `license = "AGPL-3.0-only"`). That checkout has a `LICENSE` file and no
`LICENSE-EXCEPTION`. The Developer Program License Agreement section 3.3.4(A)(v) (quoted by the research) requires
compliance with each open-source license.

Fix: add the same `LICENSE-EXCEPTION` file to `stophammer-parser`, pin the new revision in musicindex-lib, and pin
that lib revision in Rainbrook.

This step waits for operator action P1 of the research file. Darcy Brás da Silva
wrote 2014 of 8688 lines of `stophammer-parser` at `af314fb` (orchestrator, 2026-12-16). Their written agreement
comes first (musicindex ADR 0115 R-LICENSE-4). No other path adds the file. musicindex ADR 0116 R-APPLICENSE-4 applies: code of a second author comes in only
after that author agrees in writing. Examine the authors of `stophammer-parser` first.

The other 412 Rust packages use permissive licenses or MPL-2.0. `r-efi` offers LGPL only as one of three
choices.

## Review Risks And How To Reduce Them

### R1. Boosts and auto-boost (Guidelines 3.1.1 and 3.2.1(vii))

Apple's text (quoted by the research):

- 3.2.1(vii): "Apps may enable individual users to give a monetary gift to another individual without using in-app
  purchase, provided that (a) the gift is a completely optional choice by the giver, and (b) 100% of the funds go
  to the receiver of the gift. However, a gift that is connected to or associated at any point in time with
  receiving digital content or services must use in-app purchase."
- 3.1.1: apps may not use "cryptocurrencies and cryptocurrency wallets" to unlock content or functionality.

Precedents:

- In June 2023, Apple told Damus to remove zaps on posts under 3.1.1. Damus kept zaps on profiles and stayed in the
  store.
- In February 2024, Insight Timer kept tips only on teacher profiles after a rejection.
- Castamatic added Nostr Wallet Connect boosts and streaming sats in version 12.5 (2026-02-21). It is in the
  store. Podverse, Podcast Guru, Fountain and Wavlake also have Lightning boosts on iOS.

Inference: a boost on a song is nearer to a Damus zap on a post than to a profile tip. The boost unlocks nothing,
and 100% goes to the value recipients of the feed. Those two facts match 3.2.1(vii) (a) and (b). Rainbrook already
does these things:

- Rainbrook sells nothing and takes no part of a boost.
- Auto-boost is off by default (ADR 0047 §Where auto-boost applies). It has a daily limit and a counter of the
  sats sent today.

Before the submission, confirm these things:

- No feature depends on a boost: no badge, no order, no unlock.
- No route of a boost goes to the developer.
- The review notes explain that the boosts are optional gifts to third-party creators.

### R2. The wallet connection (Guideline 3.1.5)

3.1.5(i) (quoted by the research): "Apps may facilitate virtual currency storage, provided they are offered by
developers enrolled as an organization." In 2023, Apple rejected Zeus, a self-custodial wallet, and asked for the
documents of a financial institution. A later report says that Apple approved Zeus after Zeus gave more notes.

Rainbrook stores no funds and no keys of funds. It keeps a connection string that lets it ask the wallet of the
listener to pay. No source says that Apple treats such a client as a wallet. Alby Go and Castamatic are such
clients, and both are in the store.

Inference: submit from an organization account (§Operator decisions D1). Write in the review notes that Rainbrook
is not a wallet and not an exchange.

### R3. Radio streams (Guidelines 5.2.2 and 5.2.3)

5.2.3 (quoted by the research): "Streaming of audio/video content may also violate Terms of Use, so be sure to
check before your app accesses those services. Authorization must be provided upon request." In 2025, several
developers reported 5.2.3 rejections of radio players on Apple's forums. Apple asked for documents that show
the rights to the streams. A radio app that uses Radio Browser was approved in November 2025, but the fix is not
public.

Rainbrook has no built-in list of third-party stations. The listener adds a stream URL, or the Live tab reads
stations from a feed (ADR 0051). Inference: this is the largest risk.

Reduce it with these steps:

- Do not include a station that you have no permission to show.
- For each station that a default feed gives, keep the written permission of the station.
- Show the podcast and music features in the screenshots, so that the app is not only a tuner.

### R4. Downloads (Guideline 5.2.3)

5.2.3 forbids an app to "save, convert, or download media from third-party sources ... without explicit
authorization from those sources." Rainbrook downloads only the enclosure files of RSS feeds
(`DownloadModel.enqueue(_ tracks: [LibraryTrack])`). It records no radio stream. A feed publishes its enclosure so
that apps download it. That is the usual model of podcast apps. Write this in the review notes.

### R5. Links to support pages

`SupportLinksSheet` opens the funding links of a creator in the browser. Under 3.2.1(vii), a gift to a creator
outside the app is acceptable. Inference: keep the text of these links neutral, for example "Support", and do
not offer a purchase of content.

### R6. Hidden features (Guidelines 2.5.19 and 2.3.1)

2.5.19 (quoted by the research): "Don't include any hidden, dormant, or undocumented features." 2.3.1 (quoted by
the research): new features "must be described with specificity in the Notes for Review section".

On 2026-12-13, Apple rejected Pod Monster 0.8.1, an iOS podcast player with boosts. The rejection text was: "the
app contains hidden features. Specifically,[it] contains cryptocurrency wallet functionality." The developer wrote
that the notes always described the wallet. The developer thinks that the cause was new boost buttons on songs,
albums and playlists, which the notes did not name. The developer then planned a new build with a test wallet for
the reviewer and a video. Source: Adam Drago, 2026-12-15:

```text
https://podcastindex.social/@atdrago/117790805636307132
```

Inference: the review notes must name each place that has a boost control. These places are the player heart, the
boost sheet, auto-boost, the overrides and the wallet connection screen. Give a short video of a boost with the test wallet.

The debug launch
argument `-rainbrook.musicIndexAPIBase` works only in a Debug build (commit `2f7beb1`). Submit a Release build.
**Playback log** is visible in Settings, so it is not hidden.

## App Store Connect Items

| Item | Content | Status |
| --- | --- | --- |
| Developer account | Organization, with a D-U-N-S number (D1) | open |
| Bundle ID | `org.musicindex.rainbrook` (ADR 0052) | ready |
| App name | Rainbrook. Confirm that the name is free in App Store Connect. | open |
| Privacy policy URL | B2 | open |
| Support URL | A page with contact information. Apple requires this field. | open |
| Copyright | Holder name and year | open |
| Age rating | The 2025 questionnaire. Third-party streams can carry adult words. Answer honestly (2.3.6). | closed: 13+ on 2026-12-24 |
| App privacy label | §The privacy label | open |
| Export compliance | B3 | open |
| EU trader status | Required also with no EU sales (D3) | open |
| Review notes | §The review notes | open |
| Screenshots | iPhone 6.9-inch, of the real app | open |

### The privacy label

Apple (quoted by the research): "'Collect' refers to transmitting data off the device in a way that allows you
and/or your third-party partners to access it for a period longer than what is necessary to service the
transmitted request in real time."

The data that leaves the phone:

- Search words and the requests for releases and artists go to `api.musicindex.org`.
- The relay requests go to the station relay.
- The encrypted wallet messages go to the Nostr relay of the wallet.
- The optional **Your name** text goes in each boost to the recipients (`BoostSettings.senderName`).
- The feed hosts and the stream servers see the IP address of the phone.
- After a person turns on a notification, the device address and the GUIDs of the notified feeds go to the push sender
  (musicindex ADR 0172).

The app has no analytics and no account. The push sender keeps the registration, so the answer "Data Not Collected" is
not correct for a build with push. [The label runbook](../runbooks/app-store/privacy-label.md) gives the data types.
The other requests give no data type while the servers of the operator keep no request data (D4).

### The review notes

The reviewer cannot test a boost with no wallet. The notes (maximum 4000 bytes) give these items:

1. A test Nostr Wallet Connect string for a wallet with a small balance and a low budget.
2. A station that plays at review time, and a feed with a value block.
3. The steps for a manual boost and for auto-boost, and each screen with a boost control (R6). Attach a short
   video of one boost.
4. Statements: Rainbrook is not a wallet or an exchange. It holds no funds. 100% of a boost goes to the
   recipients of the feed. A boost unlocks nothing. Downloads come only from RSS enclosures.
5. The permission of each station of a default feed (R3).

## Operator Decisions

- D1. **Account type.** An organization account needs a legal entity and a D-U-N-S number. It reduces R2, and
  the EU page then shows the address of the organization, not a home address. An individual account is faster,
  but 3.1.5(i) names organizations.
- D2. **Distribution.** The choices are: the public App Store, Unlisted App Distribution (only people with the
  link can see it, with the same review), or TestFlight (a short review, and builds end after 90 days). The
  current xtool install continues to work for the operator alone.
- D3. **EU trader status.** A trader must publish an address, a phone number and an email on the EU page. A
  non-trader declaration is possibly correct for a free app with no commercial activity. This is a legal
  decision.
- D4. **Server logs.** Do `api.musicindex.org` and the relay keep requests or IP addresses? The privacy label and
  the privacy policy depend on the answer.
  Operator choice, 2026-12-24, relayed by the orchestrator session: the server stops the request log for the API
  routes, so the requests to the API give no data type. [The label runbook](../runbooks/app-store/privacy-label.md) has the
  condition, and the data types of the push registration.
- D5. **France.** File the French encryption declaration, or remove France from the countries of the app (B3).
  Operator choice, 2026-12-24: the first release leaves out France. The operator adds it after the declaration is in
  App Store Connect. [The encryption runbook](../runbooks/app-store/encryption.md) has the state.

## Compliance Checklist

Each item names the owner and the check. "Agent" means a Rainbrook session can do it. "Operator" means it needs a
person or a decision. "Verified" means that this session examined the evidence on 2026-12-16. An item marked
"(memory)" comes from general knowledge, not from the research of this plan. Examine it on Apple's site first.

### Account And Legal

| ID | Item | Owner | Status |
| --- | --- | --- | --- |
| C1 | Developer account type (D1). For an organization, get the D-U-N-S number. | Operator | open |
| C2 | Accept the current Apple Developer Program License Agreement in the developer account. A free app needs no Paid Apps agreement (memory). | Operator | open |
| C3 | EU trader status (D3). | Operator | open |
| C4 | Export compliance. The two plists have no encryption key while Apple examines the statement of ANSSI (operator choice, 2026-12-24), so the operator answers the questions for each build. France (D5). Ask counsel about the annual BIS report. | Agent, operator | ANSSI recorded the declaration on 2026-12-24 (36327001). The operator uploaded the statement on the same day, and Apple examines it. Open: the key value of Apple, then the two keys in the plists, then France. Steps: `docs/runbooks/app-store/encryption.md` |
| C5 | AGPL permission of `stophammer-parser` (B4). It waits for operator action P1. | Operator, orchestrator | blocked |
| C6 | Corresponding Source: `LICENSE-EXCEPTION` requires the source at no charge. Verified: `rainbrook`, `musicindex-lib` and `stophammer-parser` are public on GitHub. Push the exact commit of each build before its release, and give the source URL in the app (C11) and in the review notes. | Operator | open |
| C7 | Third-party notices: MIT, Apache-2.0, BSD, ISC, Zlib and Unicode-3.0 require their license text with a binary copy. MPL-2.0 requires a statement of where its source is. The app has no notices screen. musicindex-lib makes the notices file. musicindex ADR 0145 gives the screen for both apps. Rainbrook shows the notices file of the pinned lib revision on the Licenses screen. It also has one row for the Rust standard library (lib `1e8c505`). | Lib, website, agent | done in the app |
| C8 | The name "Rainbrook" is free in App Store Connect. The icon and the name use no brand of another company (Guideline 4.1(c)). | Operator | open |

### Privacy

| ID | Item | Owner | Status |
| --- | --- | --- | --- |
| C9 | Privacy manifest (B1). Verified on 2026-12-16: an x86sim Release archive contains the manifest with its three entries. The Organizer privacy report has no command-line form, so the agent read the symbols of the binary. It found `fstat`, `systemUptime`, `NSURLContentModificationDateKey` and `NSUserDefaults`, and no disk space or keyboard API. The manifest covers each of them. The upload warnings of C31 are the last check. | Agent | done |
| C10 | Privacy policy page (B2). Draft: `docs/runbooks/app-store/privacy-policy.md`. Publish it after D4. | Operator | draft |
| C11 | Settings rows **Privacy Policy**, **Support**, **Source Code** and **Licenses** on one **About** screen (operator choice of 2026-12-16). musicindex ADR 0145 R-ABOUT-1 and R-ABOUT-2 own them. ADR 0048 item 12 changed. The two pages are not published (C10, C30). | Website, agent | done in the app, pages open |
| C12 | Disclosure near the **Boost message** and **From** fields: the recipients receive this text (Guideline 5.1.2(i)). Operator choice of 2026-12-16: remove the **App name** field, so that a boost always gives the true app name. musicindex ADR 0145 R-ABOUT-5 and R-ABOUT-6 own the words. The field is removed, and ADR 0047 and ADR 0048 changed. | Website, agent | done |
| C13 | App privacy label (§The privacy label, D4). | Operator | answers selected on 2026-12-28, not in App Store Connect yet: `docs/runbooks/app-store/privacy-label.md` |
| C14 | Permissions. Verified: the camera prompt comes only from the scan action (`WalletSettingsView.swift`). The local network prompt comes only for a local stream. Each Info.plist reason names its use. | Agent | done |

### Boosts And The Wallet

| ID | Item | Owner | Status |
| --- | --- | --- | --- |
| C15 | No feature depends on a boost. No part of a boost goes to the developer. Verified: no fee or developer split in the app or the lib code. | Agent | done |
| C16 | Auto-boost is off by default. Verified: `DEFAULT_ENABLED: bool = false` in musicindex-lib `api/src/boost/settings.rs`. | Agent | done |
| C17 | Review notes name each boost control, with a test wallet and a video (R6). Draft: `docs/runbooks/app-store/review-notes.md`. | Operator | draft |
| C18 | Test wallet with a small balance and a low NWC budget. | Operator | open |
| C19 | App Store text: describe boosts as optional gifts to creators. Promise no earnings and no rewards (Guideline 3.1.5(v)). | Operator | draft: `docs/runbooks/app-store/store-text.md` |

### Content

| ID | Item | Owner | Status |
| --- | --- | --- | --- |
| C20 | Written permission of each station of a default feed (R3). | Operator | draft: `docs/runbooks/app-store/station-permission.md` |
| C21 | Downloads come only from feed enclosures, and no stream is recorded (R4). Verified in `DownloadModel.enqueue`. | Agent | done |
| C22 | Age rating questionnaire of 2025. Streams and feeds of third parties can contain adult words. | Operator | answers saved on 2026-12-24, result 13+: `docs/runbooks/app-store/age-rating.md` |

### Technical Review

| ID | Item | Owner | Status |
| --- | --- | --- | --- |
| C23 | Submit a Release build. The debug launch argument works only in Debug (R6). Verified on 2026-12-16: a Release build ignores the argument (`#if DEBUG` in `FollowsModel`). | Agent | done |
| C24 | The app works on an IPv6-only network. App Review tests on one (Guideline 2.5.5, memory). Test with a NAT64 network on a Mac, or ask the operator to test. | Operator | open |
| C25 | An iPhone app also runs on iPad in compatibility mode, and the reviewer can use an iPad (memory). Run the app on an iPad simulator on x86sim. Done on 2026-12-16 on an iPad Air 11-inch (M4) with iOS 27.2: each tab opens and the app does not crash. Defect K1: the Wallet screen on the simulator said "Rainbrook cannot access the wallet connection in the Keychain." A possible cause is the unsigned simulator build (inference). K1 is closed: on 2026-12-24, the operator installed TestFlight build 4.2 on an iPhone and reported "wallet connected successfully". The message did not show (operator report). | Agent, operator | done |
| C26 | No crash on the current iOS. The deployment target is iOS 17.0. Run the UI tests on x86sim before the upload. Done on 2026-12-16: 1 of 1 UI test passed on iOS 27.2. The UI tests cover only the Library segments. Do this check again before the upload. | Agent | done |
| C27 | `NSAllowsArbitraryLoadsForMedia` is for HTTP radio streams. Explain it in the review notes if App Review asks. | Operator | draft: `docs/runbooks/app-store/review-notes.md` |
| C28 | Accessibility: VoiceOver labels on each control. Apple added Accessibility Nutrition Labels to App Store Connect in 2025 (memory). Fill them only with tested facts. The x86sim audit of 2026-12-16 is below. | Agent, operator | partly done |

#### The Accessibility Audit Of 2026-12-16 (C28)

The agent ran the x86sim accessibility audit on each tab and on the Settings pages of an iPhone 17 Pro with
iOS 27.2. The audit also did a check at the largest text size on the Boosts screen. It found no cut text.

| ID | Finding | Status |
| --- | --- | --- |
| A1 | The Boost message field had no VoiceOver label. | Corrected: the field has the label "Boost message". |
| A2 | The Boost message field accepted text with no wallet (ADR 0048 item 26). | Corrected: the field takes no input with no wallet. VoiceOver does not say "dimmed" for it. |
| A3 | The audit found a hidden control near the Library "Sort and View" button. It is probably a copy of that button. | Open: a person must check it with VoiceOver. |
| A4 | Footers and secondary text have a contrast of 2.93:1 to 3.97:1. These were system secondary colors. | Corrected: all secondary text uses `text-muted` (ADR 0041 item 6, operator choice of 2026-12-30). |
| A5 | Some touch targets are smaller than 44 points. The Copy button of the version line was 40 × 20 points. Select, Sort and View, Paste and the Search field are system controls. | Copy corrected. The system controls stay. |

### Store Metadata

| ID | Item | Owner | Status |
| --- | --- | --- | --- |
| C29 | Screenshots of the real app for the 6.9-inch iPhone. Show the podcast and music features, not only the radio (R3). | Agent, operator | open |
| C30 | Description, keywords, category (Music), copyright, support URL (draft: `docs/runbooks/app-store/support-page.md`), review contact. | Operator | draft: `docs/runbooks/app-store/store-text.md` |
| C31 | Upload to TestFlight first. The workflow `.github/workflows/testflight.yml` makes the build (ADR 0059, operator choice of 2026-12-24). The operator does the steps of `docs/runbooks/app-store/release-signing.md` and starts the first run. Read each upload warning, for example `ITMS-91053` for a missing API reason (memory), and correct it before review. | Agent, operator | upload done, warnings open. Run 51588102508 failed at the archive. Run 51658012730 of 2026-12-24 (`603609f`) passed the archive, the export and the signature check. It failed at the upload with "Invalid Export Compliance Code". The cause: the plist said `YES`, and the app had no encryption record in App Store Connect. The plists now have no encryption key (C4). The upload from `2fff811` passed on 2026-12-24, and the operator reported that the run passed. App Store Connect shows build 4.2 of version 0.1.0. It showed Missing Compliance. The operator answered the questions (standard algorithms, No for France), and the state is Ready to Submit, "Expires in 90 days". The orchestrator session saw the screenshots, not the run page. The operator installed the build on an iPhone and connected a wallet (operator report, 2026-12-24), so K1 of C25 is closed. Open: the upload warnings in the email messages of Apple |

## Next Steps

1. The operator answers D1 to D5 and starts C1 and C2.
2. The orchestrator does B4 (C5).
3. The `website` session writes one musicindex ADR for the legal rows and the boost disclosure of both apps (C7,
   C11, C12). The orchestrator gave it the operator choices of 2026-12-16.
4. The operator publishes the privacy policy and the support page (C10, C30) after D4.
5. A person checks A3 with VoiceOver.
6. The operator gets the test wallet (C18) and the station permissions (C20), and records the video (C17).
7. Upload to TestFlight (C31). Then write the store text and the screenshots, and submit.
