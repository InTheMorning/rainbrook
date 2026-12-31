# Lib Pin Task 002: Open The Library On The Segment Of The Crate

Status: complete. C2 passed on x86sim on 2026-12-31. The visual criterion is open for the operator.

## Source

- Sender: the orchestrator session, 2026-12-31. The musicindex-lib revision is `ced05c6`.
- Rainbrook choice, 2026-12-31, open for the operator: after a failed load, the Library shows **Artists** (§Design item 4).

## Owning Records

- musicindex ADR 0155 R-NEW-1 items 5 to 8. ADR 0046 item 6 gives the rule for this app.

## Goal

With one or more New rows, the Library opens **New**. Without them, it opens **Artists**.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| First segment | reuse | Rainbrook/LibraryModel.swift | `model` is the crate model with `firstSegment()`. |
| Segment control | reuse | Rainbrook/LibraryView.swift | The view keeps `selection`. |
| Segment test | extend | Tests/RainbrookCoreTests/LibrarySegmentTests.swift | It owns the segments of the crate. |
| Library UI test | extend | UITests/RainbrookUITests/LibraryNewUITests.swift | It has the test data with New rows. |

## Design

1. `LibraryModel` of the app gives `firstSegment()` of the crate model.
2. At its first show, `LibraryView` puts that value in `selection` when `selection` is nil. When the value is nil, the view
   asks again after the Library contents change. A segment that the person selects is never replaced.
3. After that, a change of the New rows or of the node does not change the segment.
4. While there is no value, the view shows **Artists** and does not store it. Thus a Library file that the crate cannot read
   does not give an empty screen.
5. The control always shows **New** first.

## Mechanical Criteria

1. C1: `LibrarySegmentTests` uses the crate model through the binding. The value is nil
   before `Load`, **Artists** with no New row, and **New** with one New row. It stays after the New rows change.
2. C2: a UI test starts with test data that has no New row and finds **Artists** selected. `LibraryNewUITests` finds **New**
   selected.
3. C3: `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

## Visual Criteria

1. On the iPhone, the Library opens on **Artists** with no New row, and on **New** with one or more New rows. The control does
   not change its segment during the first show.
