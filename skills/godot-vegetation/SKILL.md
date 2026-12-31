---
name: godot-vegetation
description: >-
  Make photorealistic 3D trees, bushes and forests: when the forest "looks like a game", trees are
  lollipops or pipes, crowns look grey, flat or like plastic, leaves do not move or the background
  looks like watercolour. Brings the method and the programs: downloading CC0 scans from Poly Haven,
  taking whole branches out of them, photographing them into a sheet, growing a tall tree with
  Blender and exporting it; and the shaders for leaves, bark and far trees (light through the leaves,
  wind, night). Use to make a tree, a bush, a jungle, foliage, a tree generator or a foliage shader.
  Planting and drawing thousands, or trees already made: godot-prop-kit; photos for very far away,
  godot-impostor-kit; grass and wind, godot-grass-kit; rocks and furniture, godot-infinigen. Not for
  low poly or pixel art.
---

# Godot — vegetation that passes for a photo

A forest convinces by its **structure** before its texture: tall trunks, several layers behind, the crown out of the frame and the sides closed. Then comes the **light** (the sun goes through the leaves), and only then the detail.

| File | When |
|---|---|
| This one | Always: the method and the rules |
| [recipes.md](recipes.md) | When building it: each step, its starting numbers and how it gets ruined |
| [discarded.md](discarded.md) | **Before proposing something**: what was already tried and did not work |
| [code/](code/) | The programs ([fetch_polyhaven.py](code/fetch_polyhaven.py), [pick_branches.py](code/pick_branches.py), [branch_sheet.py](code/branch_sheet.py), [grow_tree.py](code/grow_tree.py)) and the shaders ([bark](code/bark.gdshader), [leaves](code/leaves.gdshader), [far_trees](code/far_trees.gdshader), and what they share: [tree_common](code/tree_common.gdshaderinc), [tree_light](code/tree_light.gdshaderinc)) |

It takes Blender 4.2 or newer, and Python with numpy and scipy. The programs stay out of the game; the shaders, the `.glb` files and the textures go in.

**Ask before downloading anything:** which models, from where and how much they weigh (5 to 220 MB each). And before making trees, whether the eight that [PropKit](../godot-prop-kit/SKILL.md) brings are not enough.

## 1. First, look

1. **A photo of the real place next to the screenshot**, both in grey and the same size. It is what puts everything else in order.
2. **The screenshot, as the player sees it:** coming in through the menu, with their graphics options and in motion. One chosen frame at top quality lies.
3. **What gives the game away, from most to least.** Almost always in this order: the shape of the trees, no plants between the ground and the crowns, fog and light, an even ground, resolution.
4. **Structure is tried before modelling.** Change the mix and the height with what there is, only in memory, and see whether the forest shows up. That says which model is missing. It is not delivered: it is a test.

## 2. Rules

1. **Height is modelled, not stretched.** A low tree scaled up has the crown of a willow, and it shows at once.
2. **Limbs grow; leaves go at the tips.** No masses of leaves stuck to a pole.
3. **Leaves are photos of whole branches**, taken out of a scan. Each one costs four triangles.
4. **Normals are the clump's, not the card's.** With each card's own normal the crown flickers; with a single ball for the whole crown, it is a balloon.
5. **Light goes through the leaves.** Without that, against the light they turn grey or black, and it is the first thing one sees when looking up.
6. **The colour is the photo's.** Do not dull it in the material so that it looks right at night: at night it fades with the hour (`night`).
7. **Wind at three scales:** the tree leans, the branch bends by its painted weight, and each leaf trembles on its own. Wood and leaves read the same wind: the material that is left out stays still and comes apart.
8. **Let the light in.** A thick forest covers the moon and kills the backlight. The spacing opens up; the light does not go up.
9. **It counts if it holds with no filters.** By day, by night, with the post-processing and without it.
10. **Old models are not deleted:** they stop being planted.

## 3. The method

```bash
python3 -I fetch_polyhaven.py scans 2k tree_small_02 island_tree_02
python3 pick_branches.py scans/tree_small_02/tree_small_02_2k.gltf .6 1.5 small.npz
blender -b -P branch_sheet.py -- try 220 small.npz:0,1,2,3,4,5,6,7      # small, to choose by eye
blender -b -P branch_sheet.py -- sheet 1024 small.npz:2,5,6,4            # the final one
blender -b -P grow_tree.py -- tall_a.glb sheet 0 seed=1 tall=24 trunk=16 radius=.27 wide=5.5
```

On macOS, `blender` is `/Applications/Blender.app/Contents/MacOS/Blender`. The `0` after `sheet` is the row of the sheet: the species.

