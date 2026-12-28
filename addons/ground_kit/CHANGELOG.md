# GroundKit changelog

## 0.3.0

- **Fixed: the footprints came out turned over**, with the toes pointing back. Now the front of each mark goes where the walker goes. If you had turned an image of yours to make up for it, put it back with the front pointing up.
- `SoftGround3D.marks`: the ground's marks, with `count()`, `clear()` and `near(at)`. It replaces `clear_marks()` and `mark_count()`.
- `GroundSteps3D.ground`: which ground it treads, for scenes with more than one.
- A warning in the editor when the project uses Compatibility, which cannot draw this ground.
- An icon for each class.
- **Tests:** 19.

What to update: `ground.clear_marks()` becomes `ground.marks.clear()` and `ground.mark_count()` becomes `ground.marks.count()`.

## 0.2.0

- `set_shade(image)`: darkens the ground at the foot of what stands on it (grass, trees, walls). It is the contact shade, and it costs no real shadows.
- `shade_feet(places, radii)`: adds to that shade the foot of each tree, post or rock.
- The wetness goes in patches: a wet layer no longer shines evenly, and it also reads when little light reaches it.
- Fixed: with temporal smoothing (TAA, FSR 2, MetalFX) the ground flickered while walking, because the jump of the mesh was taken for movement.

## 0.1.0

- First version: `SoftGround3D` (the ground), `GroundLayer` (sample mud, sand and snow), `GroundMark` (boot, bare foot and round), `GroundSteps3D` (the footprints of whoever walks), marks that appear little by little, puddles, an example with three surfaces and tests.
