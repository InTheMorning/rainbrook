# ADR 0054: The About screen and the boost text notice

- Status: proposed on 2026-12-16. The operator approves the shown words before the code changes.
- Date: 2026-12-16
- Bar: crosses repositories. The license notices come from the dependency tree of musicindex-lib, and each new shown
  word needs a row in the glossary of musicindex (musicindex ADR 0087 R-WORD-13).
- Changes: [ADR 0048](0048-the-tabs-settings-pages-player-and-boost-sheet.md) item 12 (a sixth row of the Settings
  root) and item 27 (a footer of the group **Each boost**).
- Related: [the submission plan](../plans/app-store-submission-plan.md) items C7, C10, C11 and C12. musicindex
  ADR 0116 R-APPLICENSE-1 (the license of Rainbrook). musicindex ADR 0083 R-VERSION-4 (the version line).

## Context

The App Store submission plan of 2026-12-16 found four gaps that the app must close before a store release:

- Guideline 5.1.1(i) requires a privacy policy link "within the app in an easily accessible manner". The app has
  none (C10, C11).
- `LICENSE-EXCEPTION` permits the store release only when the Corresponding Source is available at no charge. The
  app does not tell the listener where the source is (C6, C11).
- The Rust packages in the binary use MIT, Apache-2.0, BSD, ISC, Zlib, Unicode-3.0 and MPL-2.0 licenses. Each of
  these requires its license text or notice with a binary copy. The app shows none (C7).
- Guideline 5.1.2(i) requires the app to disclose where it shares personal data with third parties. The boost
  message, the **From** name and the app name go to the boost recipients with each boost. The Boosts screen does
  not say so (C12).

ADR 0048 item 12 gives the Settings root five rows. Three more rows at the root give eight rows, and the version
line moves further down. The system Settings app puts such items on one **About** screen (inference from iOS
practice).

## Decision

### The About screen

1. The Settings root gets a sixth row, **About**, after **Diagnostics**. It has no value. The version line of item
   13 stays at the end of the root.
2. **About** opens a screen in the navigation stack with these rows, in this sequence:
   1. **Privacy Policy**: opens the privacy policy page in the browser.
   2. **Support**: opens the support page in the browser.
   3. **Source Code**: opens the public repository of Rainbrook in the browser.
   4. **Licenses**: opens the Licenses screen.
3. The footer of the About screen is "Rainbrook is free software under the GNU AGPL 3.0."
4. The three addresses are constants in `Rainbrook/Core/`. A store build must not ship before each page answers.
   The Source Code address is `https://github.com/InTheMorning/rainbrook`. The two page addresses are open
   (§Open points).

### The Licenses screen

5. The Licenses screen lists each third-party package in the app binary, with its name, its version and its license
   expression. A tap on a package shows its license text and its notice file, if it has one.
6. The list comes from the dependency tree of the pinned musicindex-lib revision at build time, the same way that
   `scripts/build-musicindex-ffi.sh` builds the binding. No list is written by hand, so a new pin cannot leave the
   list out of date.
7. The list also has a row for Rainbrook itself (AGPL-3.0-only with `LICENSE-EXCEPTION`) and for musicindex-lib.
8. An MPL-2.0 package shows the address of its source.

### The boost text notice

9. The group **Each boost** of the Boosts screen (ADR 0048 item 27.2) gets this footer: "The artists and podcasters
   that receive a boost also receive the boost message, the From name and the app name."

## Open points

1. The addresses of the privacy policy page and the support page. The plan proposes pages on musicindex.org. The
   operator selects them with decision D4 of the plan.
2. The glossary rows of musicindex for **About**, **Privacy Policy**, **Support**, **Source Code**, **Licenses**,
   and the two footers (musicindex ADR 0087 R-WORD-13). The Rainbrook session asks the musicindex session after the
   operator approves the words.
3. The source of `Rainbrook/chime.wav` and of the app icon. If either comes from a third party, it gets a row in the
   Licenses screen.

## Alternatives considered

- **Three rows at the Settings root.** Eight rows, and the version line moves down. The rows are rarely used.
- **Links only on the web pages.** Guideline 5.1.1(i) requires the privacy policy link inside the app.
- **A license file that is written by hand.** Each lib pin can change the dependency tree, and a person must
  remember to update the file.
- **The notice in a dialog before the first boost.** A dialog interrupts each listener once. The footer is visible
  each time the listener edits the fields that leave the phone.

## Consequences

- The Settings root has six rows.
- The Rainbrook build reads the license files of the Rust packages from the Cargo sources at build time. The build
  of the binding already needs these sources.
- Each new pin of musicindex-lib updates the Licenses screen with no manual step.

## Invariants

These rules apply while this decision is current.

- The Licenses list comes from the dependency tree at build time (item 6). The task that adds the code adds a test
  that compares the list with the packages of `cargo metadata` for the pinned revision.
- The other items are prose until they break.

## Acceptance criteria

### Mechanical

- A Core test shows that `SettingsRoot.rows` gives six rows, with **About** last.
- A Core test shows that the About screen model gives the four rows in the order of item 2.
- The test of the Invariants section passes.
- `scripts/check.sh` passes.

### Visual

A person must examine these items on an iPhone. Report each item as open until a person completes that check.

- Settings > About shows the four rows and the footer. Each link opens its page.
- The Licenses screen shows the packages, and a tap shows a license text.
- The Boosts screen shows the footer below **App name**.
