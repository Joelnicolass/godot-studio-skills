---
name: godot-kits
description: >-
  Before writing a system in a Godot game: which kit already does it (grass, sky, turns, bots…). Use
  also before a plan, an RFC or a file tree, 2D or 3D. It has the table of every kit (addon) with
  its skill, its command, where each one runs and its example; which to pick when two look alike;
  what has no kit; how to see the ones the game already has, and where to install one from. It
  installs nothing without the user's OK.
---

# Godot — which kit to use

**Before writing a system, look it up in this table.** If a row covers it, do not write it by hand: offer the kit, read its skill and add its folder to the file tree (`[+] addons/<kit>/`). The user decides; without their OK nothing is copied.

A kit is an addon that is copied into the game. None depends on another. The rules, the score and the movement stay in the game.

## 1. Look at the ones the game already has

```bash
grep -H '^version=' addons/*/plugin.cfg
```

If there are none, go on to the table.

- **The one you need is there:** use it. The `README.md` and the `CHANGELOG.md` in that folder win: the skill describes the latest version, and the game's may be older.
- **It is an old version:** do not update it on your own. Say what the new one brings and ask.
- **Edit nothing inside `addons/`:** it is lost on the next update.

## 2. The table

Unless a row says otherwise, they run in every renderer, the web included.

