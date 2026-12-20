# Release Signing And Upload To TestFlight

- Status: research result of 2026-12-20. No decision record owns a release path. This runbook is advisory.
  The orchestrator selects the path with the operator.
- Owner of the upload step: [the submission plan](../../plans/app-store-submission-plan.md) item C31.
- Operator items A1, A2, A3 and R3: `research_notes/client-apps/store-compliance-operator-actions.md` in
  `~/build/musicindex-research`.

## Scope

An App Store build of Rainbrook needs an Apple Distribution signature and an App Store provisioning profile.
Notarization is for macOS apps that are not in the App Store. It does not apply to an iPhone app.

Agents do not ask for, type or store an Apple password, an API key or a certificate. The operator puts each
secret in its location. An agent sees only the result of a check.

## What xtool Can Do

The source is the xtool fork at commit 7a243e2 (`~/.cache/omarchy-apple-dev/xtool-7a243e2f...`).

| Claim | Evidence or inference |
| --- | --- |
| xtool makes only development certificates. | Evidence: `DeveloperServicesFetchCertificateOperation.swift:57` sends `certificateType: .init(.development)`. |
| xtool makes only development profiles with a device list. | Evidence: `DeveloperServicesFetchProfileOperation.swift:24-25` selects `.iosAppDevelopment` or `.tvosAppDevelopment`. |
| xtool has no upload to App Store Connect. | Evidence: `IPAUploader.swift` copies the IPA to a connected device over AFC (`/PublicStaging`). The command list in `README.md` has `install`, not an upload. |
| xtool can authenticate with an App Store Connect API key. | Evidence: `DeveloperServices+OpenAPI.swift:64-86` (`case appStoreConnect(ASCKey)`), and `Installation-Linux.md:118` recommends a Team Key with the App Manager role. |
| xtool writes the SDK and Xcode keys into `Info.plist`. | Evidence: `PackLib/Packer.swift:374-399` writes `DTSDKName`, `DTPlatformBuild`, `DTXcode` and `DTXcodeBuild` from the installed SDK. |
| The xtool signer can sign with a distribution certificate. | Inference: `RCodesignSigner.swift` accepts a certificate and a private key of each type. Only the provisioning code limits xtool to development. |

Result: xtool on Linux cannot make an App Store signed IPA and cannot upload it. A change to the fork can add
the distribution certificate and the App Store profile (inference). xtool does not do the upload.

## Paths That Need No Mac Of The Operator

Each path below uses no Objective-C and no compatibility layer on Linux.
The x86sim `xcodebuild` of [the UI test runbook](../ui-tests.md) is a compatibility layer, so this runbook does not
use it for a release.

### Path A: A macOS Runner Of GitHub Actions With xcodebuild

The repository has `Rainbrook.xcodeproj` with `CODE_SIGN_STYLE = Automatic` and the bundle ID
`org.musicindex.rainbrook` in its Release configuration.
A workflow on a hosted macOS runner does these steps:

1. `xcodebuild archive -project Rainbrook.xcodeproj -scheme Rainbrook -configuration Release -destination 'generic/platform=iOS'`
   with `DEVELOPMENT_TEAM` and `-allowProvisioningUpdates`.
2. `xcodebuild -exportArchive` with an export options file that has `method` `app-store-connect` and
   `destination` `upload`.
3. Each `xcodebuild` call gets `-authenticationKeyPath`, `-authenticationKeyID` and `-authenticationKeyIssuerID`.

Good points:

- Apple supports this path. Xcode is one of the three upload routes in the App Store Connect help.
- Xcode makes or fetches the Apple Distribution certificate and the App Store profile through the API key.
  No certificate file goes into the repository or into a secret.
- The build has the correct Xcode and SDK metadata, so the SDK checks of the upload pass.

Bad points:

- The workflow file is new code, and the runner adds a second build system to xtool.
- A macOS runner uses more GitHub minutes than a Linux runner (inference from the GitHub price list, not read
  for this runbook).
- Forum reports show failures of the key login on some Xcode versions (`Code=-19000`). The first run is the check.
- Cloud signing of a distribution certificate can require the Admin role for the key (inference). The xtool
  documents name App Manager for development work.

### Path B: Linux With xtool, rcodesign And An Upload Tool

1. A changed xtool, or a script with the App Store Connect API, makes the Apple Distribution certificate and an
   `IOS_APP_STORE` profile.
