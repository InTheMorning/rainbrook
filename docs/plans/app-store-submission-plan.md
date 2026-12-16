# Plan: Submit Rainbrook To The App Store

- Date: 2026-12-16
- Status: draft for the operator. This plan is advisory. It makes no binding rule. Each decision in §Operator
  decisions needs an ADR before the code changes.
- Examined: Rainbrook `40d1fae`, musicindex-lib `7e6e943`, the binary `xtool/Rainbrook.app` of `b1dd9ea`.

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
that lib revision in Rainbrook. The orchestrator session got this task on 2026-12-16, because the Rainbrook session
cannot write a clone of `stophammer-parser`. musicindex ADR 0116 R-APPLICENSE-4 applies: code of a second author comes in only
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
| Age rating | The 2025 questionnaire. Third-party streams can carry adult words. Answer honestly (2.3.6). | open |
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
- The optional **From** name goes in each boost to the recipients (`BoostSettings.senderName`).
- The feed hosts and the stream servers see the IP address of the phone.

The app has no analytics and no account. The answer "Data Not Collected" is correct only if the servers of the
operator keep no request data longer than the request. That fact depends on the logs of `api.musicindex.org` and
of the relay (D4).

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
- D5. **France.** File the French encryption declaration, or remove France from the countries of the app (B3).

## Next Steps

1. The operator answers D1 to D5.
2. B1 (privacy manifest) has its two entries. B4 (the `stophammer-parser` license permission) is with the
   orchestrator.
3. Write the privacy policy and the support page (B2), then add the Settings row.
4. Add `ITSAppUsesNonExemptEncryption` with the answer of D5 (B3).
5. Make an archive with Xcode on x86sim. Read its privacy report, and correct the manifest.
6. Upload to TestFlight. The upload checks find most manifest and Info.plist defects before a human review.
7. Write the review notes and the screenshots, then submit.