| If the game needs | Kit | Skill | Command | Where it runs | Start with |
|---|---|---|---|---|---|
| Multiplayer: LAN, online, rooms, a dedicated server | MpKit | [godot-mp-kit](../godot-mp-kit/SKILL.md) | `/new-mp-feature` | 2D and 3D; on the web, only with online rooms | `addons/mp_kit/examples/minimal_2d/` |
| States of a character or an enemy (Idle, Move, Hurt) | FsmKit | [godot-fsm](../godot-fsm/SKILL.md) | `/add-state-machine` | 2D and 3D | `addons/fsm_kit/examples/minimal_2d/` |
| Forgiving platformer jumps (coyote time, jump buffer) | PlatKit | [godot-platformer-2d](../godot-platformer-2d/SKILL.md) | `/add-platformer-2d` | 2D | `addons/plat_kit/examples/minimal_2d/` |
| Selecting units, giving them orders, formations, a strategy camera (RTS, MOBA) | RtsKit | [godot-rts-kit](../godot-rts-kit/SKILL.md) | `/add-rts-controls` | 2D and 3D | `addons/rts_kit/examples/minimal_2d/` |
| A forest, ready trees, rocks, foliage, and the navmesh they cut | PropKit | [godot-prop-kit](../godot-prop-kit/SKILL.md) | `/add-props` | 2D and 3D; the eight trees and the batches, 3D | `addons/prop_kit/examples/minimal_3d/` |
| Making trees and bushes of your own that pass for a photo; a forest that "looks like a game" | TreeKit | [godot-vegetation](../godot-vegetation/SKILL.md) | `/add-trees` | 3D; it takes Blender to make them | `addons/tree_kit/examples/minimal/` |
| Thousands of trees or houses up to the horizon; a game that is slow because of distant models | ImpostorKit | [godot-impostor-kit](../godot-impostor-kit/SKILL.md) | `/add-impostors` | 3D, **Forward+ only** | `addons/impostor_kit/examples/minimal/` |
| Grass, and a wind that sways trees and plants | GrassKit | [godot-grass-kit](../godot-grass-kit/SKILL.md) | `/add-grass` | 3D | `addons/grass_kit/examples/minimal_3d/` |
| Footprints that sink in mud, snow or sand; puddles, in the rain too | GroundKit | [godot-ground-kit](../godot-ground-kit/SKILL.md) | `/add-ground` | 3D, **Forward+ and Mobile, not the web** | `addons/ground_kit/examples/surfaces/` |
| Enemies or guards that see, hear and remember (stealth) | PerceptionKit | [godot-perception-kit](../godot-perception-kit/SKILL.md) | `/add-perception` | 2D and 3D | `addons/perception_kit/examples/minimal_3d/` |
| Bots that play like a person (shooter, arena) | BotKit | [godot-bot-kit](../godot-bot-kit/SKILL.md) | `/add-bots` | 3D | `addons/bot_kit/examples/minimal_3d/` |
| A turn-based or card rival that picks by score | BotKit (`BotBrain`) | [godot-bot-kit](../godot-bot-kit/SKILL.md) | `/add-bots` | 2D and 3D | `addons/bot_kit/examples/turn_based/` |
| Blood, stains on the floor and pools (or oil, slime, ink) | SpillKit | [godot-spill-kit](../godot-spill-kit/SKILL.md) | `/add-spill` | 3D | `addons/spill_kit/examples/minimal_3d/` |
| A board of cells, reach, paths, fog of war | GridKit | [godot-grid-kit](../godot-grid-kit/SKILL.md) | `/add-grid` | 3D; the data (`HexGrid`, `SquareGrid`, fog) serve in 2D | `addons/grid_kit/examples/minimal_3d/` |
| A maze, a node map, roads, connected rooms, a branching dialogue | GraphKit | [godot-graph-kit](../godot-graph-kit/SKILL.md) | `/add-graph` | 2D and 3D | `addons/graph_kit/examples/minimal/` |
| Turns, phases, rounds, initiative, a clock per turn | TurnKit | [godot-turn-kit](../godot-turn-kit/SKILL.md) | `/add-turns` | 2D and 3D | `addons/turn_kit/examples/minimal/` |
| Undo, replaying a match, turning down moves with a reason | CommandKit | [godot-command-kit](../godot-command-kit/SKILL.md) | `/add-commands` | 2D and 3D | `addons/command_kit/examples/minimal/` |
| Resources and currencies: costs, caps, substitutes | WalletKit | [godot-wallet-kit](../godot-wallet-kit/SKILL.md) | `/add-wallet` | 2D and 3D | `addons/wallet_kit/examples/minimal/` |
| A tree of technologies, talents, perks, permanent upgrades | UnlockKit | [godot-unlock-kit](../godot-unlock-kit/SKILL.md) | `/add-unlocks` | 2D and 3D | `addons/unlock_kit/examples/minimal/` |
| Stats with bonuses: gear, buffs, percentages | StatKit | [godot-stat-kit](../godot-stat-kit/SKILL.md) | `/add-stats` | 2D and 3D | `addons/stat_kit/examples/minimal/` |
| Cards: deck, hand, discard, shuffling | DeckKit | [godot-deck-kit](../godot-deck-kit/SKILL.md) | `/add-deck` | 2D and 3D; the hand is drawn in the interface | `addons/deck_kit/examples/minimal/` |
| Dice: rolling, adding up, counting symbols, advantage | DiceKit | [godot-dice-kit](../godot-dice-kit/SKILL.md) | `/add-dice` | 2D and 3D; the tray, 3D | `addons/dice_kit/examples/minimal/` |
| Finger gestures: swipe, double tap, pinch, hold | GestureKit | [godot-gesture-kit](../godot-gesture-kit/SKILL.md) | `/add-gestures` | 2D and 3D | `addons/gesture_kit/examples/minimal/` |
| The game hitches the first time something shows up; a loading screen | WarmupKit | [godot-warmup-kit](../godot-warmup-kit/SKILL.md) | `/add-warmup` | 2D and 3D | `addons/warmup_kit/examples/minimal/` |
| A sky, day and night, clouds, storms, lightning | SkyKit | [godot-sky-kit](../godot-sky-kit/SKILL.md) | `/add-sky` | 3D | `addons/sky_kit/examples/minimal/` |
| Low fog that opens when somebody walks; tall mist that hides in parts (Forward+) | MistKit | [godot-mist-kit](../godot-mist-kit/SKILL.md) | `/add-mist` | 3D | `addons/mist_kit/examples/minimal/` |
| Blurred background, god rays, explosion waves, occlusion, vignette | PostKit | [godot-post-kit](../godot-post-kit/SKILL.md) | `/add-post` | 3D | `addons/post_kit/examples/minimal/` |
| A look for the whole screen: pixelated, palette, CRT, Game Boy, sepia, film, body cam; heat haze or a portal that warps the picture; looking through a round spot (a scope, a spyglass); a daze, a dream, seeing double | FilterKit | [godot-filter-kit](../godot-filter-kit/SKILL.md) | `/add-filter` | 2D and 3D | `addons/filter_kit/examples/minimal/` |
| A slash, claws, a sword swing, a trail with an effect, a magic circle, a crack, a gust; something that tears the screen | StrokeKit | [godot-stroke-kit](../godot-stroke-kit/SKILL.md) | `/add-stroke` | 2D and 3D | `addons/stroke_kit/examples/minimal/` |
| Fire: a campfire, a torch, an enemy or an object in flames, a ring or a charge that burns, a title in flames | FireKit | [godot-fire-kit](../godot-fire-kit/SKILL.md) | `/add-fire` | 2D and 3D | `addons/fire_kit/examples/minimal/` |
| Hair, stubble, a braid or a ponytail, a furry animal | HairKit | [godot-hair-kit](../godot-hair-kit/SKILL.md) | `/add-hair` | 3D | `addons/hair_kit/examples/minimal/` |
| Soft parts that wobble: ears, a hat, a belly, a jelly | JiggleKit | [godot-jiggle-kit](../godot-jiggle-kit/SKILL.md) | `/add-jiggle` | 3D | `addons/jiggle_kit/examples/minimal/` |
| Stepped animation: stop motion, Spider-Verse style | RotoKit | [godot-roto-kit](../godot-roto-kit/SKILL.md) | `/add-rotoscope` | 2D and 3D | `addons/roto_kit/examples/minimal/` |

