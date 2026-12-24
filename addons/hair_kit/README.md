# <img src="icons/hair_kit.svg" width="32" height="32" alt=""> HairKit

Hair and fur for Godot 4, and the tools to make them, which is usually the hard part. Games draw hair as **cards**: a few hundred ribbons laid on a head in layers, each painted with many strands by a texture. HairKit makes every piece of that:

- **Strands** (`HairStrandKind`, `HairStrands`): the texture a card shows, painted from a few numbers (how many strands, how thick, straight, wavy, curly, coily, clumped, a braid, brows, lashes, stubble) and baked in the editor into an atlas and its flow. `presets/` has 13 kinds and 5 atlases.
- **Cards**: `HairCardMesh` makes one in Godot (flat, folded, a tube, crossed; bent, twisted, curled); the kit's Blender script (`blender/hair_cards.py`) lays a whole head of them on any character (lank, a bob, bangs, a ponytail, an afro, a braid, brows and lashes) with the bones that swing them, and exports a `.glb`.
- **Shaders** that need no sorting, in every renderer and on the web: `hair_cards` (Kajiya-Kay, as games light hair), `hair_physical` (real hair: colour from melanin, light from Marschner's three lobes), `hair_toon` (cel shade, an angel ring, a rim) with its outline, soft-edged versions for brows and lashes, and `hair_fur_shell`. Their pieces are in `hair.gdshaderinc` for your own shaders. `presets/materials/` has 26 looks and the toon outline.
- **Locks** (`HairLocks3D`): hair that swings on Godot's spring bones. It finds every lock in the skeleton by name, gives each one its own numbers, keeps them out of the head and the shoulders, and blows wind with gusts through them.
- **Fur** (`HairShells3D`): short hair standing up from any mesh with UVs, skinned or not: a pelt, stubble, velvet, a rug.

2D is not covered: it is for 3D characters. No autoload, no network.

## What Godot does and what the kit adds

| | Godot 4.8 | HairKit |
|---|---|---|
| `StandardMaterial3D`, Alpha Scissor or Alpha Hash, Anisotropy | A card shows your own texture: a hard or noisy edge, thin strands fading away with distance (4.8 can keep their cover when it imports the texture), one stretched highlight | Strands painted for you; an edge that stays still with no TAA and turns soft with it; cover kept far away; two sheens along the strands, or real hair's three lobes; colour from melanin |
| Alpha Blend | Cards sorted by mesh, not by card: a head of hair blinks in and out | Dithered or cut edges, solid to the depth buffer and the shadows; a soft edge only for the few cards up close (brows, lashes, a fringe) |
| `SpringBoneSimulator3D` | Swings the chains you set up by hand, one setting each, all alike | Finds every lock by its bone names, one setting each from a few numbers, each lock a little different, wind with gusts, `shake()` |
| Hair in a modelling app | Lay hundreds of cards by hand, weight them, paint their texture | A script that lays them on any head, with the bones; textures baked in Godot |
| — | No fur | `HairShells3D`: shells over any mesh with UVs, skinned with it, one draw call |
| — | No toon hair | `hair_toon` + its outline |

## Install

```bash
./install.sh --addon /path/to/godot-project hair_kit
```

Enable the **HairKit** plugin: selecting a HairLocks3D finds its locks again (its inspector leaves out the settings it makes) and selecting a HairShells3D makes its copies again. The resources, the nodes and their buttons (**Bake**, **Shake**, **Find locks**) work without it. The Blender script is `addons/hair_kit/blender/hair_cards.py` (Blender 4.2 or later); Godot ignores it.

## In 3 steps

1. **Cards on a head.** Run the Blender script on your character (see [The Blender script](#the-blender-script)): it adds the meshes `Hair`, `Brows`, `Lashes` (and `Braid`) and the bones `Hair00.0`, `Hair00.1`… and exports a `.glb`. Or lay your own cards from any app (see [Cards](#cards)), or a few `HairCardMesh` in Godot.
2. **A material.** Open the imported scene (Editable Children, or a scene inherited from it) and drag one of `presets/materials/` onto the `Hair` mesh's **Material Override**: `cards_*`, `physical_*` or `toon_*`. The brows and the lashes take a soft one (`cards_soft_face`, `physical_soft_face`, `toon_face`). To tune it, make it your own first (its menu: **Make Unique**, then **Save As** a `.tres` of your game): a preset is shared by every mesh that shows it.
3. **Make it move.** Add a `HairLocks3D` under the `Skeleton3D`: it finds the locks (`prefix` is `Hair`). Add `SpringBoneCollisionSphere3D` or `Capsule3D` nodes under it for the head, the neck and the shoulders, each with its `bone`. Run: the hair swings as the head moves.

Fur: add a `HairShells3D` under any `MeshInstance3D` and pick a `fur_*` material.

```
Character (the .glb, Editable Children)
└── Rig
    └── Skeleton3D
        ├── Body
        ├── Hair            # Material Override: presets/materials/physical_brown.tres
        ├── Brows, Lashes   # Material Override: presets/materials/physical_soft_face.tres
        └── HairLocks3D     # prefix = "Hair"
            ├── Head (SpringBoneCollisionSphere3D, bone = Head)
            └── Neck (SpringBoneCollisionCapsule3D, bone = Neck)
```

```gdscript
@onready var _locks: HairLocks3D = %HairLocks3D
@onready var _hair: MeshInstance3D = %Hair


func _on_hit(strength: float) -> void:
	_locks.shake(strength)


func _on_wind_changed(wind: Vector3) -> void:
	_locks.wind = wind


# Dye the hair (a physical material): the same melanin, another colour on top.
func dye(color: Color) -> void:
	(_hair.material_override as ShaderMaterial).set_shader_parameter(&"dye", color)
```

## Minimal example

`examples/minimal/minimal.tscn` (the lab's main scene, F5): a chibi with long hair, brows and lashes, all laid by the Blender script (`chibi.glb`), its locks kept out of the head, the neck, the arms and the body. It looks around by itself; 1 to 5 change its look (cards, physical brown, blonde, salt and pepper, toon); a click shakes the hair, W blows wind, T stops the looking around. `minimal.gd` only turns the light, moves the head and reads the keys.

## Gallery

`examples/gallery/gallery.tscn`: seven stops, ← and → (or 1 to 7) go from one to the next, a click shakes, W blows wind.

1. A bob with bangs, `cards_black`.
2. A ponytail, `physical_ginger`, swinging off its tie.
3. An afro, `physical_coily`, stiff (no locks).
4. A braid, `physical_braid`, on a tube of cards along a curve.
5. Toon hair, `toon_cards`, on toon skin.
6. Fur: a teddy (`HairShells3D` on the chibi's skinned body), long fur, stubble and velvet on balls.
7. `HairCardMesh`: flat, folded, a tube, crossed and curled, and a toon spike with its outline.

The heads are the same chibi made ready for the script by `hairkit_lab/tools/chibi_prep.py`; `hairkit_lab/tools/make_examples.sh` builds every `.glb` (the same seed gives the same files). The examples are about 5 MB of models: once your game has its own hair, delete `addons/hair_kit/examples/` from it (nothing else in the kit uses them; its tests skip theirs).

## Cards

A card is a strip of quads, its root at the scalp and its tip free. What the kit's shaders read from it (the Blender script and `HairCardMesh` write all of it; cards from any other app need the same):

- **UV**: across the card, u inside one column of the atlas (the kit's atlases have 4: column c runs from c/4 to (c+1)/4); down it, v from the root (0) to the tip (1).
- **Tangents** across the card (Godot makes them on import when the mesh has UVs and normals).
- **Vertex colour** (optional, white when there is none): R a random value per card (its shade and sheen stray), G how far out its layer is (0 next to the scalp, darker; 1 on top).
- **Faces both ways**: the shaders draw both sides (`cull_disabled`).

### The Blender script

```bash
blender -b their.blend -P addons/hair_kit/blender/hair_cards.py -- --head Head --armature Rig --style lank,brows,lashes --out hair.glb
```

What it needs from the `.blend`: the character in metres, Z up, its face looking toward -Y (Blender's front view); a head mesh (`--head`, the whole body is fine) with a vertex group `Scalp` (hair grows where its weight is over 0.5) and an armature (`--armature`) with a head bone (`--head-bone`, default `Head`). It lays the cards in three layers from the scalp out, keeps them out of the head (and of `--colliders`, and above `--floor`), weights them to the head and to chains of bones it adds (`Hair%02d.%d`: 24 locks round the back and sides for lank and a bob, 6 on a ponytail, one along a braid, none on an afro), and exports the rig, its meshes and the hair. A second run replaces what it made and touches nothing else. Each run prints the cards, triangles, locks, bones and size of what it made. The `.glb` has no animations and no shape keys: to keep yours, run it with `--save` and export the saved `.blend` your own way (the hair and its bones are in it).

| Option | What it does |
|---|---|
| `--style` | `lank`, `bob`, `bangs`, `ponytail`, `afro`, `braid`, `brows`, `lashes`, comma separated (`bob,bangs,brows,lashes`) |
| `--length M` | lank and afro: the longest card; a bob: where it is cut; a ponytail: its tail below the tie. Default: each style's own for the size of the head |
| `--cards N`, `--locks N`, `--lock-bones N` | More or fewer cards (a scale), locks and bones in each |
| `--curve OBJ` | The braid's path (a curve or a chain of edges); its end nearer the head is the top |
| `--brows-curve OBJ`, `--lashes-curve OBJ` | Brows and lashes along curves (a spline each) instead of the groups `Brows` and `Lashes` |
| `--folded` | Cards folded down their middle (fuller from the side) |
| `--colliders A,B`, `--floor Z` | More meshes the hair rests on (shoulders, a collar), a floor |
| `--seed N` | The same seed, the same file |
| `--out FILE.glb`, `--save` | Export; save the `.blend` |
| `--demo` | A plain bust to try it on, with everything the script reads |

Sizes scale with the head (the `Scalp` group's size against a 10 cm skull). From Blender's Text Editor, Run Script uses the `CONFIG` at the top of the file. `hairkit_lab/tools/chibi_prep.py` makes a bare mesh ready for it (a rig, the `Scalp` group from a hairline, eyes, the brows' and lashes' curves, a braid's path): a starting point for your own character.

### `HairCardMesh`

A card made in Godot, as a `PrimitiveMesh`: on a `MeshInstance3D` it shows at once in the editor. `shape` (FLAT, FOLDED, TUBE, CROSS), `length_m`, `width_m`, `taper`, `segments`; how it lies (`bend_deg`, `twist_deg`, `curl_turns`, `curl_radius_m`); which atlas column (`atlas_columns`, `atlas_cell`); `card_seed` and `layer` for its vertex colour. For a strand of toon hair, a few cards on a prop (a tail, a plume, a tassel), or to try a material.

## Strands

A `HairStrands` resource is an atlas of columns side by side, each painted from a `HairStrandKind`. **Bake** in its inspector paints it and writes two PNGs next to it:

- **strands**: R how much strand covers the pixel, G which strand (a random value for its shade and sheen), B how far in front it is: the channels of most engines' hair cards;
- **flow**: which way the strands run (R across, G down, 0.5 none; B how much strand), so a sheen follows a wave, a curl or a braid.

A kind's numbers are in pixels of a column 128 wide and 1024 tall, scaled to the atlas's size: `count`, `width_px`, `taper`, `shortest`, `longest`, `start_spread` (0: every strand from the root; 1: anywhere down the card, for brows and stubble), `spread`; how they lie: `lean_deg`, `bend`, `clumps`, `clump_pull`, `wave`/`waves`, `curl`/`curls`, `frizz`, `braid_crossings`. The same `rng_seed`, the same atlas.

| Atlas (`presets/strands/`) | Columns |
|---|---|
| `straight`, `wavy`, `curly` | dense, medium, clumped, flyaway (the Blender script lays the inner layer dense, the outer clumped and flyaway) |
| `braid` | braid, tight braid, tail, wisps |
| `face` | brow, lash, stubble, fuzz |

`presets/kinds/`: straight, straight_sparse, wavy, wavy_sparse, curly, coily, clumped, flyaway, braid, brow, lash, stubble, fuzz. `HairStrandPainter` is the core that paints one column, as plain data.

## Shaders

| Shader | Looks | Edge |
|---|---|---|
| `hair_cards` | Kajiya-Kay: two sheens along the strands (a white one and a tinted one shifted down), a soft wrap, a glow from behind; colour from root to tip | Dither or cut |
| `hair_cards_soft` | The same | Soft, blended |
| `hair_physical` | Real hair: colour from `melanin` and `redness` (plus `dye`, `grey` strands, `tip_lighten`), light from Marschner's three lobes (a white sheen, a coloured glow through the hair, a coloured second sheen) | Dither or cut |
| `hair_physical_soft` | The same | Soft, blended |
| `hair_toon` | A lit and a shade colour with a hard line, an angel ring that rides round with the light, a rim; for a solid hair mesh (no `strands`; with UVs and tangents the ring runs down its UVs, without them down the world) or cards | Cut |
| `hair_toon_outline` | The toon hair's outline, in pixels at any distance: the toon material's Next Pass | — |
| `hair_fur_shell` | Fur: strands grown in the shader through `HairShells3D`'s copies, Kajiya-Kay along them, combed and swaying | Cut |

The card shaders share (`hair_card_surface.gdshaderinc`): `strands` and `flow` (an atlas and its flow), `density` (fuller hair), `keep_far` (cover kept far away), `strand_shade`, `occlusion` (darker next to the scalp), `root_fade` (each strand starts its own way down the card, so a hairline is soft rather than the cards' square ends; 0 for brows and lashes), `edge` (Dither Moving, Dither Still, Cut), `cut`, and each card's own flutter (`flutter_m`, `flutter_hz`).

| Material preset | |
|---|---|
| `cards_black`, `cards_brown`, `cards_blonde`, `cards_ginger`, `cards_grey` | Kajiya-Kay |
| `physical_black`, `physical_brown`, `physical_blonde`, `physical_ginger`, `physical_auburn`, `physical_platinum`, `physical_salt_pepper`, `physical_dyed_teal`, `physical_coily`, `physical_braid` | Physical |
| `toon_black`, `toon_blonde`, `toon_violet` (solid mesh, with outline), `toon_cards` | Toon |
| `toon_outline` | The outline the solid toon looks share (their Next Pass); for your own, a copy as your copy's Next Pass |
| `cards_soft_face`, `physical_soft_face`, `toon_face` | Brows and lashes (the face atlas) |
| `fur_short`, `fur_long`, `fur_stubble`, `fur_velvet` | Fur shells |

**Your own shader.** `#include "res://addons/hair_kit/shaders/hair.gdshaderinc"` in a spatial shader gives: `hair_cutoff()` (the edge, for `ALPHA_SCISSOR_THRESHOLD`), `hair_keep_cover()`, `hair_along()` (a strand's direction from a flow), `hair_sheen()` (Kajiya-Kay), `hair_marschner()`, `hair_melanin_color()`, `hair_wrap()`, `hair_flutter()`. Or include `hair_cards_body.gdshaderinc` / `hair_physical_body.gdshaderinc` after your own `shader_type` and `render_mode` lines.

## Locks (`HairLocks3D`)

A `SpringBoneSimulator3D` that sets itself up. A lock starts at a bone whose name begins with `prefix` while its parent's does not, and runs down the child that also does (`Hair07.0`, `Hair07.1`… from the script; `hair_L_01`, `hair_L_02`… from another app). It finds them when it enters the tree (again under another skeleton), when `prefix` changes and with **Find locks**; `found` says what it found. Each lock gets one setting: stiff at the root and `loose_tip` of it at the tip, `drag`, `gravity`, `thickness_m` against the collisions under it, its stiffness, drag and gravity strayed by up to `variation` (drawn once from its `rng`: tuning never draws again). The settings are made again each time it enters the tree and are not edited by hand: the editor saves none (it clears them around a save) and the plugin keeps them out of the inspector. `wind` (in the world, m/s) blows with gusts (`gust`, `gust_hz`) through Godot's `external_force`, which it owns. `shake(strength)` tosses the locks, as a toss of the head would.

## Fur (`HairShells3D`)

A `MeshInstance3D` under another with UVs (it warns without them): it draws its parent's mesh `shells` times, each copy a little further out, skinned as its parent is, in one draw call. The fur material grows the strands through them: `length_m`, `density` (strands across one UV unit), `thickness`, `taper`, `length_variation`, a `mask` (R where it grows, G how long), `comb` (which way it lies, in the world), `sway_m`/`sway_hz`, colours, sheen and `pattern` (a texture multiplied over the colour: spots, stripes). Give the parent's own material the fur's root colour: it is the skin between the strands. With none picked it shows a copy of `fur_short`, its own: tune it there and **Save As** a `.tres` to reuse it. The copies are made from the parent's mesh when it loads (not saved) and again when its mesh changes (also edited in place), or its skin or skeleton; blend shapes are not copied. They cast no shadow (the parent does), and their bounds grow with the fur's length, comb and sway.

## API

### `HairStrandKind` (Resource)

`count`, `width_px`, `taper`, `shortest`, `longest`, `start_spread`, `spread`, `lean_deg`, `bend`, `clumps`, `clump_pull`, `wave`, `waves`, `curl`, `curls`, `frizz`, `braid_crossings`; `spread_along() -> bool` (strands anywhere down the card), `turns() -> bool` (curls or a braid: the sheen needs the flow).

### `HairStrands` (Resource)

| | |
|---|---|
| `columns: Array[HairStrandKind]` | The atlas's columns, left to right |
| `column_width`, `height` | Pixels (128, 1024) |
| `rng_seed: int` | The same seed, the same atlas (0: a seed of its own at each bake) |
| `strands_texture`, `flow_texture` | Written by Bake: a material's `strands` and `flow` |
| `column_rect(index) -> Rect2` | The UV rect of a column |
| `paint(rng = null) -> Dictionary` | `{"strands": Image, "flow": Image}`, without writing |
| `bake(rng = null) -> Error` | Paints, writes `<name>.png` and `<name>_flow.png` next to the resource and loads them (the resource has to be saved first). **Bake** in the inspector |

### `HairCardMesh` (PrimitiveMesh)

`shape` (`Shape.FLAT`, `FOLDED`, `TUBE`, `CROSS`), `length_m`, `width_m`, `taper`, `segments`, `sides`, `fold_deg`, `bend_deg`, `twist_deg`, `curl_turns`, `curl_radius_m`, `atlas_columns`, `atlas_cell`, `card_seed`, `layer`; `cell_rect() -> Rect2`, `card_value() -> float`.

### `HairLocks3D` (SpringBoneSimulator3D)

| | |
|---|---|
| `prefix: String` | The start of the locks' bone names (default `Hair`) |
| `stiffness`, `loose_tip`, `drag`, `gravity`, `thickness_m` | How the locks move (stiffness at the root, the share left at the tip) and how thick they are against the collisions |
| `variation: float` | How far each lock strays from those numbers (0.4: up to 40 % more or less) |
| `tip_direction`, `tip_length_m` | Which way a lock's last bone points (From Parent fits any rig) and how far its tip reaches past it |
| `wind: Vector3`, `gust`, `gust_hz` | The wind in the world (m/s) and its gusts |
| `rng_seed: int`, `rng: RandomNumberGenerator` | Its own randomness from `rng_seed` (0: a seed of its own each run), or the game's in `rng` (`rng_seed` then leaves it alone) |
| `locks: HairLockSet` | The core: the locks found (`chains`, `names`, `count()`) |
| `found: String` | What it found (read only, in the inspector) |
| `find_locks()` | Finds them again (**Find locks**) |
| `shake(strength = 1.0)` | Tosses the locks (**Shake**, also in the editor) |
| `describe() -> String` | The locks and their bones, a line each |

### `HairShells3D` (MeshInstance3D)

`shells: int` (2 to 64, default 16); `rebuild()`; `static shell_mesh(source, count) -> ArrayMesh` (the copies, each one's UV2.x how far out it is). With no Material Override it shows a copy of `fur_short`, its own to tune. It casts no shadow.

### `HairLockSet` (RefCounted)

`find(names, parents, prefix, rng) -> int`, `find_in(skeleton, prefix, rng) -> int`, `count()`, `chains`, `names`, `number(lock, Stray, base, variation) -> float` (`Stray.STIFFNESS`, `DRAG`, `GRAVITY`). With no rng every lock is alike.

### `HairStrandPainter` (RefCounted)

`paint(kind, rng, column_width, column_height)`, `strands_image() -> Image`, `flow_image() -> Image`, `covered_share() -> float`; `coverage`, `strand`, `depth`, `flow` (the column, as arrays).

## You want → you write

| You want | You write |
|---|---|
| Hair on your character | The Blender script, then a `presets/materials/` look on `Hair` and a `HairLocks3D` |
| Hair from another app | Cards with the UVs, tangents and colours of [Cards](#cards); bones named `Hair…` (or any prefix) |
| Any real hair colour | `physical_*`: `melanin` (0 white to 0.8 black) and `redness` (0 ash to 1 ginger) |
| Dyed hair, grey hairs, sun-bleached tips | `dye`, `grey`, `tip_lighten` |
| Wet or oiled hair | `roughness` lower (physical), sharper sheens (cards) |
| Anime hair | `toon_*` (a solid mesh, outline as Next Pass) or `toon_cards` |
| Brows and lashes | `--style brows,lashes` and a `*_soft_face` / `toon_face` material |
| Curly, coily, a braid | `presets/strands/curly.tres` or `braid.tres`, or a `HairStrandKind` with `curls` or `braid_crossings` |
| Your own strands | A `HairStrands` with your kinds, **Bake**, its textures in the material |
| Fur, stubble, velvet | `HairShells3D` under the mesh, `fur_*` |
| Fur only on some parts | The fur's `mask` (R: where; G: how long) |
| Hair that blows | `locks.wind = Vector3(...)` |
| Hair that reacts to a hit or a jump | `locks.shake(strength)` |
| Stiffer or looser hair | `stiffness`, `loose_tip`, `gravity` |
| The same locks every run | `rng_seed`, or the match's `rng` |
| A few cards in Godot | `HairCardMesh` in a `MeshInstance3D` |

## Tips

- **The edge.** `Dither Still` (the default) stays put with no TAA: grainy up close, never flickers. With TAA or FSR 2 on, pick `Dither Moving`: the moving dither becomes soft translucency. `Cut` is a clean, hard edge (toon, far away, the cheapest).
- **The glow from behind** (`backlight_glow`, `backlit`) is light coming through the hair toward a light behind it: that light needs shadows on, or it lights the whole head instead of its edges. A rim `DirectionalLight3D` with shadows behind the character does it. With `hair_cards` its colour is `backlight_color`: give a look of your own its hair's colour, lighter, and dark hair a dim one (dark hair lets little light through); `hair_physical` takes it from `melanin`.
- **A hairline that shows steps** (hair slicked back, a short cut): the cards' square root ends. `root_fade` (0.08 by default) starts each strand a little further down its card; raise it for a softer hairline, lower it if the scalp shows through at the roots.
- **Brows, lashes, a fringe** close to the skin look best with a soft material (`*_soft_face`): blended edges, sorted per mesh. Keep them few and on a mesh of their own; the rest of the hair dithered.
- **A strand's lean** (`lean_deg`) is measured on the column's 128 × 1024 pixels: on a card short for its width (a brow's) a lean shows two or three times steeper.
- **Colours** in the shaders are sRGB, as in the inspector: dark roots get darker still in the light's maths. If fur or hair reads black, lighten `root_color` before raising the light.
- **Cost.** A card is cheap; overdraw is the cost: count the layers on screen, not the cards. Fewer `shells` and less `density` far away; `--cards 0.6` for a crowd.
- **Thin hair far away** thins out as the texture's mipmaps average it: `keep_far` keeps its cover; `density` fills it.
- **Locks and animation.** `HairLocks3D` is a skeleton modifier: each frame it swings the locks from the pose the animation left.

## Tests

```bash
godot --headless --path hairkit_lab --import
godot --headless --path hairkit_lab --script res://addons/hair_kit/tests/hair_test_runner.gd
```

`HAIRKIT TESTS PASS (61)`. In the real editor: `godot --headless --editor --path hairkit_lab -- --hairkit-editor-check` (`HAIRKIT EDITOR CHECK PASS (65)`). With a window: `godot --path hairkit_lab --script res://probe/look.gd -- <folder>` looks at the minimal example's five looks, a shake and every gallery stop, and saves them (`HAIR PROBE PASS`).
