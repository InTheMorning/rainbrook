# ADR 0052: The bundle ID is org.musicindex.rainbrook

- Status: accepted on 2026-12-15. The operator gave the bundle ID `org.musicindex.rainbrook` and approved this
  record. The visual acceptance criteria are open.
- Date: 2026-12-15
- Bar: difficult to change. A new bundle ID makes a new app on the iPhone, and the new app does not get the data of
  the old app. The choice also crosses repositories: Rainbrook for Android has the same application ID.
- Changes: [ADR 0029](0029-the-app-name-is-rainbrook.md) Decision 2, and the control kind of Decision 3. The other
  items of ADR 0029 do not change.
- Related: Rainbrook for Android ADR 0001 R-ANDROID-3
  (`~/build/rainbrook-android/docs/adr/0001-the-repository-the-application-id-and-the-sdk-levels.md`) gives the
  application ID `org.musicindex.rainbrook`, by the operator choice of 2026-12-15.

## Context

ADR 0029 gives the bundle ID `org.rainbrook.Rainbrook`. The log subsystem, the dispatch queue labels and the
Keychain service start with it.

On 2026-12-15 the operator gave the application ID `org.musicindex.rainbrook` to Rainbrook for Android, before its
first release. The operator owns the domains `musicindex.org` and `rainbrook.org` (Android ADR 0001 R-ANDROID-3
item 3). On the same day the operator gave the same ID to the iPhone app.

The shared skill `macos-notary` gives the form `<prefix>.<app>` for each app of the owner. The prefix is the reverse
DNS of a domain of the owner. The app part is the app name in lower case. Each other reverse-DNS name of the app is `<prefix>.<app>.<part>`. The
ID `org.musicindex.rainbrook` has this form, with the prefix `org.musicindex`.

Rainbrook has no release. It is installed only on the iPhone of the operator.

## Decision

1. The bundle ID is `org.musicindex.rainbrook`. The bundle ID of the UI test runner is
   `org.musicindex.rainbrook.uitests`.
2. Each other reverse-DNS name of the app starts with the bundle ID:
   - The log subsystem is `org.musicindex.rainbrook`.
   - A dispatch queue label is `org.musicindex.rainbrook.<part>`, for example
     `org.musicindex.rainbrook.keychain`.
   - The Keychain service of the wallet connection is `org.musicindex.rainbrook.nwc`.
   - The URL type name (the control kind) is `org.musicindex.rainbrook.control`.
   - The exported type of a queue row is `org.musicindex.rainbrook.queue-item`.
   - The background download session is the bundle ID with `.downloads`. Its fallback text is
     `org.musicindex.rainbrook.downloads`.
3. These names do not change:
   - the display name Rainbrook and the URL scheme `rainbrook://`
   - the machine names of ADR 0029 Decision 4
   - the UserDefaults keys with `rainbrook.` and the Application Support folder `Rainbrook/`
4. The app does not move the data of the old app. iOS installs the new bundle ID as a new app. The old app keeps
   the wallet connection in the Keychain and its stations and settings. It also keeps its Library, downloads,
   playback log and boost history.

   The operator enters the wallet connection and the stations again. The app has no migration code. The reason:
   iOS gives an app no access to the container of another app. A Keychain item goes to another app only through a
   shared access group, and the old app has no access group.
5. After the operator moves to the new app, the operator can delete the old app from the iPhone.
6. Records with a date before 2026-12-15 keep the ID `org.rainbrook.Rainbrook` and the names that start with it,
   because they are history. In those records, these names mean the names of Decisions 1 and 2.

## The change

One commit changed each place below. A grep for `org.rainbrook` found these places at `6054c8c`:

| File | Name now |
| --- | --- |
| `xtool.yml` | `bundleID: org.rainbrook.Rainbrook` |
| `Rainbrook.xcodeproj/project.pbxproj` | `PRODUCT_BUNDLE_IDENTIFIER` (2 lines) |
| `UITests/RainbrookUITests.xcodeproj/project.pbxproj` | `PRODUCT_BUNDLE_IDENTIFIER = org.rainbrook.RainbrookUITests` |
| `UITests/RainbrookUITests/LibraryPlaylistsUITests.swift` | `XCUIApplication(bundleIdentifier:)` |
| `Rainbrook/Info.plist`, `Configuration/xtool-info.plist` | `CFBundleURLName` `org.rainbrook.control` |
| `Rainbrook/KeychainSecretStore.swift` | the queue label and the service `org.rainbrook.Rainbrook.nwc` |
| `Rainbrook/BoostModel.swift`, `FollowsModel.swift`, `PlaybackLogStore.swift` | the log subsystem |
| `Rainbrook/RadioPlayer.swift`, `IcyMetadataReader.swift`, `NetworkPathMonitor.swift` | the queue labels |
| `Rainbrook/ReorderRow.swift` | the exported type `org.rainbrook.queue-item` |
| `Rainbrook/DownloadModel.swift` | the fallback of the download session |
| `docs/runbooks/ui-tests.md`, `docs/runbooks/iphone-setup.md` | the bundle ID in the steps |
| `AGENTS.md` | the bundle ID and ADR 0029 |
| `docs/adr/README.md` | the rows of ADR 0029 and this ADR |

`xtool/Rainbrook.app` is the operator build, not a source file. The next build of the operator gives it the new ID.

## Consequences

- The next install on the iPhone shows a second Rainbrook icon. Shortcuts and Siri show the actions of the new app
  only after its first start.
- `Configuration/AppIntents/Metadata.appintents` has no bundle ID, so it does not change.
- Inference, not tested: xtool registers the new bundle ID as a new App ID with the Apple account of the operator. A
  free Apple account can register only a small number of new App IDs in each 7 days.
- No test enforces Decisions 1 and 2, because no incident broke them. The grep of the acceptance criteria is the
  check.

## Acceptance criteria

### Mechanical

- `scripts/check.sh` passes.
- `grep -rn "org\.rainbrook" Rainbrook UITests Configuration xtool.yml Rainbrook.xcodeproj docs/runbooks AGENTS.md`
  finds nothing.
- `plutil -p` (or `grep`) of the built `Info.plist` shows `CFBundleIdentifier` `org.musicindex.rainbrook`.

### Visual

A person must examine these items on an iPhone. Report each item as open until a person completes that check.

- The new app installs beside the old app, with the name Rainbrook and the icon of ADR 0029 Decision 6.
- After the operator enters the wallet connection again, **Settings** shows the wallet as connected, and a manual boost
  pays.
- Shortcuts shows **Play Rainbrook** and **Stop Rainbrook** for the new app, and `rainbrook://play` starts the saved
  station.