**Check the renderer** (`rendering/renderer/rendering_method`) before offering GroundKit or ImpostorKit: the web uses Compatibility, and they are not drawn there.

## 3. When two look alike

| Doubt | Which |
|---|---|
| A map: cells, or points joined? | Cells with distance, reach and fog: GridKit. Rooms, cities, trails or nodes, with no cells: GraphKit |
| A maze | GraphKit: `LinkGraph.grid()`, the match's `rng` in `graph.rng`, and `close_some()`. GridKit does not make mazes |
| Nodes with arrows | Bought once, with a cost: UnlockKit. Travelled, and opened or closed: GraphKit |
| A dialogue with branches | GraphKit holds the lines and the answers; the text box is the game's |
| An enemy with AI | A guard that sees or hears you: PerceptionKit. A rival that plays like a player: BotKit. What it does in each state: FsmKit |
| Something leaves a mark on the floor | It sinks (footprints, wheels): GroundKit. It colours a floor: SpillKit. It colours grass: GrassKit |
| The ground of a 3D level | Mud, snow or sand that give way: GroundKit. On the web, or a hard floor: an ordinary material (skill `godot-material-maker`) |
| Trees | Planting them, bumping into them, and eight ready: PropKit. **Making** your own, that pass for a photo: TreeKit. Making them sway, and the light of their crown: GrassKit. Thousands up to the horizon: ImpostorKit |
| The game is slow because of the models | Far away and in Forward+: ImpostorKit. At middle distance, or on the web: PropKit's levels and the skill `godot-meshoptimizer` |
| A tail | A ponytail, or made of hair: HairKit. An animal's, with no bones: JiggleKit |
| An effect over the whole screen | It uses the distance (background blur, occlusion, god rays): PostKit. Only the picture (palette, pixels, film), or the smear as the camera turns: FilterKit. The blur of running fast: PostKit. A warped picture: around something that stays (hot air, a portal) or all of it (a daze, a dream), FilterKit; a ring that grows (an explosion), PostKit; along a path (a slash), StrokeKit |
| A trail | Only colour, behind a bullet or a wheel: `TrailFx` of `godot-juicy`. With an edge, a drawing or air that bends: StrokeKit. Stains or footprints that stay: SpillKit or GroundKit |
| Something with fire | It burns for a while on a place, a body or a drawing: FireKit. A slash or a whip of fire, in one blow: StrokeKit. An explosion, smoke or sparks: particles (skill `godot-juicy`). The air that shimmers above: FilterKit |
| Fog | Low on the ground, and it opens, or tall and with silhouettes: MistKit. Of war, on a board: GridKit. The one on the horizon: the `Environment` |
| A ring that grows | Over the picture, touching nothing: PostKit. One that lifts the ground as it goes by: `show_wave` of GroundKit (the ground) and of GrassKit (the grass and the trees) |
| The game hitches | Only the first time something shows up: WarmupKit. All the time: the profiler, not a kit |

