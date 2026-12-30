# Rainbrook architecture

## Purpose

Rainbrook plays stations, live items and on-demand tracks after a user starts playback or a Shortcuts automation starts it.
The user enters the URL in the app.
The source code contains no station URL.

## Data flow

```text
Car Bluetooth connection
  -> Shortcuts automation
  -> PlayRadioIntent
  -> RadioPlayer
  -> AVPlayer
  -> Current iOS audio output

LiveView -> StationsSection -> StationEditorView -> StationStore -> UserDefaults
PlayRadioIntent -> RadioPlayer -> StationStore -> Selected station

SettingsView -> WalletSettingsModel -> WalletStore -> KeychainSecretStore
node settings, stations and Library -> PushDriver -> PushModel (musicindex-api) -> URLSessionPushHTTP -> push sender
iOS device token and notifications -> PushAppDelegate -> PushModel -> KeychainSecretStore and RootView
nostr+walletconnect link -> WalletLinkPresenter -> WalletLink -> WalletStore
WalletSettingsModel -> NWCClient -> URLSessionRelayConnection -> relay

relay /display/events -> RelayClientRunner (musicindex-relay-client) -> TrackInfoModel -> PlayerView and Now Playing
AVPlayer ICY metadata -> IcyMetadataReader (musicindex-stream) -> RadioPlayer.icyText -> IcySync (musicindex-stream) in TrackInfoModel

relay /events (remoteValue) -> RelayClientRunner (musicindex-relay-client) -> BoostModel (BoostPairing)
ICY text -> TrackInfoModel -> BoostModel (BoostTrigger) -> BoostPlan -> BoostPayerRunner -> NWCClient and LNURL -> BoostHistoryFileStore
Boost button -> BoostSheet -> BoostModel.sendManualBoost -> BoostPayerRunner -> BoostHistoryFileStore

api.musicindex.org -> MusicIndexClient -> FollowsModel (Follows) -> PlaylistsView
LiveView -> FollowsModel -> LiveTabModel -> ListRunner -> LiveTabList (musicindex-api) -> MusicIndexHTTP of MusicIndexClient
SearchView and SearchFieldPanel -> ListRunner -> SearchList and ArtistNamesList (musicindex-api)
SearchFieldPanel -> LibraryModel -> fieldNames (musicindex-api)
SearchBrowseView -> ListRunner -> RecentFeedsList, ArtistBrowseList and RecentTracksList (musicindex-api)
BrowserPages (artist name) -> ListRunner -> RecentFeedsList (musicindex-api)
BrowserPages -> BrowserContext -> RadioPlayer.playContext -> PlaybackQueue
LibraryView and LibraryActions -> LibraryModel -> LibraryStore -> LibraryTrackSource -> PlaybackQueue
LibraryActions -> DownloadModel -> DownloadQueue and DownloadStore -> local audio files -> RadioPlayer
PlaylistsView and PlaylistSheets -> PersonalPlaylistsModel -> PersonalPlaylists -> BrowserContext -> PlaybackQueue
BoostSheet -> MusicIndexFFI -> musicindex-api boost routes, preview, fee and texts
RadioPlayer (track source) -> OnDemandPlays -> boostMoments -> TrackInfoModel -> BoostModel -> BoostPlan.decideOnDemand -> BoostPayerRunner
```

