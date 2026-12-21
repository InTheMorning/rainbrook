# New Segment Task 003: The Follow Item Of The Release Page Menu

Owner: musicindex ADR 0155 R-NEW-2 item 3. The crate part is musicindex-lib `042211b`. The main session already
changed `lib_revision` to `042211b`. Do not change it.

Status: done.

## Work

1. The binding has the new case `PageMenuItem.follow`, and the function `pageFollowWord(following:)`. The crate puts
   `.follow` after `.addToPlaylist` in the menu of a release page.
2. `Rainbrook/PageHeaderView.swift`, `PageHeaderMenu`: add a value `following: Bool?` (nil for a page with no follow
   item). Show `.follow` as a `Toggle` with the title `pageFollowWord(following:)`, in the same way as
   `.reverseOrder`. The toggle shows the check mark while the person follows the release. The `title(_:)` switch gets
   `.follow`.
3. `Rainbrook/BrowserPages.swift`, the release page: give `following` from
   `follows.contains(Follow(kind: .release, key: feedGuid, name: title))`, or from the library model's follow state.
   In `menuAction`, `.follow` calls the existing toggle in `Rainbrook/FollowsModel.swift` near line 128 with
   `Follow(kind: .release, key: <feed GUID>, name: <release title>)`. Do not write a second follow path.
4. A private release page (`Rainbrook/PrivateReleasePage.swift`) and a personal playlist page do not show `.follow`.
   The index has no feed for a private release. Remove `.follow` from their menus, and handle the case in each
   exhaustive `switch`.
5. The app already sends `.appPaused` at background (`Rainbrook/RootView.swift`). The crate now gives `SaveFollows`
   at that event. Make sure that the `saveFollows` effect of that event is saved by the existing handler. Add no new
   save path.
6. Add a host test if a helper with logic is new. Add a step to `testNewSegmentShowsRowsDotAndBadge` in
   `UITests/RainbrookUITests/LibraryNewUITests.swift`: on the release page, open the menu "More". The item
   "Follow" shows. Tap it, open the menu again, and the item "Following" shows with the selected state.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Page menu | extend | Rainbrook/PageHeaderView.swift | The toggle item `follow`. |
| Release page | extend | Rainbrook/BrowserPages.swift | The follow state and the action. |
| Follow toggle | reuse | Rainbrook/FollowsModel.swift | The existing follow and unfollow. |

## Checks

- Run `scripts/check.sh` from the repository root with
  `PATH="$HOME/bin:$HOME/.local/bin:$PATH" APPIMAGE_EXTRACT_AND_RUN=1`. It must print "All checks passed".
- Do not run the simulator. Do not commit. Do not stage `.claude/`.
- Do not change `Rainbrook/Core/LibraryPresentation.swift`, `Rainbrook/RootView.swift` lines of the tab badge, or
  `Tests/RainbrookCoreTests/LibrarySegmentTests.swift`. These have changes of task 002 in the working tree.
- Write comments and prose in ASD-STE100 (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- `/tmp` is a RAM disk. Delete your temporary files.

## Result

The implementer writes the result here.

The release page menu has a Follow toggle. It uses the existing follow model and save handler.
The private release sheet and the personal playlist menu have no Follow item.
The UI test checks the Follow and Following states. LibraryNewUITests passed 3 of 3 in x86sim on 2026-12-20.
The gate passed on 2026-12-20. The host tests passed 616 tests.