## 4. There is no kit

- **Camera shake, hit-stop, particles, plain trails, interface sounds:** skill `godot-juicy` (`/add-juicy`).
- **Making a blow, a death or a power feel like it has weight:** not a kit, it is direction: §7. A 3D body's reaction to a hit is there too.
- **Which mechanic to add, the core loop, the pacing:** skill `godot-game-design`. It also says which kit helps each mechanic.
- **Textures and materials:** skill `godot-material-maker`. **Models with variants:** `godot-infinigen`.
- **Falling rain or snow:** the game's particles. SkyKit brings the storm, the light and the lightning; GroundKit, the rings of the drops in the puddles (`rain`).
- **Blood, grass or a sky in 2D:** those kits are 3D.
- **Inventory, shop, quests, menus, saving the game, a minimap of the world:** the game's code. The data of WalletKit, StatKit, DeckKit and UnlockKit are saved with their `to_dict` or its equivalent.

Say there is no kit and go on with the game's code; do not force one that looks similar.

## 5. Installing one

The installer lives in the clone of the kits' repo, not in the game. Its folder is written in `installed-from.md`, next to this file.

```bash
bash <repo>/install.sh --addon-only /ABS/GODOT_ROOT <kit>
```

- `<kit>` is the folder's name: `grass_kit`, `turn_kit`. `/ABS/GODOT_ROOT` is the folder with `project.godot`.
- Use `--addon-only`. `--addon` also reinstalls every skill.
- If `installed-from.md` is missing, or the folder is gone, **ask the user where they keep the repo**. If they do not have it, offer to clone it: `https://github.com/Joelnicolass/godot-studio-skills`.
- If the game already had the kit, it is replaced whole and the installer says which version it went from and to.
- Then open the project once, or run `godot --headless --path <game> --import`.

## 6. Passing it to a subagent

A subagent does not see this chat. Paste into its prompt the row of each kit involved, whether the game already has it and its version, and the absolute path of its `SKILL.md`.

## 7. Making it felt: the direction skills

A kit gives the piece; a direction skill (`godot-*-direction`) says how it is used so that it is felt: the idea, the numbers to start from, and what was already tried and did not work. They install nothing. Load it **before** choosing the kit.

| If the request is | Skill | It is not |
|---|---|---|
| Making a hit felt in whoever takes it: the enemy does not notice, there is no weight, the weapon goes right through; melee, a parry, a wound | [godot-impact-direction](../godot-impact-direction/SKILL.md) | The attack's warning or the death: the one below. The blood, SpillKit; the slash that is seen, StrokeKit |
| Giving weight to a death, a power, a capture or an ending; an effect that is flat, dull, cheap or "like interface"; an attack that has to be read | [godot-vfx-direction](../godot-vfx-direction/SKILL.md) | A shake or some particles on their own: `godot-juicy` |

To write another with what was learnt in a game: `docs/direction-skills.md`, in the kits' repo (§5 says where it is).
