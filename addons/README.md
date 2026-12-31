# Addons (Godot)

Reusable pieces of the framework. Copy them to `res://addons/<name>/` in **each** game. Zero match rules, product copy, or scenes.

| Addon | Role |
|-------|------|
| `mp_kit` | Multiplayer with nodes and no hand-written RPCs: the game in one `.tres` (`MpGame`), the world in one node (`MpWorld`), `MpActor` / `MpInput` / `MpState`, prediction and lag compensation; solo, LAN, dedicated, online rooms with one dedicated per match, private match, web and relay; the *Setup game* wizard. No gameplay |
| `fsm_kit` | `FsmMachine` + `FsmState` (no autoload) |
| `plat_kit` | 2D motor: coyote, jump buffer, apex, corner, lift (no levels) |
| `rts_kit` | RTS command layer, 2D and 3D: units, selection and groups, orders in formations, command input (optional command panel / radial menu), RTS cameras with touch. No network, no movement or combat |
| `prop_kit` | Props, 2D and 3D: scatter over any ground (clusters, keep-outs, masks, variants), batch drawing (3D), the navmesh in zones with props as cheap obstructions and partial re-bakes on worker threads. No network, no prop behavior |
| `grass_kit` | Grass, 3D: blades drawn on the GPU around the camera in cells that move with it, painted by hand with brushes in the 3D view, a ground read from the colliders (heights, normals, slope), clearings, trampling, stains on the blades and the ground (blood, paint, oil, snow, mud), a look that changes in play, and its wind for the rest of the world: trees and plants that sway (`GrassSway`, sway shaders) and wind particles. No network, no game rules |
| `perception_kit` | Perception, 2D and 3D: a view cone with a farther lose radius, near awareness, walls that hide, noises, any sense of the game's own, a memory that forgets, sides as physics layers, handles to drag the view in the editor. No network, no states or combat |
| `spill_kit` | What a body spills, 3D: blood, ichor, oil, slime, ink. Every hit sprays drops and leaves marks on the floor that stay; a death grows a puddle that follows the slope. Each substance is a type with the kit's wet look, PBR textures of its own (albedo, normal, ORM) or the game's shader. Rules as values, one synced property for the network, Compatibility and WebGL 2, nothing drawn on a dedicated server. No HP, damage or network |
| `grid_kit` | Boards of hexagons or squares with the same API: `CellGrid` (`HexGrid` and `SquareGrid`; plain data: values per cell, neighbors, distance, range, paths, flood, `to_dict`), the map as a `GridLayout` (a `.tres`) and nodes to show it and pick cells in 3D (`GridBoard`, `GridView3D`, `GridCursor`), fog of war per player (`CellFog` and `GridFog`: hidden, explored, visible), with a brush in the editor's 3D view. No game rules, no network |
| `turn_kit` | Turns, rounds and cycles: `TurnCycle` (plain data: actions per turn, rounds, cycles and an end you set, inactive seats and, optional, a first player that rotates, phases inside the turn, time per turn and initiative, `to_dict`) and a clock with one child per player (`TurnClock`, `TurnSeat`). No game rules, no network |
| `wallet_kit` | Resources and coins: `Purse` (plain data: amounts by key, limits that report what is lost, all-or-nothing payments, substitutes with a rate that cover what is missing (`WalletSubstitute`), `payment_for` to show the cost, `to_dict`) and the `Wallet` node. No prices or UI, no network |
| `command_kit` | Validated moves with a history: each move is a function of your game (`do_<name>(seat, args…)`, with `can_<name>` giving the rejection reason and an optional `undo_<name>`); `CommandLog` (plain data: runs only valid ones, keeps `{name, seat, args}`, undoes the last one, replays a history) and the `GameCommands` node. No game rules, no randomness, no network |
| `unlock_kit` | Unlock trees: `UnlockGraph` (plain data: what can be unlocked now, requirements that are all needed (`requires`) or of which one is enough (`requires_any`), a cost the kit never charges: `buy(id, pay)` takes the function that charges; `why_not`, `lock` to undo, `to_dict`), the `UnlockTree` node built from `UnlockEntry` children (one inside another requires it; `new_graph()` gives one graph per player) and an `UnlockTreeView` that draws the tree, in the editor too and with a scene of your own per entry. No effects, no network |
| `stat_kit` | Stats with bonuses: `StatSheet` (plain data: one base per stat and `StatModifier`s that add, add percentages, multiply or fix, in ADD → PERCENT → MUL → SET order; limits per stat; the source is given when adding and `remove_source` takes away everything of one; `stat_changed` only on a real change, `to_dict`) and the `StatBlock` node, which shows the final values in the inspector. No items, inventory, buff durations or UI, no network |
| `deck_kit` | Cards: `CardStack` (plain data: a pile in order with index 0 on top, copies by index, drawing, moving between piles, shuffling with your `RandomNumberGenerator`, refilling from the discard, `to_dict`), the `CardData` resource, the `CardPile` and `Deck` nodes (with `rng_seed` or the match's rng) and a `HandView` that shows a hand in a fan, drawn or with a scene per card, in the editor too. No card rules, costs or turns, no network |
| `dice_kit` | Dice: `DieData` (faces with a value, tags and an icon; d4 to d20 ready) and `DiceRoll` (plain data: `sum()`, `count(tag)`, the highest or lowest, rerolling some, mixed dice, `to_dict`), `DiceNotation` (`2d6+1` as text and back), rolled with your `RandomNumberGenerator` (same seed, same rolls), the `DiceRoller` node (a Roll button in the inspector, extra dice) and `DiceTray3D` (the dice tumble and land in 3D, with your mesh). No game rules, no physics, no network |
| `gesture_kit` | Touch gestures Godot does not have: a tap with one, two or three fingers, double tap, long press, swipe, drag with the velocity on release, two-finger pinch and twist. A `GestureArea` (Control) that reports with signals and presses Input Map actions from the inspector, and a plain-data `GestureReader`. The mouse is a finger (Alt + drag is two). No stick or buttons (Godot has them), no camera or rules |
| `warmup_kit` | A loading screen that warms shaders: a `Warmup` draws once, behind the screen and in front of the camera, what the level shows later (effects, bullets, enemies, materials), as copies with no game code, so nothing hitches the first time it appears; `scan` finds it in the exports. A `WarmupScreen` covers a scene change and loads it on a thread. No network, no rules |
| `jiggle_kit` | Soft parts that jiggle: a `Jiggle3D` bends a hat, ears, a tail, a belly or a jelly on the GPU with a small lattice of springs, so they sway, lag and settle as the body moves; held on one side, kept out of a head with `JiggleSphere3D`, numbers in a `JiggleProfile` with presets, a Wobble button in the editor. No physics bodies, no network, no rules |
| `post_kit` | Post-process that also runs on the web: a `PostStack` draws soft far depth of field, a speed blur, glare, shockwave rings (`fire()`), god rays, depth-only ambient occlusion, contact shadows toward the sun and a vignette in three full-screen passes (the shade pass, the blur pass under the transparent things, the main pass over them), in Compatibility (WebGL 2), Forward+ and Mobile; presets low, medium and high, a look material with the numbers, shown in the 3D view, Compatibility's tonemapper undone so the colours do not shift. No camera shake, no network, no rules |
| `sky_kit` | Skies of any kind, made of layers: a `SkyComposer` writes one sky shader from a recipe (a physical atmosphere, gradients, panoramas, space, the sun, the moon with phases, stars, auroras, planets, 2D clouds in four styles, volumetric clouds, hills, haze, sun rays, lightning; 14 recipes), drifts the clouds and changes their shape, and follows the sun and the moon; a `SkyDayCycle` moves them through the day with a palette and sets the light, fog and exposure by the hour; `SkyWeather` (storms, lightning, the same on every machine), `SkyCloudShadows`, `SkyCloudPuffs3D` (mesh clouds), `SkyCloudPass` (volumetric clouds in front of the world) and `SkyCloudBuffer` (volumetric clouds marched a little each frame). Compatibility (WebGL 2), Forward+ and Mobile, shown in the editor. No rain particles, no network, no rules |
| `mist_kit` | Low mist over the ground that reacts: a `MistField3D` simulates a carpet of mist on the GPU (in banks the wind carries and that change shape, only where a painted `MistMap` lets it, in a window that follows the player over a big world) and Godot lights it like any material; a `MistStirrer3D` under a body opens a furrow that fills back in, heaps it aside and leaves eddies; effects are `MistPush` resources (presets: walk, sweep, gust, whirl, plume) played with `play()`. A mask brush in the 3D view. Compatibility (WebGL 2), Forward+ and Mobile. No collision, no network, no rules |
| `roto_kit` | Rotoscoped motion: a `Rotoscope` moves AnimationPlayers and AnimationTrees, a Skeleton3D's modifiers, held visuals and a root-motion body in steps, a few poses a second, while the rest runs smooth and every animation keeps its speed. The beat is a `RotoBeat` (fps, holds by chance or by a pattern, jitter; presets on ones, on twos, on threes, hand drawn, stop motion); `RotoClock` is the plain-data core for anything else. A strip of the poses and a preview in the editor. 2D and 3D. No network, no rules |
| `hair_kit` | Hair and fur: `HairStrandKind` and `HairStrands` paint strand textures from a few numbers and bake them in the editor (presets: 13 kinds, 5 atlases); `HairCardMesh` makes a card in Godot and `blender/hair_cards.py` lays a head of cards on any character with the bones that swing them; card shaders with no sorting (`hair_cards` Kajiya-Kay, `hair_physical` from melanin, `hair_toon` with its outline, soft-edged ones for brows and lashes) and their functions for your own; `HairShells3D` grows fur from any mesh with UVs; `HairLocks3D` swings the locks on spring bones with wind. 26 material presets and the toon outline. No network, no rules |
| `filter_kit` | Screen styles for 2D and 3D games: a `ScreenFilter` draws the finished picture again on a canvas layer of its own, under the HUD, with a `FilterStyle` (a palette of up to 64 colours picked in OKLab, as a dithered ramp or in rows by zone; big pixels of whole screen pixels; ordered dithering; an outline; a grade; a blur band; bloom; tube-TV lines; film grain; a vignette), the air warped around something, a round scope and the whole picture adrift or seen double, every stage off at 0, mixed with the picture by `amount`; 22 styles, `overrides` over every style, Load palette from a Lospec PNG, `.hex` or `.gpl`, shown in the 2D and 3D views, in Compatibility (WebGL 2), Forward+ and Mobile. No autoload, no network, no rules |
| `graph_kit` | Points joined by links: a `LinkGraph` (links both ways or one way, that open and close without cutting anybody off, paths with your own cost, saving), an organic map or a grid from one call and the match's rng, your scene on each point and each link (`LinkGraph2D`, `LinkGraph3D`), curved trails that never touch (`LinkCurves`) and the map (`LinkGraphMap`). No network, no game rules |
| `ground_kit` | A 3D ground that gives way: up to four layers (mud, snow, sand, your own) with lumps that move the mesh, puddles and wetness, footprints that sink it (`GroundSteps3D`, `press`), the terrain from two images and a contact shade it takes as an image. Forward+ (Mobile too; not Compatibility). No network, no game rules |
| `impostor_kit` | Photos in place of distant models: `ImpostorSet` takes them by itself from every angle, `Impostor3D` swaps a model at a distance and `make_field()` draws thousands, with light, shadows and a gradual change. Forward+ only. No network, no game rules |
| `stroke_kit` | Slashes, claws, trails and shapes with effects: `Stroke3D` and `Stroke2D` draw a line (with handles, between two places or behind something that moves) in a `StrokeStyle` (shape, fill, edge, air that bends, wave, beat); eight styles and a preview in the editor. Works on the web. No network, no game rules |
| `fire_kit` | Fire: `Flames3D` and `Flames2D` burn a line, a ring, a drawing or the bodies they hang from, whole or as far as `lit` says, in a `FlameStyle` (flames, colours, ember, halo); wind, flames that stay behind, six styles and a preview in the editor. Works on the web. No network, no game rules |
| `tree_kit` | Makes trees and bushes that pass for a photo: `TreeRecipe` runs in Blender the program that takes branches out of a scan (`TreeScan`) and grows each `TreeSpecies` into a `.glb` with its solid trunk and its materials; shaders for leaves and bark with wind and night; looks for what gives them away. The same program works out of Godot. No network, no game rules |
| `bot_kit` | Bots that play your character like a person, 3D: they press a player's keys (an `Input` of their own), see the nearest enemy with no wall in between, aim with a person's limits, pick the weapon by distance, walk the navmesh to goals and get out of where they are stuck; your own behaviours as child nodes, difficulty presets; `BotBrain` picks by score with no body (turns, cards, strategy). No network, no weapons or health |

Every addon ships a **minimal example** (`examples/minimal_2d/` or `examples/minimal_3d/`: the smallest integration that works, F6) and, in its README, that code explained with **tips and recommendations**. The table with all of them is in the [repo README](../README.md#each-kits-examples).

**AgentKit** does not live here: [godot-studio-playtest](https://github.com/Joelnicolass/godot-studio-playtest). `./install.sh --addon … agent_kit` fetches it from that repo's `main` branch (AgentKit 0.1.6, with the `determinism` module; another branch with `GODOT_STUDIO_PLAYTEST_REF`). `example/addons/agent_kit/` here is a reference copy.

New addons belong here when a second game (or a second feature) needs them. No per-title forks.

Install into a project:

```bash
./install.sh --addon /path/to/godot-project
./install.sh --addon /path/to/godot-project agent_kit
./install.sh --addon /path/to/godot-project fsm_kit
./install.sh --addon /path/to/godot-project plat_kit
./install.sh --addon /path/to/godot-project rts_kit
./install.sh --addon /path/to/godot-project prop_kit
./install.sh --addon /path/to/godot-project grass_kit
./install.sh --addon /path/to/godot-project perception_kit
./install.sh --addon /path/to/godot-project spill_kit
./install.sh --addon /path/to/godot-project bot_kit
./install.sh --addon /path/to/godot-project grid_kit
./install.sh --addon /path/to/godot-project turn_kit
./install.sh --addon /path/to/godot-project wallet_kit
./install.sh --addon /path/to/godot-project command_kit
./install.sh --addon /path/to/godot-project unlock_kit
./install.sh --addon /path/to/godot-project stat_kit
./install.sh --addon /path/to/godot-project deck_kit
./install.sh --addon /path/to/godot-project dice_kit
./install.sh --addon /path/to/godot-project gesture_kit
./install.sh --addon /path/to/godot-project warmup_kit
./install.sh --addon /path/to/godot-project jiggle_kit
./install.sh --addon /path/to/godot-project post_kit
./install.sh --addon /path/to/godot-project sky_kit
./install.sh --addon /path/to/godot-project mist_kit
./install.sh --addon /path/to/godot-project roto_kit
./install.sh --addon /path/to/godot-project hair_kit
./install.sh --addon /path/to/godot-project filter_kit
./install.sh --addon /path/to/godot-project graph_kit
./install.sh --addon /path/to/godot-project ground_kit
./install.sh --addon /path/to/godot-project impostor_kit
./install.sh --addon /path/to/godot-project stroke_kit
./install.sh --addon /path/to/godot-project fire_kit
./install.sh --addon /path/to/godot-project tree_kit
```
