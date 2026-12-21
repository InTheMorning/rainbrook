# Cover Task 004: A Canceled Waiting Load Sends No Request

Status: done.
Owner: ADR 0055 item for the download places of `CoverStore`.

## Goal

Add one unit test to `Tests/RainbrookCoreTests/CoverStoreTests.swift`.
The test proves this behavior of `CoverStore`:

1. All download places are in use. Use the default limit of 6 places.
2. A view load for a new URL waits. Its task is canceled.
3. The canceled load returns `nil`.
4. A second view load for a different URL waits.
5. When one of the 6 downloads completes, the second load gets the free place first.
6. At the end of the test, no request in `CoverTestHTTP` has the URL of the canceled load.
7. The total request count is 7.

Android has the same test in rainbrook-android commit ca79d44.

## Files

- Read: `Rainbrook/Core/CoverStore.swift`, `Tests/RainbrookCoreTests/CoverStoreTests.swift`.
- Change: `Tests/RainbrookCoreTests/CoverStoreTests.swift` only.
- Do not change production code. If the test fails, stop and tell what failed.

Use the helpers of the file: `store(_:_:maximumLoads:)`, `folder()`, `CoverTestHTTP`,
`waitForRequests`, `complete`, `requests` and `store.waitingLoads`.
Wait for a condition with a loop on `Task.yield()`, as the other tests do. Do not use sleep.
Complete all 7 requests before the test ends.

## Acceptance Criteria

Mechanical:

- The new test passes in `swift test --filter CoverStoreTests`.
- The other tests of `CoverStoreTests` continue to pass.

Visual: none.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| CoverStore test helpers | reuse | Tests/RainbrookCoreTests/CoverStoreTests.swift | The helpers make a store and a fake HTTP client. |

## Rules

- Write comments in Simplified Technical English (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- Do not commit.
- Put large temporary files on the usual disk, not in `/tmp`. Remove your temporary files.

## Result

ChatGPT (gpt-6.2-sol, medium) added `testCanceledWaitingViewSendsNoRequestAtDefaultLimit`. The gate passed with the new test.