2. `xtool dev build` makes the app. `rcodesign sign` signs it with the distribution certificate and the profile.
3. The Build Uploads resource of the App Store Connect API, or `iTMSTransporter` for Linux, sends the IPA.

Good points:

- The same build system as the development builds.
- No macOS runner and no GitHub dependency.

Bad points:

- Apple does not document a build from xtool. Apple can refuse an upload of a binary that Xcode did not make
  (inference). xtool imitates the `DT` keys, but Apple can check more.
- The private key of the distribution certificate must be on the build computer or in a secret store.
- Forum reports of `iTMSTransporter` on Linux show `ITMS-90529 Invalid package` errors and random failures.
  `rcodesign` is not on this computer (`which rcodesign` gave no result).
- Each part of the release path is new code: the fork change, the signing script and the upload client.

### Path C: fastlane On A macOS Runner

fastlane calls the same `xcodebuild` and the same API as Path A. It adds a Ruby dependency and gives no
signature that Path A cannot give. Use it only if Path A needs `match` to share a certificate.

## Recommendation

Use Path A. Apple supports each step of this path. The API key is the only signing secret. Keep xtool for the development builds. Path B is possible in a subsequent step if the operator wants
no macOS runner, but it needs a test upload before an agent can rely on it.

## Certificate, Profile And Secrets

| Item | Value |
| --- | --- |
| Certificate type | Apple Distribution |
| Profile type | App Store Connect (`IOS_APP_STORE`), with no device list |
| Bundle ID | `org.musicindex.rainbrook` (`xtool.yml`, `Rainbrook.xcodeproj`) |
| Secret 1 | The API key file (`AuthKey_KEYID.p8`) |
| Secret 2 | The key ID |
| Secret 3 | The issuer ID |
| Setting | The team ID (`DEVELOPMENT_TEAM`). It is not a secret. |

The operator stores secrets 1, 2 and 3 as GitHub repository secrets. An agent does not read them.

## Operator Steps After A1

Do these steps after A1 (the developer account) and A2 (the license agreement).

1. Open App Store Connect.

   ```text
   https://appstoreconnect.apple.com
   ```

2. Click Apps, then the plus button, then New App. Use the bundle ID `org.musicindex.rainbrook` and the name
   Rainbrook (item A3).
3. Click Users and Access, then Integrations, then App Store Connect API. Make a Team Key.
   Give it the Admin role for the first run. Path A uses that role to make a distribution certificate.
4. Download the `.p8` file one time. Record the key ID and the issuer ID.
5. Put the three values in the GitHub repository secrets of Rainbrook. Do not put them in a chat or a file in
   the repository.
6. Tell the orchestrator the team ID. The team ID shows in the Membership page of the developer account.

```text
https://developer.apple.com/account
```

## The Check That Proves The Signature

An agent runs this check on the IPA of each release build. The IPA is a zip file with `Payload/Rainbrook.app`.

On macOS (the runner):

```sh
codesign -dvv Payload/Rainbrook.app
codesign -d --entitlements - --xml Payload/Rainbrook.app
security cms -D -i Payload/Rainbrook.app/embedded.mobileprovision
```

On Linux, `rcodesign print-signature-info Payload/Rainbrook.app` gives the same data.

The result is correct when all of these conditions are true:

- `codesign -dvv` shows `Authority=Apple Distribution: ...` and then `Authority=Apple Worldwide Developer
  Relations Certification Authority`.
- The entitlements have `get-task-allow` false or absent.
- The entitlements have `beta-reports-active` true. TestFlight needs it.
- `application-identifier` is the team ID, a period and `org.musicindex.rainbrook`.
- The profile has no `ProvisionedDevices` key and no `ProvisionsAllDevices` key.
- The profile `Entitlements` match the entitlements of the app.

The last check is the upload: App Store Connect accepts the build, and the build shows in TestFlight with no
`ITMS` error (plan item C31, operator item R3).

## Sources

- xtool fork files above, read on 2026-12-20.
- App Store Connect help, upload tools.

  ```text
  https://developer.apple.com/help/app-store-connect/reference/upload-tools
  ```

- App Store Connect API, build uploads.

  ```text
  https://developer.apple.com/documentation/appstoreconnectapi/build-uploads
  ```

- Apple Developer Forums threads 742458, 690676 and 756929 (key login with `xcodebuild`), and threads 719443 and
  733973 (`iTMSTransporter` on Linux).
