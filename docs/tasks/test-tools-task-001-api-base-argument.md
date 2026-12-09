# Test Tools Task 001: The Launch Argument For The API Base Address

Status: done.

## Operator Choices

- Operator choice, 2026-12-09: a debug build reads the launch argument `-rainbrook.musicIndexAPIBase` and uses
  its value as the base address of the musicindex API. A test run on x86sim can then use a stophammer node with
  fixed test data. This choice needs no ADR, because it is a test tool and a release build does not read the
  argument.
- The argument is a test tool only. No settings field and no user text show it.
- Selected by Rainbrook, 2026-12-09, open for the operator: `Info.plist` gets `NSAllowsLocalNetworking`, so that
  a debug build can read a test node with plain `http` on a local address. The key is also in a release build. A
  release build reads only `defaultBase`, which uses `https`.

## Goal

`FollowsModel` makes the only `MusicIndexClient` of the app. It gives the base address from
`MusicIndexClient.base(argument:debugBuild:)` to the `base` parameter of `MusicIndexClient.init`. Each other read
of the Index host gets its address from `client.base`. These reads are the live list, the recent releases, the
search list, the artist names list and the node options. The links to musicindex.org pages (`InfoMenu.swift`) and
the Lightning addresses do not change.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| API client | reuse | Rainbrook/Core/MusicIndexAPI.swift | `MusicIndexClient.init` has the `base` parameter. |
| Client owner | extend | Rainbrook/FollowsModel.swift | The only location that makes the client reads the argument. |
| Base choice | extend | Rainbrook/Core/MusicIndexAPI.swift | `MusicIndexClient.base(argument:debugBuild:)` holds the rule, and a test can call it. |

## Acceptance Criteria

Mechanical:

1. `MusicIndexClient.base(argument:debugBuild:)` accepts an absolute `http` or `https` address with a host
   (`MusicIndexAPITests.testBaseArgumentAcceptsHTTPAndHTTPSInDebugBuild`).
2. It gives `defaultBase` and the rejected value for each other value
   (`testBaseArgumentRejectsOtherValues`).
3. With no argument, it gives `defaultBase` (`testNoBaseArgumentGivesDefaultBase`).
4. With `debugBuild` false, it ignores the argument (`testReleaseBuildIgnoresBaseArgument`).

Manual check, because a unit test cannot compile the app in the Release configuration:

- `FollowsModel.init` passes `debugBuild: true` only in the `#if DEBUG` branch. `project.pbxproj` sets
  `SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG` only for the Debug configuration.

## Launch Command Of A Test Run

```text
/etc/aiwrap-x86sim --phone p3 launch --terminate-running-process org.rainbrook.Rainbrook -rainbrook.musicIndexAPIBase http://HOST:PORT
```

The MCP tool `app_launch` gives the same value with `args`:
`["-rainbrook.musicIndexAPIBase", "http://HOST:PORT"]`.
