# <img src="icons/tree_kit.svg" width="28" height="28" alt=""> TreeKit

Makes trees and bushes that pass for a photo. It takes whole branches out of a scanned tree, photographs them into a sheet and grows trees that carry them at their tips, with a solid trunk, light through the leaves, wind and night.

It is three steps, with buttons in Godot or from the console in any project: the program is the same one and does not need Godot.

| Step | What it does |
|---|---|
| **Take leaves** (`leaves`) | Takes the branches out of the scans and shows them numbered. You choose by eye |
| **Grow** (`grow`) | Makes the final sheet and the trees, as `.glb`. In Godot, the materials and the imports too |
| **Check** (`check`) | Says in numbers what gives each tree away: a thin or flat crown, a trunk one walks through |

**It takes** [Blender](https://www.blender.org) 4.2 or newer to make the trees, not to play. Godot 4.8. The trees work in Forward+, Mobile and Compatibility.

## In 3 steps

1. Copy `addons/tree_kit/` into the game and enable the **TreeKit** plugin. Open `examples/minimal/minimal.tscn` and press F6: a grove made with the kit. N goes from day to night, and W changes the wind.
2. Open `examples/minimal/trees/grove.tres`, save it in your game with **Save As**, for example as `res://trees/forest.tres`, and change `folder` to `res://trees`. It is a recipe (`TreeRecipe`) with four trees (`TreeSpecies`): change their numbers or add others. Copy only that file, not the folder.
3. Press **Grow**. The `.glb` files end up in that folder, with their materials on and their collision: drag them into the scene. With no scans, it uses the leaves that the kit brings.

Blender is looked for in the variable `BLENDER`, in Editor Settings › FileSystem › Import › Blender Path, and in the places where it tends to be installed.

## Leaves of your own

1. Download a scanned tree whose leaves are loose geometry. The ones from [Poly Haven](https://polyhaven.com/models) work and are CC0. They are heavy (5 to 220 MB): keep them out of the game.

   ```bash
   python3 addons/tree_kit/blender/fetch_scans.py scans 2k tree_small_02
   ```

2. In the `TreeRecipe`, add a `TreeScan` with the `.gltf` and press **Take leaves**.
3. The small sheet shows up in the inspector of the `TreeScan`: choose three or four branches with a click. Look for the ones that let air through their leaves; a very thick one reads as a single giant leaf.
4. Press **Grow**. Each scan is a row of the sheet, and the `leaves` of each species says which one it uses.

## Without opening the editor

The first time, after copying the addon, import: otherwise Godot does not know `TreeRecipe` yet.

```bash
godot --headless --path <game> --import
godot --headless --path <game> --script res://addons/tree_kit/tools/make_trees.gd -- res://trees/forest.tres
godot --headless --path <game> --import
```

After the recipe go the step (`leaves`, `grow` or `check`) and, if you want, the names of some trees.

To write the recipe by hand, copy `grove.tres`. A scan is added to it like this, with its whole path:

```ini
[ext_resource type="Script" path="res://addons/tree_kit/core/tree_scan.gd" id="scan_script"]

[sub_resource type="Resource" id="oak_scan"]
script = ExtResource("scan_script")
file = "/out/of/the/game/scans/tree_small_02/tree_small_02_2k.gltf"
branches = PackedInt32Array(2, 5, 6, 15)

# and inside of [resource]
scans = Array[ExtResource("scan_script")]([SubResource("oak_scan")])
```

## Without Godot

The recipe is a `.json`, with the paths from where it is itself:

```json
{
  "scans": [{"file": "scans/tree_small_02/tree_small_02_2k.gltf", "branches": [2, 5, 6, 15]}],
  "folder": "trees",
  "trees": {
    "round": {"seed": 3, "tall": 12, "trunk": 7, "radius": 0.18, "crown": 0.35, "wide": 3.8, "lobes": 11, "lobe": 1.5},
    "leaning": {"seed": 3, "tall": 12, "trunk": 7, "radius": 0.18, "crown": 0.35, "wide": 3.8, "lean": 0.35}
  }
}
```

```bash
blender -b --factory-startup -P addons/tree_kit/blender/tree_maker.py -- leaves forest.json
blender -b --factory-startup -P addons/tree_kit/blender/tree_maker.py -- grow forest.json
blender -b --factory-startup -P addons/tree_kit/blender/tree_maker.py -- check forest.json round
```

`--factory-startup` keeps the add-ons that you have in Blender out of it.

Out comes a folder with the `.glb` files, the sheet (`leaves_color.png`, `leaves_normal.png`) and the bark. Each `.glb` has:

- `Wood`, with the material `bark`, and `Crown`, with the material `leaves`. They do not carry the textures inside: in another engine, connect the ones in the folder.
- `Solid1-convcolonly` and the ones that follow: the collision of the trunk. Godot turns them into `StaticBody3D`; in another engine they are simple meshes.
- In the crown, the red of the vertex says how much sky gets there; the blue is a random number per card; and UV2 says how much it moves with the wind, from 0 where the branch grows to 1 at its tip.

There are also `"branch_m": [0.6, 1.5]`, how long the branches it takes out are, and `"cell_px": 1024`, the pixels of each one.

## The numbers of a tree

In metres. The same numbers give the same tree; another `seed`, another of its kind.

| Number | What it is | As it comes |
|---|---|---|
| `tall`, `trunk` | The height, and how far up the trunk goes. With the leaves, it ends about 1 m taller | 22 and 14 |
| `radius` | Radius of the trunk | 0.2 |
| `stems` | How many stems grow from the same foot: several, for a bush or a clump | 1 |
| `lean` | How far aside it goes for each metre up: 0.05 straight, 0.35 leaning a little, 0.55 a lot. With several stems, how much they open up | 0.05 |
| `wave` | How much it bends | 0.5 |
| `crown` | Where the limbs start, as a share of the trunk | 0.6 |
| `wide` | How far from the middle the clumps go. From end to end the crown measures more than twice that: with 3.8, about 10 m | 4.5 |
| `lobes`, `lobe` | How many clumps and of what size. With three or four it is a lollipop | 8 and 1.8 |
| `hang` | How low the outer clumps hang: near 1, almost down to the ground: some 20 cm are left | 0.62 |
| `lights`, `step` | Points of light that the limbs look for, and the length of each step: finer, more tips | 1400 and 0.28 |
| `full` | How much the crown covers, seen from the side: 0.8 is thin; 0.9, thick. The last points are the dear ones | 0.84 |
| `card` | Size of each branch of leaves: 1, as in the scan | 1 |
| `solid` | How high up the trunk stops people. 0: one walks through | 2.4 |
| `leaves` | Which row of the sheet it uses | 0 |

`grove.tres` brings four to copy: a tall tree, two for a grove and a bush. `group`, only in Godot, joins the ones that share materials: bushes go apart from trees, because they sway less.

### What a thick crown costs

Covering the last holes takes many leaves. Cards that each tree of the example gets, by its `full` (each one is four triangles):

| `full` | 0.80 | 0.84 | 0.88 | 0.90 | 0.92 |
|---|---|---|---|---|---|
| `tall` | 587 | 767 | 1073 | 1502 | 2288 |
| `round` | 531 | 694 | 970 | 1451 | 2080 |
| `small` | 403 | 563 | 843 | 1532 | 1532 |
| `bush` | 140 | 193 | 251 | 306 | 553 |

In a real game, on an Apple M4, raising the crowns of a forest from about 0.78 to 0.88 cost 3 to 4 ms more per frame. Raising them to between 0.82 and 0.88, depending on the tree, cost nothing that could be measured. Leave what repeats the most between 0.82 and 0.84, and keep 0.9 for the few that are seen up close. **Grow** tells you when a bit less `full` saves a lot.

## What Check says

| Number | What it is | It tells you if |
|---|---|---|
| `sky` | How much sky is seen through the crown | it is over 0.18, or if it did not get to what `full` asks. A crown that looks right is between 0.06 and 0.15 |
| `looks_up` | How much the normals of the crown look up | it is over 0.35: a flat crown |
| `hollow`, `fat` | Trunk that one walks through, and air that stops one. Low limbs do not count: one always walks through them | they are over 3% |
| (giant leaf) | A branch that fills more than 28% of its place in the sheet | always: choose another one |
| `triangles`, `crown_triangles` | How many triangles | never, but **Grow** does, if a bit less `full` saves a lot |

It works with any `.glb` that has a `Crown` and a `Wood`, with its sheet (`leaves_color.png` and `leaves.json`) in the same folder. In Godot it looks at how the textures are imported too.

What only shows once it is drawn is measured by another program, which opens a small window and closes it on its own. It gives how bright the tree is by day, against the light, from below and at night, and how sharp it stays with wind and temporal smoothing. It saves a sheet with the pictures:

```bash
godot --path <game> --script res://addons/tree_kit/tools/look_at_trees.gd -- /whole/path/pictures.jpg res://trees/round.glb
```

It only measures how sharp it stays with the kit's own wind, which it can stop to compare.

## In the game

- **The hour.** Write `night` (0 by day, 1 at night) in the materials of the trees, bark and leaves: `material.set_shader_parameter(&"night", 1.0)`.
- **The wind.** `wind_dir` and `wind_strength`, the same in both materials. `lean_m` is how far the top leans in a gust, and `tall_m` is the height of the tallest of the group.
- **The light of the leaves.** `see_through` and `through_tint`: how much light goes through them, and of what colour.
- **Many.** Each tree is an ordinary scene: any way of drawing thousands will do.
- **TAA, FSR 2 and MetalFX.** The shaders tell Godot how they move. If you write one of your own, use `TIME`: with a clock that the game writes, the leaves smear.

### Your own wind, or a picture far away

Do not edit the kit's shaders: write one that includes them. What you can define before:

| Name | What for |
|---|---|
| `TREE_OWN_WIND` | The wind is yours: `tree_clock()`, `tree_wind_way()` and `tree_lean()` go in your shader |
| `TREE_IS_GONE(away_m, pixel)` | Whether something else draws this pixel, like a picture of the tree. `away_m` is from the camera to the foot |
| `TREE_PHOTO` | A picture of it is being taken: no wind, and the colour of the day |

```glsl
shader_type spatial;
render_mode cull_disabled;

uniform float gone_from_m = 60.0;
#define TREE_IS_GONE(away_m, pixel) (away_m > gone_from_m)
#include "res://addons/tree_kit/shaders/leaves_body.gdshaderinc"
```

The bark, the same, with `bark_body.gdshaderinc` and no `render_mode`. For what takes the place of the tree to have the same light, `tree_light.gdshaderinc` has the sums.

## API

| Class | |
|---|---|
| `TreeRecipe` | `scans`, `species`, `folder`, `shortest`, `longest`, `cell_px`; `take_leaves()`, `grow(some)`, `check()`, `to_dict()`, `problem()`; signals `said(line)` and `state_changed` |
| `TreeSpecies` | The numbers above, `title` (the name of the file) and `group` |
| `TreeScan` | `file`, `branches`; `toggle(branch)` |
| `TreeMaker` | Runs the program: `run(step, recipe, some)`, `blender_path()` |
| `TreeImports` | The materials and the imports: `prepare(folder, species)`, `problems(folder)` |

`grow()` and `check()` are waited for with `await`. **Grow** does not touch the materials that are there: to have them made again, delete them.

## Limits

- The foot of the trunk is plain: no roots or buttresses.
- Tall narrow crowns, like a poplar, do not come out well: the clumps stay apart.
- All the trees of a recipe use the bark of the first scan. For another, give them another `group` and change the textures in its material.
- Scans have to bring their leaves as geometry, in materials with `leaves` in their name. Tried with Poly Haven's.
- It makes no light versions for far away: Godot builds levels of detail when importing, and the crown hardly uses them.
- Not tried: a game exported to the web or to a phone, nor Windows and Linux.

## Tests

```bash
godot --headless --path treekit_lab --script res://addons/tree_kit/tests/tree_test_runner.gd
```

It ends with `TREEKIT TESTS PASS (15)`. In the kit's repo, `treekit_lab/README.md` says how to try the program and the shaders.

## Where it comes from

The limbs grow with the method of Runions, Lane and Prusinkiewicz, "Modeling Trees with a Space Colonization Algorithm" (2007). The leaves and the bark of the example come from `tree_small_02`, by Poly Haven (CC0). The code is MIT.
