# ADR 0059: GitHub Actions makes the TestFlight build

- Status: accepted. The workflow made the first TestFlight build on 2026-12-24.
- Date: 2026-12-24
- Owner: the operator (choice of 2026-12-24, relayed by the orchestrator session).
- Operator choice, 2026-12-28, relayed by the orchestrator session: the first push test on an iPhone uses a TestFlight
  build. Item 5 has the entitlement for it.
- Bar: opposite choice by mistake. `xtool` makes each other build of the app, and an agent can use it for a release.
  It cannot make an App Store signature. The choice also puts an App Store Connect API key in the repository secrets.
- Uses: [ADR 0052](0052-the-bundle-id-is-org-musicindex-rainbrook.md) (the bundle ID) and musicindex ADR 0117 R-CORE-7
  (the link of the binding).

## Context

An upload to App Store Connect needs an Apple Distribution signature and an App Store profile. The `xtool` commit
7a243e2 makes only development certificates and development profiles, and it has no upload. The operator has no Mac.

The research of 2026-12-20 gave three paths:

| Path | Result |
| --- | --- |
| A: a macOS runner of GitHub Actions with `xcodebuild` | Selected. Apple supports each step. The API key is the only signing secret. |
| B: Linux with a changed `xtool`, `rcodesign` and an upload tool | Not selected. Each part is new code, and a private key must be in a secret store. |
| C: fastlane on a macOS runner | Not selected. It calls the same `xcodebuild` and adds a Ruby dependency. |

`Rainbrook.xcodeproj` links the products of `Package.swift`, and one of them is the binding. SwiftPM on Linux reads the
binding from an artifact bundle of the type `staticLibrary`. Apple documents an XCFramework for a binary target in
Xcode. No source confirms that Xcode reads a `staticLibrary` artifact bundle for iOS.

## Decision

1. The workflow `.github/workflows/testflight.yml` makes each build for TestFlight. `xtool` continues to make the
   development builds.
2. Only a person starts the workflow (`workflow_dispatch`). It runs only for the branch `main`. An agent does not start
   it.
3. The repository secrets `ASC_KEY_P8`, `ASC_KEY_ID` and `ASC_ISSUER_ID` hold the API key. The repository variable
   `APPLE_TEAM_ID` holds the team ID. No key, certificate or profile goes into the repository. Agents do not ask for,
   see or type the key.
4. The workflow writes the key file only after the archive is complete. The code of the app, the crates and the plugins
   thus runs before the key is on the runner. The last step deletes the file, also after a failure.
5. The archive has no certificate signature. The export signs it. No development certificate and no registered iPhone
   is necessary. Before the export, the workflow gives the archived app an ad hoc signature with
   `Configuration/Rainbrook.entitlements`. An ad hoc signature uses no certificate. The export takes the entitlements
   from that signature, and it drops them when the archive has no signature. The file has `aps-environment` with the
   value `production` (musicindex ADR 0172). Only the Release configuration of the app target uses it.
6. The workflow exports an IPA and examines its signature before the upload (`scripts/check-release-signature.py`).
   The upload signs the same archive again.
7. The log of a public repository is public. The scripts do not print a secret or the name in the signature.
8. The build number is the run number, a period and the attempt number. App Store Connect refuses a build number that it
   has for the same version.
9. On macOS, `scripts/build-musicindex-ffi.sh` makes an XCFramework from the same two iOS libraries, header and module
   map. `Package.swift` selects it on macOS. On Linux, the artifact bundle does not change. The `xcodebuild` of x86sim
   on Linux reads `Package.swift` as macOS. Thus the file selects the artifact bundle when that bundle exists.
10. The workflow names one Xcode version and one commit of each action. A person or an agent changes them in the file.
11. The app target of `Rainbrook.xcodeproj` does not compile `Rainbrook/Core`, because the package product
    `RainbrookCore` compiles it. The setting `EXCLUDED_SOURCE_FILE_NAMES` excludes the files. A folder name in
    `membershipExceptions` does not exclude its files in Xcode.
12. When the archive fails, the workflow writes its error lines as annotations. An agent can read them with no GitHub
    login.

## Consequences

- The repository has a second build system for the app. The gate on Linux does not run it.
- A push of `main` and of the pinned musicindex-lib commit must come before a run.
- musicindex ADR 0117 R-CORE-7 item 1 owns the two link methods of item 9 (musicindex `980421d`).

## How This Decision Is Checked

- Mechanical: `scripts/check-release-signature.py` stops a run whose IPA does not have the correct signature, or does not
  have `aps-environment` with the value `production`.
- Mechanical: `scripts/check.sh` stops when a configuration of the app target does not have the setting of item 11.
- Manual: the review of a change to the workflow examines items 2 to 7. No incident exists, so no test reads the
  workflow file.
- Manual, by the operator: the first run gives a build that App Store Connect accepts
  ([the runbook](../runbooks/app-store/release-signing.md), plan item C31). Done on 2026-12-24: App
  Store Connect accepted build 4.2 of `2fff811`.
