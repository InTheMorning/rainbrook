# ADR 0007: NWC wallet configuration

- Status: accepted. The visual acceptance criteria are open.
- Date: 2026-10-04
- Changed by: [ADR 0039](0039-a-custom-daily-limit-and-no-limit.md)
- Changed by: [ADR 0058](0058-the-tabs-settings-live-tab-pages-player-and-boost-sheet.md), which restates [ADR 0048](../archive/adr/0048-the-tabs-settings-pages-player-and-boost-sheet.md) and ADR 0040.
- Revised: 2026-12-07. musicindex ADR 0123 moved the URI parse, the events, the signatures and the ciphers to
  musicindex-lib. §Validation, §Encryption and signatures, §Module boundaries, the Consequences, the Invariants and
  the mechanical criteria changed in this record.
- Operator choice, orchestrator default of 2026-12-24, the operator can change it: at the first start of a new
  installation, the app deletes the wallet connection of the earlier installation. §Storage has the rule.
- Operator choice, 2026-12-25: a sub-wallet of Alby Hub must work, and its holder has only one connection link. The
  app thus registers the URL scheme `nostr+walletconnect`. §Connection link has the rules.
- Class: situational. Supersede this record when the wallet connection method or its storage changes.
- Related: [ADR 0014](../archive/adr/0014-player-screen-with-boost-button.md) puts all configuration in the settings sheet. [ADR 0006](0006-audio-session-off-main-thread.md) keeps blocking calls off the main thread.

## Context

The user wants value-for-value (V4V) payments while the stream plays, as podcast 2.0 apps do.
The wallet connection uses Nostr Wallet Connect (NWC, NIP-47).
The user copies a connection URI from a wallet. The URI has this shape:

```text
nostr+walletconnect://<wallet service public key>?relay=wss://<relay>&secret=<client secret>&lud16=<optional address>
```

- The public key and the secret are 64 hexadecimal characters.
- The URI can contain more than one `relay` parameter.
- The secret signs and encrypts the payment requests. A person with the secret can spend from the wallet. The wallet budget is the maximum.

