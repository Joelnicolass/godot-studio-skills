---
name: godot-vegetation
description: >-
  Make photorealistic 3D trees, bushes and forests: when the forest "looks like a game", trees are
  lollipops or pipes, crowns look thin, grey, flat or like plastic, leaves do not move or the
  background looks like watercolour. TreeKit addon: takes whole branches out of a CC0 scan and grows
  with Blender trees that carry them at their tips, solid, with shaders for leaves and bark (light
  through the leaves, wind, night); with buttons in the editor, from the console or out of Godot. Use
  to make a tree, a bush, a jungle, foliage, a tree generator, a foliage shader or /add-trees.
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
| [code/](code/) | The shaders that join TreeKit with GrassKit and ImpostorKit: [leaves_in_kits](code/leaves_in_kits.gdshader) and [bark_in_kits](code/bark_in_kits.gdshader), with [what they share](code/tree_in_kits.gdshaderinc), and [far_trees](code/far_trees.gdshader) for the far photos |

The programs and the shaders are the addon **TreeKit**'s (`addons/tree_kit/`); this skill is the method. Reference: `addons/tree_kit/README.md`, with each number and each step. If the addon is not there:

```bash
bash <repo>/install.sh --addon-only /path/to/godot-project tree_kit  # <repo>: the clone of the kits (skill godot-kits, §5)
```

It takes Blender 4.2 or newer to make the trees, not to play. Narrow request: `/add-trees`.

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

A person uses the buttons of the `TreeRecipe`. An agent does the same without opening the editor:

```bash
godot --headless --path <game> --import     # with the addon just copied: without this, TreeRecipe is not known
python3 addons/tree_kit/blender/fetch_scans.py /out/of/the/game/scans 2k tree_small_02     # only with an OK
godot --headless --path <game> --script res://addons/tree_kit/tools/make_trees.gd -- res://trees/forest.tres leaves
# look at the sheets it names and write the chosen numbers in the `branches` of each TreeScan (how: the kit's README)
godot --headless --path <game> --script res://addons/tree_kit/tools/make_trees.gd -- res://trees/forest.tres
godot --headless --path <game> --import
```

`forest.tres` is a `TreeRecipe`: start from `addons/tree_kit/examples/minimal/trees/grove.tres`. It works with no scans too, with the leaves of the example: copy its whole folder into the game and change `folder`.

1. **Scans → branches → sheet.** Four species by four branches are enough for a forest; to start, two.
2. **Three or four trees and a bush or two** with the same sheet. First choose the kind of forest: in a jungle, tall bare trunks; in a grove or a park, trees of 5 to 12 m, different from one another ([recipe 3](recipes.md)).
3. **Read what Check says** of each one, and fix what it tells of: a thin crown, a flat crown, a trunk one walks through.
4. **Each one alone, at eye level**, lit from the side: whole, the foot, and the crown from below.
5. **In the forest, against the light**, by night and by day. The kit's `tools/look_at_trees.gd` measures it and saves the pictures.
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
| "The crown is thin" | More than 20% of sky is seen through it | Raising `full` ([recipe 3](recipes.md)) |
| "The crowns are flat" | The normals look up | Growing it again with TreeKit ([recipe 5](recipes.md)) |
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

The trees work on their own. If the game already has these kits, use them; if not, offer them (skill [godot-kits](../godot-kits/SKILL.md)). How each one connects is in its recipe.

| Question | Who answers |
|---|---|
| How to **make** a tree that passes for a photo | This skill, with TreeKit |
| Where each one goes, drawing thousands, bumping into them, the navmesh | [PropKit](../godot-prop-kit/SKILL.md): `PropField3D`, with `is_solid` |
| Moving in the same wind as the grass | [GrassKit](../godot-grass-kit/SKILL.md), with the shaders in [code/](code/) |
| The forest up to the horizon (Forward+) | [ImpostorKit](../godot-impostor-kit/SKILL.md), with the same ones and `far_trees.gdshader` |
| No hitch the first time it shows up | [WarmupKit](../godot-warmup-kit/SKILL.md) |
| Rocks, furniture, stones that differ | [godot-infinigen](../godot-infinigen/SKILL.md) |
| A `.glb` that is too heavy | [godot-meshoptimizer](../godot-meshoptimizer/SKILL.md), but not the crown: with fewer triangles it loses leaves. The levels that the import builds do no harm: in the crown they only act hundreds of metres away |

## 7. Where it comes from

From a first-person horror game, 3D, in Forward+, in a jungle at night: the rules, the numbers and what was discarded come from there. The new trees cost less than the ones they replaced: in the same places and at top quality, 38 to 41 ms per frame before and 33 to 35 after, on a 2024 laptop.

Then it was made again as TreeKit and tried in empty projects, with three scans from Poly Haven: a jungle of 113 trees, by day and by night, and a grove. In Forward+, Mobile and Compatibility, with its own wind and with GrassKit's, and with ImpostorKit's photos in Forward+. How thick the crown is, the bark, the solid trunk, the bushes, the grove, the lean of the whole tree and the light of the photos come from there.

Not tried: a game exported to the web or to a phone, and scans that are not from Poly Haven. The limbs grow with the method of Runions, Lane and Prusinkiewicz, "Modeling Trees with a Space Colonization Algorithm" (2007).