Shortcuts owns the Bluetooth trigger.
Rainbrook does not scan for Bluetooth devices or request location access.
Apple supports a trigger for a selected Bluetooth device.
See [Apple's setting triggers](https://support.apple.com/guide/shortcuts/setting-triggers-apde31e9638b/ios).

## Components

| Component | Responsibility |
| --- | --- |
| `ActionGlyph.swift` | ActionGlyph gives the glyph of an action. RemovalAction gives the glyph of each removal for all surfaces (musicindex ADR 0154). |
| `ActionMessage.swift` | ActionMessage holds the undo state. ActionMessageText gets count text from `boostCountText` through MusicIndexFFI. |
| `MusicIndexFFI` boost functions | musicindex-api gives the count text, routes, manual preview, routing fee estimate and sheet texts (ADR 0047 and ADR 0058). |
| `BoostSheet.swift` | BoostSheet shows the lib values and sends manual boosts through BoostModel. |
| `BoostSheetSections.swift` | The sections show the lib routes and texts. SwiftUI keeps the bar dimensions and the disclosure state. |
| `ColorTokens.swift` | ColorTokens holds the shared color tokens. |
| `DownloadQueue.swift` | DownloadQueue orders the download work. |
| `DownloadStore.swift` | DownloadStore stores downloaded audio. |
| `DownloadWhatYouAddSetting.swift` | DownloadWhatYouAddSetting stores the automatic download setting. |
| `GrainTile.swift` | GrainTile gives the grain tile. |
| `HeaderGlow.swift` | HeaderGlow selects the header glow values. |
| `FeedOfPlay.swift` | FeedOfPlay reads the feed of the source that plays, and the feed of the current live song. The info menu and the player lines use it (musicindex ADR 0173). |
| `InfoMenu.swift` | InfoMenu selects the player info menu entries. |
| `LibraryLists.swift` | LibraryLists builds the Library lists. |
| `LibraryStore.swift` | LibraryStore stores Library items. |
| `LibraryTrackSource.swift` | LibraryTrackSource builds a playback source from Library tracks. |
| `ListPreferences.swift` | ListPreferences stores list preferences. |
| `ListSelection.swift` | ListSelection holds the selected list items. |
| `ListSort.swift` | ListSort sorts list items. |
| `LiveTabModel.swift` | LiveTabModel opens the Live tab and keeps its view (musicindex ADR 0140 R-LIVETAB-1). |
| `MoodbarCalculation.swift` | MoodbarCalculation gives the colors of an audio file. MoodbarRecords keeps the records (musicindex ADR 0176). |
| `PageHeader.swift` | PageHeader selects the page header content. |
| `PageMenuGlyph.swift` | PageMenuGlyph gives the glyph of each row of the page menu (musicindex ADR 0166). |
| `PersonalPlaylists.swift` | PersonalPlaylists stores personal playlists and their tracks. |
| `QueueContextTitle.swift` | QueueContextTitle gives the name that the saved queue keeps for a Library list, and its text. |
| `SearchFields.swift` | SearchFields gives the search field list. |
| `SearchListRunner.swift` | ListRunner runs the effects of each crate list and gives its view (musicindex ADR 0125). |
| `SeekPress.swift` | SeekPress holds one touch on the track seek bar. SeekLens gives the content of the lens (musicindex ADR 0176). |
| `SettingsRoot.swift` | SettingsRoot selects the groups, rows and icon tiles of the Settings root. |
| `StationList.swift` | StationList selects station list actions. |
| `TrackSection.swift` | TrackSection selects the visible track rows. |
| `ActionLabel.swift` | ActionLabel shows an action with its glyph. SlashedSymbol draws the slash of a removal. |
| `ActionMessageViews.swift` | ActionMessageViews shows action messages and Undo. |
| `BoostSheetSections.swift` | BoostSheetSections shows auto-boost, boost payments and history. |
| `BoostsSettingsView.swift` | BoostsSettingsView shows boost settings and history. |
| `DownloadModel.swift` | DownloadModel runs downloads and updates their state. |
| `KeyboardDismissal.swift` | KeyboardDismissal closes the keyboard for supported gestures. |
| `LibraryActions.swift` | LibraryActions applies Library and queue actions. |
| `LibraryModel.swift` | LibraryModel connects the Library store to views. |
| `ListControls.swift` | ListControls shows list sort and view controls. |
| `MoodbarModel.swift` | MoodbarModel gives the colors of the current track as images (musicindex ADR 0176). |
| `MoodSeekBar.swift` | MoodSeekBar shows the track seek bar of the player screen. SeekLensOverlay shows its lens (musicindex ADR 0176). |
| `MoreSheet.swift` | MoreSheet shows the available item actions. |
| `PageHeaderView.swift` | PageHeaderView shows the page header and its glow. |
| `PersonalPlaylistPage.swift` | PersonalPlaylistPage shows and edits a personal playlist. |
| `PersonalPlaylistsModel.swift` | PersonalPlaylistsModel connects personal playlists to views. |
| `PlaybackSettingsView.swift` | PlaybackSettingsView shows playback settings. |
| `PlaylistSheets.swift` | PlaylistSheets shows playlist creation and selection sheets. |
| `PlaylistsView.swift` | PlaylistsView shows public and personal playlists. |
| `ReorderRow.swift` | ReorderRow shows a reorderable track row. |
| `SearchFieldPanel.swift` | SearchFieldPanel shows the field list. SearchExamples shows the example queries. |
| `SegmentedControl.swift` | SegmentedControl shows a segmented control. |
| `SelectionBar.swift` | SelectionBar shows actions for selected items. |
| `StationsSection.swift` | StationsSection shows stations and their actions in Live. |
| `SupportLinksSheet.swift` | SupportLinksSheet shows support links. |
| `TokenColor.swift` | TokenColor converts shared color tokens for SwiftUI. |
| `AutoBoostLine` | AutoBoostLine selects the on-demand auto-boost line (ADR 0036 §The signals). |
| `BoostOverride` | BoostOverrides stores the choices for each target (ADR 0036 §Overrides). |
| `BrowserContext` | BrowserContext holds the tracks of a release or playlist (ADR 0057 §The sources of a context). |
| `BrowserRoute` | BrowserRoute names a browser destination (ADR 0057 §The pages). |
| `BrowserTabs` | BrowserTabs holds the tab selection (ADR 0057 §The tabs). |
| `DailySongRecord` | DailySongRecord holds the daily song payment record (ADR 0036 §The limits). |
| `EpisodePlaySongs` | EpisodePlaySongs reads the songs of an episode play, keeps the song visits that wait, and gives the player the shown song, the rows of the song list and the positions of **Previous** and **Next** (ADR 0047 §The value of an on-demand item, ADR 0035 §The songs of an episode). |
| `Follows` | FollowList holds the follows and FollowFileStore stores them (ADR 0057 §Follows). |
| `LiveDotStyle` | LiveDotStyle gives the live dot style (ADR 0057 §The shared interface rules). |
| `LiveTab` | LiveTab gives the URLs of a crate Live tab row and the empty follow test (musicindex ADR 0125). |
| `MusicIndexAPI` | MusicIndexClient reads the musicindex API (ADR 0057 §The data source). |
| `OnDemandPlays` | OnDemandPlays tracks on-demand plays and their boost moments (ADR 0036 §Auto-boost of an on-demand item). |
| `PlaybackQueue` | PlaybackQueue holds the current item, context, **Queue** and history (ADR 0034 §The parts of the queue). |
| `QueueToolText` | QueueToolText gives the text of each reason why a tool of the queue bar is not available (ADR 0034 §The tool bar of the queue screen). |
| `QueueSettings` | QueueSettings stores **At end of queue** (ADR 0034 §The end of the queue). |
| `SeekBarLook` | SeekBarLook is the value of the setting **Seek bar** (ADR 0035 §The seek of an on-demand item). |
| `UITestQueueState` | UITestQueueState gives the UI tests one queue and one Library for each reason of the queue bar. |
| `TransportModel` | TransportModel selects the transport for the audio source (ADR 0035 §The sources). |
| `AutoBoostSettingsView` | AutoBoostSettingsView shows the auto-boost settings and overrides with the lib count text (ADR 0047 §Settings). |
| `BoostOverrideSheet` | BoostOverrideSheet changes an override (ADR 0036 §Overrides). |
| `BrowserPages` | BrowserDestinations and BrowserPage show browser pages. The lib gives the count text (ADR 0057 §The pages). |
| `DailyLimitPicker` | DailyLimitPicker selects a daily limit and shows the lib count text (ADR 0047 §The limits). |
| `FollowsModel` | FollowsModel loads follows and their live items (ADR 0057 §Follows). |
| `LibraryView` | LibraryView shows artists, releases and tracks in the Library (ADR 0044). |
| `LiveDot` | LiveDot shows the live marker (ADR 0057 §The shared interface rules). |
| `LiveView` | LiveView shows live items and new releases (ADR 0057 §The Live tab). |
| `QueueView` | QueueView shows and changes the queue (ADR 0034 §The parts of the queue). |
| `RootView` | RootView shows the tabs and mini player (ADR 0057 §The tabs). |
| `SearchView` | SearchView shows search controls and results (ADR 0057 §Search). |
| `RainbrookApp` | Creates the SwiftUI scene. |
| `PlayerView` | Shows the artwork, the status, the transport controls, the info menu and the Boost button (ADR 0058 items 39 to 51). |
| `SettingsView` | Shows the Settings root and its screens (ADR 0058). |
| `StationEditorView` | Adds a station or changes a station (ADR 0054). |
| `PlaybackState` | Names the playback states and their status titles. |
| `ChimeSetting` | Stores the chime setting and selects the states that play the chime. |
| `QueuePreload` | Selects the next queue item to preload and the time of the preload (ADR 0034 §The preload of the next item). |
| `LoadedAudio` | Measures the loaded audio ahead of the play position, for the display delay. |
| `PlayerScreenModel` | Selects the status text and the Play or Stop control for the player screen. |
| `StreamAddress` | Validates the URL before storage or playback. |
| `Station` | Holds and validates the name, the streams and the live value address of a station (ADR 0054). |
| `StationStore` | Reads and writes the station list and the selected station in UserDefaults (ADR 0054). |
| `PlaybackRequest` | Controls if playback can continue after an interruption. |
| `RadioURLAction` | Accepts the Play and Stop control URLs. |
| `RadioPlayer` | Owns one AVQueuePlayer, the audio session, observers, and remote controls. It plays the alternate stream when the primary stream fails (ADR 0054). |
| `PlayRadioIntent` | Starts the selected station and waits for playback. |
| `StopRadioIntent` | Stops playback and cancels pending connection work. |
| `RadioShortcuts` | Makes the Play and Stop actions discoverable. |
| `NWCConnection` | Parses and validates a Nostr Wallet Connect connection URI. |
| `WalletLink` | Asks the questions of a connection link, then stores the connection (ADR 0007). |
| `WalletLinkPresenter` | Shows the questions of a connection link above each open sheet. |
| `WalletSummary` | Holds the wallet facts that the settings sheet shows for a connected wallet. |
| `SpendingLimit` | Holds the daily sats limit and the quantity spent today. |
| `NostrKeys` | Makes and checks Schnorr signatures for Nostr events. |
| `NostrEvent` | Builds and signs a Nostr event. |
| `NIP44` | Encrypts and decrypts wallet messages with NIP-44 version 2. |
| `NIP04` | Encrypts and decrypts wallet messages for an older wallet with NIP-04. |
| `RelayMessage` | Names the relay filter and the client and relay messages of NIP-01. |
| `RelayConnection` | Sends and receives relay text messages for NWCClient. |
| `NWCClient` | Sends a wallet info request to the relay and reads the reply. |
| `SecretStore` | Reads, writes and deletes the stored wallet connection URI. |
| `WalletStatusText` | Selects the status text for the Wallet section of Settings. |
| `KeychainSecretStore` | Stores the wallet connection URI or the push registration in the Keychain. |
| `PushModel` | Runs the push choices and the push registration of musicindex-api, and opens the show of a tapped notification (musicindex ADR 0172 R-PUSH-9). |
| `PushHTTP` | Makes the requests to the push sender. `URLSessionPushHTTP` sends them and follows no redirect. |
| `PushDriver` | Connects PushModel to the node settings, the stations, the Library and the notifications of iOS. |
| `URLSessionRelayConnection` | Opens a relay connection with a WebSocket task. |
| `WalletSettingsModel` | Selects the state and controls for the Wallet section of Settings. |
| `WalletSettingsView` | Shows the paste, scan, test and disconnect controls for the wallet. |
| `QRScannerView` | Scans a QR code and returns the wallet connection text. |
| `RelayClientRunner` | Does the requests and the timers of the relay event stream client and the Socket.IO client of `musicindex-relay-client`, through `MusicIndexFFI` (musicindex ADR 0121). The crate parses the relay address and the lines, and applies the reconnect and backoff rules. It also decodes the display states and the Socket.IO payloads, and gives the display delay. |
| `IcySync` | The binding object of `musicindex-stream`. It keeps the last display states, and selects the relay track that the ICY text or the HLS segment frame names (ADR 0011, ADR 0024, ADR 0030). The crate also parses the ICY text, selects the lines and reads the HLS playlists and the HLS window. |
| `TrackDateText` | Gives the date text of the lines in the locale of the phone (ADR 0031 rule 7). |
| `ArtworkPolicy` | Accepts or rejects artwork data, and gives its cache key. |
| `ArtworkFrames` | Selects the frames and the delays of an animated image, in the URL artwork limits (ADR 0015). |
| `LRUCache` | Holds a fixed number of entries, or a fixed total cost, and removes the oldest entry first. |
| `CachedLoads` | Gives a value from its cache, or from one shared load for each key (ADR 0033, ADR 0049). |
| `Cover` | Holds the exact address text and the source of a cover. `CoverRequest` selects the address of the original or of the copy, and `CoverSide` the decode side (ADR 0049). |
| `CoverStore` | Gives the data of an original or of a copy from the disk cache or from one download, and limits the downloads. It decides when the app asks for no copy (ADR 0049). |
| `CoverDiskCache` | Keeps the downloaded covers in the cache folder, with a size limit (ADR 0049). |
| `URLSessionCoverHTTP` | Downloads a cover or a relay image with URLSession and a byte limit. |
| `RelayStatusText` | Selects the relay status text for the Live value address section of Settings. |
| `NetworkPathSummary` | Holds one network path update, and tells if a reconnect is necessary. |
| `URLSessionEventStream` | Opens the relay event stream and reads the relay snapshot with URLSession. |
| `NetworkPathMonitor` | Watches the network path with NWPathMonitor. |
| `ArtworkLoader` | Decodes the covers and the player artwork off the main thread, with one memory cache for the covers and one for the player (ADR 0049). |
| `IcyMetadataReader` | Reads the Icecast stream title, or the ID3 items and the segment frame of an HLS stream, from the playing item, off the main thread. |
| `TrackInfoModel` | Runs the relay client while playback is connecting or playing, and selects the track and the artwork for the player screen and Now Playing. |
| `BoostPairing` | Selects the live value payload that pays a completed relay track (ADR 0036). |
| `BoostTrigger` | Decides when the listener heard a track from its start to its end, tells a switch back from a repeat, and ends a candidate at a chapter change (ADR 0036, ADR 0024). |
| `BoostSettings` | Stores the boost settings in UserDefaults and gives the lib sender. The binding supplies the settings rules (ADR 0047). |
| `BoostPlan` | Decides if the app pays a boost, and gives its parts or its skip reason (ADR 0036). |
| `BoostSplit` | Divides a boost amount among the payable destinations of a live payload (ADR 0036 §The split). It gets each part in millisats from `musicindex-value` through `MusicIndexFFI` (musicindex ADR 0117 R-CORE-8). |
| `boostRecordJson`, `boostTlvRecords` | The binding makes boost records and TLV records. Swift has no BoostRecord file (ADR 0023). |
| `BoostShowState` | Keeps the title of the last show payload, and the index title and RSS URL of each payload feed (musicindex ADR 0146, ADR 0047 §The payment). It gives the boost context with the show that plays. The binding selects the show. |
| `NWCPayment` | Holds the keysend and the lightning address data for one NWC payment. |
| `bolt11AmountMsat` | The binding reads the millisats of an invoice. Swift has no Bolt11 file. |
| `lightningAddress…` | The binding makes Lightning address requests and checks their answers. Swift has no LightningAddress file (ADR 0023). |
| `BoostPayerRunner` | BoostPayer.swift runs the HTTPS and wallet effects of the lib BoostPayer. The lib selects payments and retries, and gives the stored part results (ADR 0047). |
| `BoostStatusText` | Selects the boost result text for the Wallet section of Settings. |
| `BoostHistoryFileStore` | BoostHistory.swift keeps file I/O and atomic writes. The lib owns history entries, list rules, JSON and result text (ADR 0047). |
| `BoostModel` | Runs boosts and retries, supplies entry ids and dates, and publishes the lib history entries and manual preview (ADR 0047). |
| `BoostHistoryList` | BoostHistoryView.swift shows the lib entries, result texts, footer and count text. Swift formats each date from Unix seconds and each fractional sat amount (ADR 0058). |
| `BoostSheet` | Sends a manual boost, and shows **Auto-boost**, **Payments** and **Boost history** (ADR 0058 items 52 to 58). |

The Xcode target compiles the Swift source files into the app.
The Swift package exposes the `Rainbrook` app library and an internal `RainbrookCore` target.
The app target depends on the core target.
Its UI and playback files use an iOS compilation condition so host tests do not need Apple frameworks.
The app has one player instance on the main actor.
Its URL actions and App Intents use that same instance.

## xtool packaging

`xtool.yml` selects the `Rainbrook` library product for the app.
xtool supplies the executable entry point from the app's SwiftUI `@main` declaration.
The package and the Xcode target use Swift 6 language mode and an iOS 17 deployment target.
`scripts/check.sh` runs the core tests and the iOS build. See [ADR 0005](../adr/0005-swift-6-and-check-script.md).

`Configuration/xtool-info.plist` supplies literal runtime settings.
It contains no Xcode build variables.
xtool supplies the bundle identifier, executable name, and minimum OS version from its configuration and the package.
The overrides retain background audio, HTTP media access, local network access text, and iPhone orientations.
The icon uses `iconPath`. The privacy manifest, `chime.wav` and the App Intents metadata use the root `resources` list.
See xtool's [configuration schema](https://github.com/xtool-org/xtool/blob/main/Sources/PackLib/PackSchema.swift) and [plist assembly](https://github.com/xtool-org/xtool/blob/main/Sources/PackLib/Planner.swift).

The Swift package compiles `RadioIntents.swift` like the Xcode target.
xtool does not extract App Intents metadata ([issue 145](https://github.com/xtool-org/xtool/issues/145)).
Its [packer](https://github.com/xtool-org/xtool/blob/main/Sources/PackLib/Packer.swift) has no metadata stage.
`Configuration/AppIntents/Metadata.appintents` holds the metadata that xcodebuild generates, made by `scripts/generate-app-intents-metadata.sh` (ADR 0003).
It names the intent types by module (`Rainbrook`) and mangled type name, which match in both builds.
xtool copies this directory to the app bundle root before it signs the app, so `xtool dev` signs one time.
Do not add files to an app that xtool signed, and do not install a signed app again with `xtool install`.
xtool signs again and adds a second `XTL-<team>.` prefix to the bundle ID.
See [ADR 0003](../adr/0003-committed-app-intents-metadata.md).

xtool also does not compile a String Catalog.
`Configuration/Localization/` has the compiled text of the three catalogs in `Rainbrook/`.
`scripts/build-strings.sh` makes it, and the gate compares it with a new compile (musicindex ADR 0162).
iOS does not read `fr` when `fr-CA` has no text for a key. It shows the key.
`scripts/check-strings.py --update` thus writes a complete `fr-CA` from `fr` and `Configuration/fr-CA.json`.

As a fallback, Shortcuts can use **Open URLs** with `rainbrook://play` or `rainbrook://stop`.
These actions open the app and can require device unlocking.
They do not provide the background launch behavior of `AudioPlaybackIntent`.
The URL handler uses only the saved stream and rejects additional URL parameters.
It cannot change the stream setting from an external URL.
Each build registers the same scheme and supports these URL actions.

## Playback rules

The queue plays **Queue** before the remaining context (ADR 0034 §The parts of the queue).
For a track, **Previous**, **Next** and seek control the play position (ADR 0035 §Previous and Next of a track, §The seek of an on-demand item).
An on-demand play has a boost moment, and target overrides can change its auto-boost (ADR 0036 §Auto-boost of an on-demand item, §Overrides).

The two intents adopt `AudioPlaybackIntent` and set `openAppWhenRun` to `false`.
Apple defines this protocol for intents that change audio playback.
See [AudioPlaybackIntent](https://developer.apple.com/documentation/appintents/audioplaybackintent).

The audio session uses the playback category.
The app declares the `audio` background mode.
Apple documents this mode for audio content that continues in the background.
See [background execution modes](https://developer.apple.com/documentation/xcode/configuring-background-execution-modes).

- A repeated Play request keeps an active connection to the same stream.
- The player activates and deactivates the audio session on a serial background queue, not on the main thread. See [ADR 0006](../adr/0006-audio-session-off-main-thread.md).
- If the chime setting is on, `chime.wav` plays in a loop while the state is `connecting`. It stops at all other states.
- AVPlayer controls the buffer. After a stall, the state is `connecting` and the player calls `play()` again. See [ADR 0014](../archive/adr/0014-player-screen-with-boost-button.md).
- The Play intent returns success after AVPlayer reports playback.
- Invalid settings and connection failures return an error to Shortcuts.
- Stop releases the player item and cancels the connection timeout.
- Pause from a remote control has the same behavior as Stop for this live stream.
- A subsequent Play request connects to the live stream again.
- iOS controls output selection.
- The app does not change the system volume.

An audio output disconnection stops playback and cancels interruption recovery.
Playback continues after a call only with the system's resume option and the same output device identifiers.
A Stop request during a call prevents subsequent automatic playback.
Apple describes output changes in [Responding to audio route changes](https://developer.apple.com/documentation/avfaudio/responding-to-audio-route-changes).

AVPlayer handles temporary buffering.
The app allows 20 seconds for each connection or buffering period.
After an error, the user or a new Shortcut action must request playback again.
This version does not retry the connection automatically after an error.

## Settings and network access

URL validation accepts HTTP and HTTPS with a host and a valid port.
It rejects empty values, embedded credentials, whitespace in the URL, and fragments.
If validation fails, the last saved URL stays unchanged.
Saving a different valid URL stops current playback.

The URL is stored in the app's UserDefaults domain.
UserDefaults stores settings without encryption, so this version targets public stream URLs.
See [Apple's UserDefaults documentation](https://developer.apple.com/documentation/foundation/userdefaults).
The privacy manifest declares the app settings reason `CA92.1`.

HTTPS is preferred.
The media-only ATS exception permits HTTP streams loaded through AVFoundation.
It does not disable ATS for URLSession.
See [NSAllowsArbitraryLoadsForMedia](https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity/nsallowsarbitraryloadsformedia).
The local network usage description covers stream servers and a node on the user's network.

## Validation limits

Core tests cover URL validation, settings preservation, duplicate Play requests, and interruption recovery decisions.
They also cover the player screen status and the Play or Stop control.
They also cover control URLs and rejection of external stream overrides.
These tests do not execute AVPlayer, App Intents, or SwiftUI.
Syntax checks do not prove compatibility with the Apple SDK.
The SwiftPM target compiles for iOS with Xcode's SDK. The xtool build with the committed metadata has not been installed on a device.
The [device checks](../runbooks/iphone-setup.md#device-checks) must test the complete playback path.

The first version excludes CarPlay screens, station lists, recording, authentication, and custom codec support.
The car can use its standard Bluetooth audio controls.
Store distribution also needs release validation.