The app stores its other settings in UserDefaults without encryption ([architecture overview](../architecture/overview.md#settings-and-network-access)).
That storage is not safe for the secret.

This record includes only the configuration: entry, validation, storage, spending limit, connection test and disconnection.
A different record will include the payments, the value data source and the payment schedule.

## Decision

### Scope

- The first version stores and tests a wallet connection. It sends no payment.
- Without a wallet connection, the app plays as before.

### Settings

The settings sheet gets a **Wallet** section with these items:

- When no wallet is connected:
  - **Paste Connection** is a SwiftUI `PasteButton`. It reads the URI from the clipboard one time, when the user taps it. iOS shows no paste permission alert for this system button.
  - **Scan QR Code** opens the camera and reads a QR code that contains the URI.
- When a wallet is connected:
  - The relay host, the first 8 characters of the wallet public key, and the `lud16` address if the URI has one.
  - **Test Connection**.
  - **Disconnect**, which deletes the stored URI.
- **Daily limit**: the maximum sats that the app pays in one local calendar day. The default is 1000 sats.
- After the app saves the secret, it does not show the secret again.

### Connection link

The app registers the URL scheme `nostr+walletconnect`. A tap on such a link in a wallet or on a web page opens the app.

A different app can send the link, so a link can come from a person who wants to change the wallet of the listener.
These rules apply:

1. The app validates the link before it asks a question. An incorrect link shows the error, and the stored connection
   does not change.
2. The app shows "Connect this wallet?" with the relay host and the first 8 characters of the wallet key. It stores
   nothing before the listener selects **Connect**.
3. If a different connection is stored, the app then shows "Replace the connected wallet?". It stores nothing before the
   listener selects **Replace**. With the same connection, the app does not show this question.
4. If the app cannot read the stored connection, it stores nothing and shows the error.
5. A link that arrives while a question is open has no effect.
6. No question, result or log contains the URI or the secret.

`WalletLink` in `RainbrookCore` has the rules. `WalletLinkPresenter` in the app shows the questions in a window above
each open sheet.

**Paste** and **Scan QR Code** show only with no connected wallet. They need no question, because the listener starts
them in the app.

### An isolated connection

A sub-wallet is an isolated connection of Alby Hub. It has its own balance. The app needs no special case for it:

- The hub lists `pay_keysend` for it when the node backend supports keysend. LDK and LND support it. Phoenixd and Bark
  do not (source of Alby Hub at `edcdd981`).
- The hub keeps a fee reserve for each payment: 1 % of the amount, with a minimum of 10 sats. If the balance is less
  than the amount and the reserve, the hub refuses the payment with `INSUFFICIENT_BALANCE`. The boost history shows the
  error for each part.

### QR code scanning

- The scanner uses VisionKit `DataScannerViewController` for QR codes.
  The deployment target is iOS 17, and all iPhones with iOS 17 have the A12 chip or a newer chip that VisionKit requires.
- The app asks for camera access only when the user taps **Scan QR Code**. `NSCameraUsageDescription` gives the reason.
- If `DataScannerViewController.isSupported` is false, the app hides the button and shows the paste method only.
- `isAvailable` can depend on camera access. The app examines it after the permission step. If it is false, the app shows the camera access message and does not open the scanner.
- The scanner passes the text to the same `NWCConnection` validation as the paste method. It closes after the first valid URI.

### Daily limit

- `SpendingLimit` in `CitizenRadioCore` decides if a payment fits in the remaining amount for the day.
- The limit and the amount spent today go in UserDefaults. They are not secret.
- A new local calendar day resets the amount spent.
- This record stores the limit. The payment record will apply it to each payment.
- The wallet budget stays in force. The lower of the two limits stops the payments.

### Validation

`NWCConnection` in `RainbrookCore` calls `parseNwcUri` of musicindex-lib. musicindex ADR 0123 R-NWC-2 item 1 owns
the conditions of a correct URI. `NWCConnection` gives the part that is not correct: the scheme, the wallet key, the
relay or the secret.

An invalid URI shows an error, and the stored connection does not change.
The error message does not contain the URI or the secret.

### Storage

- `NWCStore` stores the complete URI in the Keychain as a generic password.
- Accessibility: `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`.
  - The app plays while the phone is locked, so payments must read the secret after the first unlock.
  - `ThisDeviceOnly` keeps the secret out of backups and other devices.
- The item is not synchronizable through iCloud Keychain.
- iOS can keep the item after the user deletes the app. Thus the app deletes the item at the first start of a new
  installation, before it reads the wallet. If the deletion fails, the next start tries again.
- An update is not a new installation. If the app has settings or files, the item stays. `WalletCleanup` finds this
  difference.
- Keychain calls run on a background queue, as ADR 0006 requires for blocking calls.
- The URI and the secret do not go into UserDefaults, logs, Now Playing information, crash reports or error messages.

### Connection test

**Test Connection** sends a NIP-47 `get_info` request through the first relay and waits at most 10 seconds.

- The app shows the result: the wallet alias, if the wallet sends it, and the supported methods.
- If the wallet does not support `pay_keysend`, the app shows a warning. Podcast 2.0 streaming payments use keysend.
- The WebSocket connection uses `URLSessionWebSocketTask` with async calls. No network call runs on the main thread.

### Encryption and signatures

- musicindex-lib makes and reads each NIP-47 event through the binding `MusicIndexFFI` (musicindex ADR 0117 and
  ADR 0123 R-NWC-2 items 2 to 4). That record owns the signatures, the selection of NIP-44 or NIP-04, and the checks
  of an info event and of a response event.
- The app has no Swift cryptography and no package dependency for the wallet.

### Module boundaries

- `RainbrookCore` contains all logic that Linux tests can examine:
  `NWCConnection`, the wallet summary, the daily limit, the relay messages and `NWCClient`.
- `NWCClient` keeps the relay connection, the subscriptions and the time limits. It calls musicindex-lib through
  the protocol `NWCMessages`. The app uses `BindingNWCMessages`. A test can give a request event with a known id.
  Then a signed response event of the case file of musicindex-lib refers to that request.
- `RainbrookCore` defines two protocols for the parts that need iOS:
  - `SecretStore` reads, writes and deletes the URI.
  - `RelayConnection` sends and receives relay text messages.
- The app target supplies `KeychainSecretStore` and `URLSessionRelayConnection`. Tests use fakes of the two protocols.
- `NWCClient` uses only these protocols. It does not import Security or use `URLSession` directly.
- The Xcode project lists each file of `RainbrookCore`. Only a Mac build can examine that project file.

### Test wallet

The tests use Alby Hub. It supports NWC with NIP-44 encryption and `pay_keysend`.

## Non-goals

- Payments of any kind: keysend, invoices, boosts and streaming payments.
- The value data source, such as `podcast:value` in a feed.
- Notifications from the wallet (NIP-47 kinds 23196 and 23197).
- More than one wallet connection.
- A link that the app sends to a wallet to ask for a connection. The app only receives a connection link.

## Alternatives considered

- **Store the URI in UserDefaults.** UserDefaults does not encrypt, and backups include it.
- **`kSecAttrAccessibleWhenUnlocked`.** Payments during locked playback could then not read the secret.
- **iCloud Keychain synchronization.** It copies a spending key to other devices without a user action.
- **A text field for the URI.** Paste from a button keeps the secret off the screen and out of the keyboard history.
- **QR code scanning with `AVCaptureMetadataOutput`.** It needs more code than VisionKit. Its `startRunning()` blocks, so it also needs a background queue.
- **No daily limit in the app.** The wallet budget alone can be too high, because a person can set a large budget when they make the connection.
- **Only paste and scan, with no URL scheme.** A link needs fewer steps. Other apps can register the same scheme, and iOS does not guarantee which app opens it. Thus paste and scan stay.
- **A binary Nostr SDK, such as Rust bindings in an XCFramework.** Linux tests cannot load it, and it makes the xtool build larger.
  musicindex ADR 0117 and ADR 0123 subsequently selected the Rust binding of musicindex-lib. Its artifact bundle has a
  Linux library, so the Linux tests load it.

## Consequences

- The wallet connection needs the binding of musicindex-lib. `scripts/build-musicindex-ffi.sh` builds it.
- The app asks for camera access. The Info.plist and `Configuration/xtool-info.plist` get `NSCameraUsageDescription`.
- The privacy manifest must be examined for the Keychain and network use before release.
- Keychain access with an xtool free signing account is not tested.
- The settings sheet gets a third section. ADR 0010 permits this, because it puts all configuration in the settings sheet.

## Invariants

These rules apply while this decision is current.

- The URI and the secret are stored only through `SecretStore`, and the app implementation is the Keychain.
- The URI and the secret do not appear in UserDefaults, logs or error messages.
- Keychain, network and camera calls do not block the main thread.
- `NWCClient` depends only on `RelayConnection` and `NWCMessages`, not on iOS frameworks.

The task that adds each rule also adds its test, or names the manual check.

## Acceptance criteria

### Mechanical

Each criterion has a test in `Tests/RainbrookCoreTests/`. The case file `nwc/cases/nwc-cases.json` of musicindex-lib
tests the URI rules, the signatures and the ciphers.

- `NWCConnection` gives the error of an incorrect scheme, a short public key, a missing relay and a missing secret.
- The `NWCConnection` error description does not contain the secret.
- `WalletLink` obeys the rules 1 to 4 and 6 of §Connection link (`WalletLinkTests`). `WalletLinkPresenter` has rule 5 and
  the window, which need iOS. An agent examines them in the simulator.
- A connection with the methods of a sub-wallet supports keysend. It pays a node and a Lightning address
  (`NWCClientTests`).
- `SpendingLimit` permits a payment that fits in the remaining daily amount, rejects a payment that does not fit, and resets on a new local day.
- The default daily limit is 1000 sats.
- A `get_info` request event has kind 23194 and the wallet `p` tag.
- `NWCClient` ignores a forged info event and a forged response event.
- `WalletCleanup` tells the app to delete the item at a new installation, and not at an update.
  An agent also examined this in the simulator on 2026-12-24, with an app that had a local signature. Before the
  correction, the wallet stayed connected after the app was deleted and installed again.
- `scripts/check.sh` passes.

### Visual

A person must examine these items on an iPhone. Report each item as open until that examination is complete.

- **Paste Connection** saves a URI from Alby Hub, and the secret is not shown.
- **Scan QR Code** reads the connection QR code from Alby Hub on another screen.
- A connection link of a sub-wallet opens Rainbrook. The two questions are clear, and a boost pays a node with keysend.
- The camera permission request shows only after a tap on **Scan QR Code**.
- **Test Connection** shows the wallet methods within 10 seconds.
- **Disconnect** removes the wallet. After a restart of the app, the wallet stays removed.
- After a restart of the phone and one unlock, a background test can read the stored connection while the phone is locked.
