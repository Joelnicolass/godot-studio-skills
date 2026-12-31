# Recipes

The numbers are to start from: they are adjusted by looking, with the photo next to it.

## 1. Choosing the scans

From [Poly Haven](https://polyhaven.com/models), CC0: they can be used and changed without asking, also in a game that is sold. The ones that work are trees and bushes whose leaves are loose geometry: `pick_branches.py` takes each leaf and each twig apart, and finds which bigger branch it hangs from. Download them at 2K: the shape weighs the same at every resolution.

- Tried: `tree_small_02` (small green leaf, 110 MB), the one that looks best, and `island_tree_02` (wide yellowish leaf, 56 MB).
- Branch length: from 0.6 to 1.5 m. Shorter, the crown asks for too many; longer, the card shows.
- The program sorts them by how full and flat they are, but **the last word is the eye's**: a small sheet with eight per species. Leave out the bare ones and the ones that hang backwards.
- **There must be air between the leaves.** In the ones that work, leaves fill 10 to 20% of the cell. It gets ruined: with very thick branches, like those of `jacaranda_tree` (33 to 51%), each card looks like a single giant leaf. The program puts them first all the same.
- `fetch_polyhaven.py` uses the site's API, which asks every program to say its name: it is `AGENT`, at the top of the file. A game or a tool that downloads models **while it runs** also has to say that they come from Poly Haven.

## 2. The sheet

A row per species, a column per branch, with the stem at the bottom middle. With no light: only the colour, with a hint of shade between leaves. It is baked at 1024 per branch; in the game half of that is enough if the crowns are more than 8 m away and no bushes use the same sheet (**Process › Size Limit** when importing).

The `.json` keeps how many metres each cell measures: the size of the card comes from there and not from a made-up number.

- It gets ruined: leaves in black rectangles. These scans come cut out over black, with no alpha; the program takes black as air in the materials with `leaves` or `twigs` in their name.

## 3. The tree

`grow_tree.py` spreads points of light in clumps, and the limbs grow towards the closest ones. The uneven forks, the elbows and the holes come out on their own.

A **jungle**, with the crown out of the frame:

| | Big | Thin | Medium | Leaning |
|---|---|---|---|---|
| `tall` / `trunk` | 24 / 16 m | 18 / 12 m | 21 / 14 m | 17 / 12 m |
| `radius` | 0.27 | 0.12 | 0.19 | 0.17 |
| `wide`, `lobes`, `lobe` | 5.6; 10; 2.3 | 2.7; 6; 1.4 | 5; 10; 1.6 | 3.5; 7; 1.5 |
| `lights`, `step` | 2000; 0.30 | 900; 0.24 | 1500; 0.28 | 1000; 0.26 |
| Also | | | | `lean=.35` |

A **grove** or a park, with low branches, and the bushes for either of them:

| | Big | Small | Bush |
|---|---|---|---|
| `tall` / `trunk` | 12 / 7 m | 10 / 6 m | 2.4 / 0.7 m |
| `radius` | 0.18 | 0.15 | 0.03 |
| `wide`, `lobes`, `lobe` | 3.8; 11; 1.5 | 3.2; 10; 1.3 | 1.1; 6; 0.6 |
| `lights`, `step` | 1700; 0.26 | 1400; 0.24 | 420; 0.14 |
| Also | `crown=.35` | `crown=.35` | `crown=.1 card=.6 wave=.1 solid=0` |

- Another `seed`, another tree. Two or three of each are enough.
- `solid` is how high up the trunk stops people: 2.4 m. A bush, 0.
- How thick a limb is comes from what it carries: the sum of its children to the power of 2.1.
- Leaves go where the limb is under 2.6 cm in radius, about two per tip.
- Thick compound leaves: smaller cards (`card=.6`) and fewer doubles, or the crown clots.
- The foot is seen up close and this program leaves it plain: roots and buttresses are another job.
- It gets ruined: lowering `lobes` to three or four in a tree. The balls come back.

## 4. Into the game

1. **Importing.** The colour sheet: **Compress › Mode** in VRAM Compressed, **Mipmaps › Generate** and **Preserve Alpha Test Coverage**. The normals (sheet and bark): VRAM Compressed, **Normal Map** in Enable, and mipmaps.
2. **A bark that repeats.** In the scans it is the texture of the **branches** (`*_branch_diff`, `*_branches_diff`, and its `_nor_gl`). The trunk's is an unwrapped cut-out and does not work. The mesh repeats it every 1.2 m.
3. **Two materials for all the trees, and another two for the bushes:** one with `bark.gdshader` (`bark_color`, `bark_normal`) and one with `leaves.gdshader` (`leaf_color`, `leaf_normal`). Bushes sway less (`tall_m` 2.4, `lean_m` 0.15, `branch_flex` 0.08) and do not turn into photos where the trees do: with the same materials, they would disappear there.
4. **Each `.glb` to its materials:** double click › Materials › **Use External**, `bark` and `leaves`. There is no need for a scene per tree: the `.glb` already brings the collision.

Without opening the editor, the same in the `.import` files, and then `godot --headless --path <game> --import`:

```ini
# colour sheet; the normals, also with compress/normal_map=1 and without preserve_alpha_test_coverage
compress/mode=2
mipmaps/generate=true
mipmaps/preserve_alpha_test_coverage=true
detect_3d/compress_to=0
# each .glb
_subresources={
"materials": {
"bark": { "use_external/enabled": true, "use_external/path": "res://trees/tree_bark.tres" },
"leaves": { "use_external/enabled": true, "use_external/path": "res://trees/tree_leaves.tres" }
}
}
```

The `.gdshaderinc` files go in the same folder as the shaders. With no ImpostorKit in the game, delete `far_trees.gdshader`: it does not compile.

- It gets ruined: the sheet with no mipmaps. The crowns flicker as soon as you step away.

## 5. The light of the leaves

- **Normal**: 60% the clump's, 30% the whole crown's and 35% the card's. It already comes in the mesh. It gets ruined: pushing them upwards, which flattens the crown. On average, the vertical has to be between 0.1 and 0.3; at 0.5 it already shows.
- **How much each leaf leans** (`bumps`) comes from the sheet, by how the card is placed and which side one looks at. It is worked out in each pixel: the mesh's tangents are no good, they are the clump's.
- **Red of the vertex**: how much sky gets there, from 0.3 to 1. With a lower floor the heart of the crown turns black by day.
- **`see_through`** 1.5 by day. What goes through shines more when looking at the light.
- **`through_tint`**: green, (0.86, 1, 0.7). Yellower, it looks like autumn.
- **At night** (`night` = 1): almost grey and barely bluish, and 45% of the light that goes through. With the moon behind, without this the leaves turn white with a filter and neon without it. The game writes it by the hour in every material of the tree: leaves, bark and photos.

### A light to start from

| | Misty jungle | Clear day | Moonlit night |
|---|---|---|---|
| Sun: energy, colour | 2; (1, 0.95, 0.86) | 3; (1, 0.95, 0.86) | 0.9; (0.73, 0.82, 1) |
| Fog (`fog_density`) | 0.012 | 0.0015 to 0.004 | 0.012, almost black |
| Tones (`tonemap_mode`) | AgX | Filmic | AgX |

The sun, from the side or facing the camera, about 40° up: with the sun at your back, the leaves turn flat. With SkyKit or PostKit in the game, they are in charge.

## 6. The wind

- **The tree**: it leans by the square of its height. `lean_m`, about 1 m at the top of one of 22 m (`tall_m`).
- **The branch**: `branch_flex` 0.16 m at the tip. The weight is painted in UV2: 0 where it grows, 1 at the tip, and the sides apart.
- **The leaf**: `leaf_flutter` 0.8. It slides a bit of the texture and tilts its normal, each patch at its own pace; `leaves_across` is how many leaves fit across the sheet.
- **Its own wind**: `wind_dir`, `wind_strength`, `lean_m` and `tall_m` are the same in the bark and in the leaves.
- **With GrassKit**: take the slashes off `#define WITH_GRASSKIT` in `tree_common.gdshaderinc`. The wind becomes the grass's, and how much they lean is a `GrassSway` with both materials in `materials`: `bend_m` 1, `height_m` 22 and `wobble_m` 0.15 in the jungle; 0.4, 12 and 0.06 in the grove; another for the bushes, 0.15, 2.4 and 0.03. There has to be a `GrassField3D` or a `GrassWindTicker` in the scene.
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
2. Take the slashes off `#define WITH_IMPOSTORKIT` in `tree_common.gdshaderinc`: the tree gives up its pixels where the photo arrives.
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

- The trunk comes with its `StaticBody3D`, in three pieces that follow the curve: less than 4 cm from the bark. It is on layer 1; for another, an inherited scene of the `.glb` (right click › **New Inherited Scene**) with another `collision_layer` in `Solid1`, `Solid2` and `Solid3`.
- With PropKit: `field.add(load("res://trees/tall_a.glb"), place)` in a `PropField3D` with `is_solid`, and `moved_m` at 2, which is how far the wind takes them out of place. The meshes are named `Wood` and `Crown`: both are drawn up to `far_m` (do not name them `Near`: for PropKit that is "only up close", and crowns would be left with no trunk). The bushes, in another field, without `is_solid` and with `levels` of their own (`far_m` 45).
- Spacing of 4 to 4.5 m with jungle trees, 5 m in a grove. At 3 m they cover the moon.
- **Closing the sides:** around the solid trees, a belt 40 m wide of trees that are only photos (the extra places in `make_field()`, from where the real ones are already photos) and bushes on the edge. For 55 solid trees within 26 m: 420 photos between 36 and 75 m, and 90 bushes between 20 and 34.
- The thin one, twice as many as the others. The leaning one, few: its angle repeats and it shows.
- Right by the edge of the path there is no free straight line left: whatever crosses between the trees has to dodge in short steps.
