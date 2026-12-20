# Page Downloads Task 003: The Order Of The Download Entries In The More Sheet

Owner: musicindex ADR 0153 R-GROUPDL-1 item 5. The crate sequence is in musicindex-lib c6a4f62
`api/src/page_header.rs` lines 141 to 162: Play Next, Add to Queue, Download, Remove Downloads, Add to Playlist.

Source: the orchestrator session, 2026-12-20.

Status: done.

## Defect

On x86sim, the ⋯ menu of the private release page shows **Add to Playlist…** before **Download All**. The menu comes
from `MoreSheet` in `Rainbrook/MoreSheet.swift`. `PageHeaderMenu` uses the crate sequence and does not change.

## Changes

1. `Rainbrook/MoreSheet.swift`, `MoreSheet.body`: move the line of **Add to Playlist…** so that it comes after the
   line of **Remove Download** (the remove entry). Do not change the other lines.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| More sheet | extend | Rainbrook/MoreSheet.swift | The private release page shows its menu with `MoreSheet`. |

## Acceptance Criteria

Mechanical:

1. `scripts/check.sh` passes.

Visual (the main session does this on x86sim):

1. The menu of the private release page shows Play Next, Add to Queue, Download All, Remove All Downloads and then
   Add to Playlist….

## Notes For The Implementer

- Run the gate as `PATH="$HOME/bin:$HOME/.local/bin:$PATH" APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`.
- Do not commit. Do not change `AGENTS.md` or this task file. Write comments in Simplified Technical English
  (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- `/tmp` is a RAM disk. Put temporary files in `$TMPDIR`, and delete them at the end.
