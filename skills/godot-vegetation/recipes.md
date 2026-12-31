# Recipes

The numbers are to start from: they are adjusted by looking, with the photo next to it.

## 1. Choosing the scans

From [Poly Haven](https://polyhaven.com/models), CC0: they can be used and changed without asking, also in a game that is sold. The ones that work are trees and bushes whose leaves are loose geometry: **Take leaves** takes each leaf and each twig apart, and finds which bigger branch it hangs from. Download them at 2K: the shape weighs the same at every resolution.

- Tried: `tree_small_02` (small green leaf, 110 MB), the one that looks best, and `island_tree_02` (wide yellowish leaf, 56 MB).
- Branch length: from 0.6 to 1.5 m. Shorter, the crown asks for too many; longer, the card shows.
- The program sorts them by how full and flat they are, but **the last word is the eye's**, on the small sheet. Leave out the bare ones and the ones that hang backwards.
- **There must be air between the leaves.** In the ones that work, leaves fill 10 to 20% of the cell. It gets ruined: with very thick branches, like those of `jacaranda_tree` (33 to 51%), each card looks like a single giant leaf. The program puts them first all the same.
- The kit's `fetch_scans.py` uses the site's API, which asks every program to say its name: it is `AGENT`, at the top of the file. A game or a tool that downloads models **while it runs** also has to say that they come from Poly Haven.

## 2. The sheet

A row per species, a column per branch, with the stem at the bottom middle. With no light: only the colour, with a hint of shade between leaves. `cell_px` is the pixels of each branch: 512 is enough if the crowns are more than 8 m away; with bushes that are seen up close, 1024.

`leaves.json` keeps how many metres each cell measures: the size of the card comes from there and not from a made-up number.

- It gets ruined: leaves in black rectangles. These scans come cut out over black, with no alpha; the program takes black as air in the materials with `leaves` or `twigs` in their name.

## 3. The tree

**Grow** spreads points of light in clumps, and the limbs grow towards the closest ones. The uneven forks, the elbows and the holes come out on their own.

A **jungle**, with the crown out of the frame:

| | Big | Thin | Medium | Leaning |
|---|---|---|---|---|
| `tall` / `trunk` | 24 / 16 m | 18 / 12 m | 21 / 14 m | 17 / 12 m |
| `radius` | 0.27 | 0.12 | 0.19 | 0.17 |
| `wide`, `lobes`, `lobe` | 5.6; 10; 2.3 | 2.7; 6; 1.4 | 5; 10; 1.6 | 3.5; 7; 1.5 |
| `lights`, `step` | 2000; 0.30 | 900; 0.24 | 1500; 0.28 | 1000; 0.26 |
| Also | | | | `lean` 0.35 |

A **grove**, and the bushes for either of them:

| | Big | Small | Bush |
|---|---|---|---|
| `tall` / `trunk` | 12 / 7 m | 9 / 5.5 m | 2 / 0.9 m |
| `radius` | 0.18 | 0.14 | 0.025 |
| `wide`, `lobes`, `lobe` | 3.8; 11; 1.5 | 3; 10; 1.3 | 1; 9; 0.6 |
| `lights`, `step` | 1700; 0.26 | 1400; 0.24 | 600; 0.13 |
| Also | `crown` 0.35 | `crown` 0.35 | `stems` 5, `lean` 0.7, `crown` 0.05, `hang` 0.95, `card` 0.5, `wave` 0.1, `solid` 0, `group` `bush` |

They are the ones of `grove.tres`, the kit's example. The leaves of the first two start at about 4 m.

A **park**, with outlines that do not repeat. It is what helps the most: with a single kind of crown they all look like parasols.

| | Oak, crown down low | Low, three trunks | Leaning a lot |
|---|---|---|---|
| `tall` / `trunk` | 10 / 5 m | 5 / 2.4 m | 11 / 7 m |
| `radius`, `stems`, `lean` | 0.28; 1; 0.05 | 0.09; 3; 0.3 | 0.18; 1; 0.55 |
| `crown`, `hang` | 0.35; 0.85 | 0.45; 0.75 | 0.35; 0.62 |
| `wide`, `lobes`, `lobe` | 4.6; 15; 1.7 | 2.2; 11; 1 | 3.6; 10; 1.5 |
| `lights`, `step` | 2400; 0.28 | 1500; 0.2 | 1700; 0.26 |
| Also | `wave` 0.3 | `wave` 0.2, `card` 0.8 | |

All of them with `full` 0.9 if they are few; with 0.84 if they repeat. A tall narrow one, like a poplar, does not come out well: the clumps stay apart.

- **How thick** (`full`): from 0.82 to 0.84 for what repeats the most, and up to 0.9 for the few that are seen up close. The last points are the dear ones: from 0.84 to 0.9 the leaves double, and in a forest it shows in the milliseconds. A crown that looks right lets 6 to 15% of sky through; over 18% it already looks thin. If **Check** says that it does not get there, it lacks tips (a higher `lights`) or branches with more leaves.
- Another `seed`, another tree. Two or three of each are enough.
- `solid` is how high up the trunk stops people: 2.4 m. A bush, 0.
- How thick a limb is comes from what it carries: the sum of its children to the power of 2.1.
- Leaves go where the limb is under 2.6 cm in radius: one on each end, and then where the sky shows.
- Thick compound leaves: smaller cards (`card` 0.6), or the crown clots.
- **Straight and leaning ones of the same kind:** the same numbers and the same `seed`, and change only `lean`.
- The foot is seen up close and the kit leaves it plain: roots and buttresses are another job.
- It gets ruined: lowering `lobes` to three or four in a tree. The balls come back.

## 4. Into the game

**Grow** leaves everything in place: the imports of the textures, two materials per group (`tree_bark.tres` and `tree_leaves.tres`) and each `.glb` with its own and with its collision. There is no need for a scene per tree.

- **Bushes go in another group** (`group`), with materials of their own: they sway less, and do not turn into photos where the trees do. With the same ones, they would disappear there.
- **A bark of your own.** Replace `bark_color` and `bark_normal`. It has to repeat: in the scans it is the texture of the **branches**, and the trunk's is an unwrapped cut-out that does not work. The mesh repeats it every 1.2 m.
- If you change the imports by hand, leave the mipmaps and **Preserve Alpha Test Coverage** in the sheet. It gets ruined: with no mipmaps, the crowns flicker as soon as you step away.

## 5. The light of the leaves

- **Normal**: 60% the clump's, 30% the whole crown's and 35% the card's. It already comes in the mesh. It gets ruined: pushing them upwards, which flattens the crown. On average, the vertical has to be between 0.1 and 0.3; at 0.5 it already shows.
- **How much each leaf leans** (`bumps`) comes from the sheet, by how the card is placed and which side one looks at.
- **Red of the vertex**: how much sky gets there, from 0.3 to 1. With a lower floor the heart of the crown turns black by day.
- **`see_through`** 1.5 by day. What goes through shines more when looking at the light.
- **`through_tint`**: green, (0.86, 1, 0.7). Yellower, it looks like autumn.
- **At night** (`night` = 1): almost grey and barely bluish, and 45% of the light that goes through. With the moon behind, without this the leaves turn white with a filter and neon without it. The game writes it by the hour in every material of the tree: leaves, bark and photos.

### A light to start from

| | Misty jungle | Clear day | Sunset | Moonlit night |
|---|---|---|---|---|
| Sun: energy, colour | 2; (1, 0.95, 0.86) | 3; (1, 0.95, 0.86) | 2.2; (1, 0.66, 0.4) | 0.9; (0.73, 0.82, 1) |
| Fog (`fog_density`) | 0.012 | 0.0015 to 0.004 | 0.0025, (0.86, 0.6, 0.42) | 0.012, almost black |
| Tones (`tonemap_mode`) | AgX | Filmic | Filmic | AgX |
| `night` | 0 | 0 | 0 | 1 |

The sun, from the side or facing the camera, about 40° up (at sunset, 11°): with the sun at your back, the leaves turn flat. With SkyKit or PostKit in the game, they are in charge.

## 6. The wind

- **The tree**: it leans by the square of its height. `lean_m`, about 1 m at the top of one of 22 m (`tall_m`).
- **The branch**: `branch_flex` 0.16 m at the tip. The weight is painted in UV2: 0 where it grows, 1 at the tip, and the sides apart.
- **The leaf**: `leaf_flutter` 0.8. It slides a bit of the texture and tilts its normal, each patch at its own pace; `leaves_across` is how many leaves fit across the sheet.
- **Its own wind**: `wind_dir`, `wind_strength`, `lean_m` and `tall_m` are the same in the bark and in the leaves.
- **With GrassKit**: copy `leaves_in_kits.gdshader`, `bark_in_kits.gdshader` and `tree_in_kits.gdshaderinc` from [code/](code/) into the game, and put them in the materials in place of the kit's. If the game has no ImpostorKit, take its line out at the top of `tree_in_kits.gdshaderinc`. The wind becomes the grass's, and how much they lean is a `GrassSway` with both materials in `materials`: `bend_m` 1, `height_m` 22 and `wobble_m` 0.15 in the jungle; 0.4, 12 and 0.06 in the grove; another for the bushes, 0.15, 2.4 and 0.03. There has to be a `GrassField3D` or a `GrassWindTicker` in the scene, and something in the scene has to hold the `GrassSway` (an `@export var sways: Array[GrassSway]`): one that nobody names is not loaded, and the trees stay still.
- **With temporal smoothing** (TAA, FSR 2, MetalFX), Godot has to know how the leaves move, or it blends them with the frame before. That is what `float now = TIME;` in `vertex()` is for: do not take it out, nor change `TIME` for a clock that the game writes. With MetalFX at 50%, the sharpness of a bush at 2.4 m is 0.22 like this and 0.15 with a clock of its own; still, 0.24.
- It gets ruined: the same gust for all of them on the same frame. It has to travel.
- **Something that hangs** (a vine, a sign): a rope of seven points with weight at the tip. Two that hang together need another weight, another drag, another length and a swirl of their own, or they swing as one. Measure it: the correlation between any two should stay under 0.3.

## 7. From afar

- Whole up to about 26 m; after that, photos. On the web and in Mobile there are no photos: use the import's levels of detail and fewer trees.
- The sum that matters is **centimetres per pixel of the photo**: the height of the tree divided by the pixels of height. At 8 cm it looks like watercolour; at 4, it does not.
- 24 sides and big photos are better than 36 and small ones.
- Changing the tint or the leaves means taking them again.
- **Video memory**: 24 × 3 photos of 384 × 768 are about 70 MB per tree; of 256 × 384, 25 MB, and it is enough for a grove of 12 m. Each different tree adds its own.

With ImpostorKit, for trees that are seen from the ground: `sides` 24, `heights` 3, `lowest_deg` -40, `highest_deg` 0, `photo_px` 384 × 768. Then:

1. Take the photos and draw them with `make_field()`, at the same places as the trees ([godot-impostor-kit](../godot-impostor-kit/SKILL.md)).
2. Put the shaders in [code/](code/) into the materials of the trees (recipe 6): the tree gives up its pixels where the photo arrives. With no GrassKit, take its line out at the top of `tree_in_kits.gdshaderinc`.
3. In the `material` of the `ImpostorSet`, a material with `far_trees.gdshader` and the same numbers as the leaves. With the kit's plain material, at night the trees behind are much brighter than the near ones.
4. If a `PropField3D` draws them, `hide_far()` does not find it. Tell it yourself:

```gdscript
# `far_levels` is a PropTreeLevels, the one in the `levels` of the field.
far_levels.far_m = photos.from_m
far_levels.melt_m = photos.fade_m
for each: ShaderMaterial in [bark, leaves]:
	each.set_shader_parameter(&"impostor_from_m", photos.from_m)
	each.set_shader_parameter(&"impostor_fade_m", photos.fade_m)
```

- Check it like this: the same view with `from_m` at 3 and at 900. With these shaders, the crowns are just as bright by day and by night.

## 8. Solid and planted

- The trunk comes with its `StaticBody3D`, in three pieces that follow the curve. It is on layer 1; for another, an inherited scene of the `.glb` (right click › **New Inherited Scene**) with another `collision_layer` in `Solid1`, `Solid2` and `Solid3`.
- With PropKit: `field.add(load("res://trees/tall.glb"), place)` in a `PropField3D` with `is_solid`, and `moved_m` at 2, which is how far the wind takes them out of place. The meshes are named `Wood` and `Crown`: both are drawn up to `far_m` (do not name them `Near`: for PropKit that is "only up close", and crowns would be left with no trunk). The bushes, in another field, without `is_solid` and with `levels` of their own: `far_m` 45, or 0 if they make a hedge that is seen from afar.
- **If something takes layer 1 for the ground** (the grass of GrassKit, a navmesh), put the trunks on another: otherwise the ground rises at the foot of each one.
- **A hedge that nobody sees through:** two rows of bushes, one every 1.3 m, the second row 1.1 m further out and half a step along. With `hang` 1.15, `crown` 0 and `full` 0.92, and sunk 18 cm: the leaves start at that height, and one would see under them.
- Spacing of 4 to 4.5 m with jungle trees, 5 m in a grove. At 3 m they cover the moon.
- **Closing the sides:** around the solid trees, a belt 40 m wide of trees that are only photos (the extra places in `make_field()`, from where the real ones are already photos) and bushes on the edge. For 55 solid trees within 26 m: 420 photos between 36 and 75 m, and 90 bushes between 20 and 34.
- The thin one, twice as many as the others. The leaning one, few: its angle repeats and it shows.
- Right by the edge of the path there is no free straight line left: whatever crosses between the trees has to dodge in short steps.