1. **Scans → branches → sheet.** Four species by four branches are enough for a forest; to start, two.
2. **Three or four trees and a bush or two** with the same sheet. First choose the kind of forest: in a jungle, tall bare trunks; in a grove, trees of 10 to 12 m with low branches ([recipe 3](recipes.md)).
3. **Into the game:** the imports and the materials ([recipe 4](recipes.md)). The trunk already comes solid.
4. **Each one alone, at eye level**, lit from the side: whole, the foot, and the crown from below.
5. **In the forest, against the light**, by night and by day.
6. **The far version, and the sides closed** ([recipes 7 and 8](recipes.md)). Only then does it replace the old ones.
7. **A video of the wind.** It does not show in a photo.
8. **Measure:** milliseconds in the same places, before and after; that every place can be reached; bump into each kind.

## 4. By what they tell you

| They say | It tends to be | Try |
|---|---|---|
| "You can tell it's a game" | Crowns in view, whole and round | Trunks of 15 to 25 m, first branch above 10 |
| "They look like lollipops" | Leaves in a ball | Growing the limbs: holes and uneven clumps |
| "Trunks like snakes" | A regular wave | One long uneven curve, with an elbow |
| "The crowns are grey, like plastic" | A dull colour, no light through, cards too big | The photo's colour, `see_through`, cards of about 1 m |
| "The crowns are flat" | The normals look up | Running `grow_tree.py` again with the same numbers ([recipe 5](recipes.md)) |
| "The leaves smear when they move" | The temporal smoothing does not know that they move | `TIME` in `vertex()` ([recipe 6](recipes.md)) |
| "Neon green" | Too much light through, or a tint too many | `through_tint` towards green and not towards yellow; at night, `night` |
| "The leaves don't move" | The material does not read the wind, or only the whole card turns | Rule 7 |
| "You can see the horizon between the trunks" | The forest ends where the solid trees end | A belt of photos and bushes around it ([recipe 8](recipes.md)) |
| "The leaves look giant" | A branch so full that it reads as one leaf | Another branch from the small sheet ([recipe 1](recipes.md)) |
| "The crowns flicker from afar" | The sheet was imported with no mipmaps | [Recipe 4](recipes.md) |
| "The background looks like watercolour" | Few pixels per photo for such a tall tree | Fewer sides and each photo bigger: 4 cm per pixel or better |
| "At night the ones behind glow" | The far photos use another light | `far_trees.gdshader` ([recipe 7](recipes.md)) |
| "The light is gone" | Too many trees | Rule 8 |

## 5. Done when

- The screenshot next to the photo is not given away by the shape of the trees.
- It holds by day and by night, with filters and without them, looking ahead and up.
- In the video, two neighbouring branches do not move together, and the wood does not come apart from the leaves.
- The change to the far version is not seen when walking towards a tree.
- One bumps into every kind, and every place can still be reached.
- It costs the same as what it replaced, or less.

## 6. With the kits

The shaders work on their own. If the game already has these kits, use them; if not, offer them (skill [godot-kits](../godot-kits/SKILL.md)). How each one connects is in its recipe.

| Question | Who answers |
|---|---|
| How to **make** a tree that passes for a photo | This skill |
| Where each one goes, drawing thousands, bumping into them, the navmesh | [PropKit](../godot-prop-kit/SKILL.md): `PropField3D`, with `is_solid` |
| Moving in the same wind as the grass | [GrassKit](../godot-grass-kit/SKILL.md): one line in `tree_common.gdshaderinc` |
| The forest up to the horizon (Forward+) | [ImpostorKit](../godot-impostor-kit/SKILL.md): another line, and `far_trees.gdshader` |
| No hitch the first time it shows up | [WarmupKit](../godot-warmup-kit/SKILL.md) |
| Rocks, furniture, stones that differ | [godot-infinigen](../godot-infinigen/SKILL.md) |
| A `.glb` that is too heavy | [godot-meshoptimizer](../godot-meshoptimizer/SKILL.md), but not the crown: with fewer triangles it loses leaves. The levels that the import builds do no harm: in the crown they only act hundreds of metres away |

## 7. Where it comes from

From a first-person horror game, 3D, in Forward+, in a jungle at night: the rules, the numbers and what was discarded come from there. The new trees cost less than the ones they replaced: in the same places and at top quality, 38 to 41 ms per frame before and 33 to 35 after, on a 2024 laptop.

The kit rewrote the code and tried it in empty projects, with three scans from Poly Haven: a jungle of 113 trees, by day and by night, and a grove by day. In Forward+, Mobile and Compatibility, with its own wind and with GrassKit's, and with ImpostorKit's photos in Forward+. The imports, the bark, the solid trunk, the bushes, the grove, the lean of the whole tree and the light of the photos come from there.

Not tried: a game exported to the web or to a phone, and scans that are not from Poly Haven. The limbs grow with the method of Runions, Lane and Prusinkiewicz, "Modeling Trees with a Space Colonization Algorithm" (2007).
