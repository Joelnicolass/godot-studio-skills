# GroundKit changelog

## 0.7.0

- **Rings of rain in the puddles:** `SoftGround3D.rain`, from 0 to 1. Each drop makes one, and it bends what the water reflects too. They are seen up to `detail_reach_m`, and fade where they would be thinner than a pixel. It changes at once.
- **Tests:** 23. In the lab, `checks/rain_check.gd` looks at what is drawn.

What to update: nothing.

## 0.6.0

- **A wave that runs over the ground:** `SoftGround3D.show_wave(center, radius, height, width)` lifts it where the crest is, with its water. Only to look at: neither what stands on it nor the collision moves. Call it in every frame while it runs, and with a `height` of 0 when it is over.
- **Tests:** 22.

What to update: nothing.

## 0.5.0

- **Cheaper reflections:** `reflection_steps` in `SoftGround3D` (24, from 4 to 64) says in how many steps the water looks for what it reflects. Fewer cost less, thin things like far trunks are lost and the edges get grainy. It changes at once, for a graphics option.
- **Tests:** 21.

What to update: nothing.

## 0.4.0

- **Reflections in the puddles**, in `SoftGround3D`: `water_reflections`, off. The water shows what the camera sees around it (trees, walls, a fire, whoever walks by), and where there is nothing on the screen it goes on reflecting the sky. Only the water is drawn again: it costs much less than the reflections of the `Environment` (`ssr_enabled`), which the whole screen pays for.
- The ground's shader moved to `soft_ground.gdshaderinc`, which the ground and its water share. The ground looks as it did, pixel by pixel.
- **Tests:** 21.

What to update: nothing.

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
