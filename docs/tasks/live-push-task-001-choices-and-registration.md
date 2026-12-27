# Live push task 001: The choices and the registration on the iPhone

- Decision: musicindex ADR 0172, R-PUSH-1 to R-PUSH-10 (`~/build/musicindex/docs/adr/`).
- The shared logic is in musicindex-lib `7275e43` (choices) and `96567f7` (registration and message). The binding has the
  revision `96567f7`.

## Goal

The app keeps the push choices, registers at the push sender of the node and reads a received push. It shows no bell, no
switch and no text yet, because the operator has not selected a mockup.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-27 and is open for the operator.

- The project has no `aps-environment` entitlement. The App ID and the profile need the Push Notifications capability
  first. R-PUSH-8 also has steps before the first build that can send a registration. Without the entitlement, iOS gives no
  device token, and the state stays `needsAddress`.
- Before each request, the app tries a failed save again. While the Keychain does not take the text, the app sends no
  request. The request waits for the next opening. Without the stored secret, the app could not delete the registration.
- While the app is in the background, it sends no request. The request waits for the next opening, because iOS would show
  the code push (R-PUSH-5 item 4).
- A stored text that the crate cannot read gives a new registration. Nobody can use the old text, and the push sender
  deletes the old registration later.
- When the Keychain gives a read error, the app makes no registration in that opening. A new registration would replace
  the stored one.
- iOS keeps the Keychain item after the listener deletes the app. A new installation reads the item, and the crate then
  deletes the old registration at the node, because no feed is notified.
- A notification of a feed that the app does not know opens the page of a release. The message has no medium group.
- While the app is open, a notification shows as a banner with sound.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Push choices and registration | reuse | ../../musicindex-lib/ffi/src | The crate holds each rule. Swift runs the effects. |
| Keychain store | extend | Rainbrook/KeychainSecretStore.swift | It gets a second service name. It keeps the item on this device only. |
| Node settings | extend | Rainbrook/Core/NodeSettingsModel.swift | The snapshot gets the push base. |
| Library model | extend | Rainbrook/LibraryModel.swift | It sends the artist switch to the crate. |
| Page route | reuse | Rainbrook/Core/BrowserRoute.swift | The route of a feed opens the show. |
| Route of the player sheet | extend | Rainbrook/RootView.swift | The tap on a notification uses the same function. |
| Clock | reuse | Rainbrook/Core/SearchListRunner.swift | `nowMs()` gives the time of the crate. |
| Push model | new | Rainbrook/Core/PushModel.swift | Searched Rainbrook/Core/SearchListRunner.swift and Rainbrook/Core/RelayClientRunner.swift. They run a list or a stream, with no save before a request. |
| Push requests | new | Rainbrook/Core/PushHTTP.swift | Searched Rainbrook/Core/MusicIndexAPI.swift and Rainbrook/URLSessionPrivateFeedHTTP.swift. They read with GET, and the second one follows an HTTPS redirect. |
| Request sender of iOS | new | Rainbrook/URLSessionPushHTTP.swift | Searched Rainbrook/URLSessionPrivateFeedHTTP.swift. A push request follows no redirect. |
| iOS driver | new | Rainbrook/PushDriver.swift | Searched Rainbrook/RainbrookApp.swift and Rainbrook/Core/PlaybackLimitsDriver.swift. The app had no notification code and no app delegate. |

## The first target

Before the answer of the node, `nodeHasPush` is false. `PushView` then gives no feed, with `feedsKnown` true. With these
values, the crate would delete a good registration at each launch. Thus the app gives `feedsKnown` true only when
`nodeHasPush` is also true.

## Mechanical acceptance criteria

`Tests/RainbrookCoreTests/PushModelTests.swift` proves items 1 to 9 with the crate and a substitute push sender.

1. The app saves each text before the next request. A failed save sends no request.
2. A second launch with a stored registration sends no request and no delete.
3. The last bell off, or no permission, deletes the registration. No permission keeps the choices.
4. A refusal of the permission sends no `Set...` event.
5. A Keychain read error changes no stored text and sends no request.
6. A node with no push, or with a different app topic, gives no bell.
7. `PushModel.leftOut` gives the number of feeds above the limit of the node.
8. The app sends no registration request in the background, or at an opening with no permission.
9. A code push confirms the registration and shows no notification. A tap on a live push gives the route of the show.
10. `NodeSettingsModelTests` proves that the snapshot keeps the push base.

## Checks By An Agent

- The last review of the diff examines that no push value goes into a log (R-PUSH-9 item 7). A test cannot find each
  print of a value.

- A simulator run with a temporary signature, a temporary bell and substitute answers (2026-12-27). The permission
  question shows, the app reads the push key once, and the notification shows while the app is open. A tap opens the show
  in an open app. The check with a stopped app passed before the last change of the notification delegate.

## Open Items

- The refusal of a redirect. In the simulator, the app sent no second request after the status 307, but the substitute
  possibly makes no redirect.

- A check with APNs, with the live sender and with an iPhone.
- The entitlement and the signing with xtool and with Xcode.
- The three string keys of the sender: `push.live.body`, `push.live.body.untitled` and `push.code.body`. Their words are
  open for the operator (musicindex ADR 0172 §What This Record Leaves Open). They must exist before the first registration.
- The bell, the switches and the text for `leftOut`. They wait for the mockup choice.
- A node settings snapshot from before this change has no push base for a maximum of 24 hours.

## Visual acceptance criteria

The checks of musicindex ADR 0172 §Checks, Visual 1 to 3, are open. They need the live sender, an APNs key and an iPhone.
