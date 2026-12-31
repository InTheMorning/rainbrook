# Page Header Task 002: Keep The Old Glow Until The New One Is Ready

Status: complete. The visual criterion is open for the operator.

## Source

- Sender: the orchestrator session, 2026-12-31. The white glow of the page header is a defect.
- Orchestrator choice, 2026-12-31, open for the operator: the old glow stays until the new image is ready.

## Owning Records

- musicindex ADR 0021 R-ART-5 items 1 and 3, and ADR 0058 item 31: the glow of a page header.
- ADR 0049: `ArtworkLoader` gives the covers.
- ADR 0005: `Rainbrook/Core/` has no SwiftUI and no UIKit.

## The Defect

An artist page opens with the glow in the entity color. When the covers arrive, the header can go white for a moment, and
then the glow of the covers shows. The simulator showed it in a Debug build of `438efad`. An image file of the run is
`.build/release-test/dbg-arrive-sheet.png`.

The cause, from the code of `Rainbrook/PageHeaderView.swift`:

1. `PageHeaderGlow` clears `samples` when its candidates change, so `HeaderGlow.layer` changes immediately.
2. `GlowArt` then shows a different branch with new `GlowImage` views. Each one starts with no image and loads its cover.

## Goal

The header shows its last complete glow until each image of the next glow is ready. Then the glow changes one time.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Glow layer and opacity | extend | Rainbrook/Core/HeaderGlow.swift | It gets the state that holds the shown glow. |
| Glow views | extend | Rainbrook/PageHeaderView.swift | `PageHeaderGlow` holds the images. `GlowImage` only draws. |
| Cover loader | reuse | Rainbrook/ArtworkLoader.swift | `cover(_:)` and `sample(for:)` do not change. |
| Glow tests | extend | Tests/RainbrookCoreTests/HeaderGlowTests.swift | They own the glow state. |

## Design

1. `HeaderGlow` gets a value type `Shown` (`Equatable`, `Sendable`). It holds the optional layer that the header draws and
   the URLs of the images that this layer needs, in their sequence:
   - `art`: its URLs.
   - `muted`, and no layer while the samples load: the first candidate.
   - `tint`: none.
2. A function makes the next `Shown` from the samples and the candidates. It uses `HeaderGlow.layer`.
3. A mutating function or a pure function takes the current `Shown?`, the next `Shown` and the set of the URLs with a loaded
   image. It gives the next one only when each of its URLs has an image. If not, it gives the current one.
4. `PageHeaderGlow` keeps the shown value and a dictionary of the loaded images as state. It draws only the shown value, and
   the opacity comes from the layer of the shown value. It loads the images of the next value with
   `ArtworkLoader.shared.cover(CoverRequest(cover:side: CoverSide.glow))`. It keeps the images of the shown value also
   after the candidates change, and it deletes images that no value needs.
5. A failed image load keeps the current glow. A canceled task changes nothing.
6. A header with candidates at its first frame shows no glow before the first image, as before. It does not show the tint
   first.
7. Do not add an animation. Do not change the grain, the veil, the blur, the opacity rules or the sample timeout.

## Mechanical Criteria

Tests in `HeaderGlowTests`. Each failure message names musicindex ADR 0021 R-ART-5.

1. C1: from `tint` to new candidates with no image, the shown value stays `tint`.
2. C2: when the first candidate has its image and no sample, the shown value is that cover with no layer.
3. C3: an `art` value with two URLs shows only when the two images are loaded. With one image, the old value stays.
4. C4: a failed image keeps the old value.
5. C5: with no candidates, the shown value is `tint` immediately.
6. C6: with candidates and no earlier value, nothing shows before the first image.
7. C7: `scripts/check.sh` passes.

## Visual Criterion

1. For the operator: open an artist page from the player, for example The Doerfels. The color behind the header changes one
   time, from the entity color to the color of the covers. The header does not go white between them.

## Result

- C1 to C6 have a test each in `HeaderGlowTests`. C7: `scripts/check.sh` passed with 1014 tests on 2026-12-31.
- `loadGlow` reads the samples of all covers at the same time and then changes the glow one time. A header with no glow
  shows its first cover as soon as that cover has a sample.
- Agent check on x86sim, Debug build, 30 frames each second: three cold opens and one warm open of The Doerfels, one
  release page and one playlist page. One cold open was in dark mode. Each open showed one color change, from the entity
  color to the cover colors, and no white frame between them.
- The new glow waits for the samples of all covers, for a maximum of 4 s. Thus the cover picture can show before the glow
  changes. The delay was approximately 0.8 s on the release page.
- Not checked: a real iPhone, and a slow or failed cover on a device.
