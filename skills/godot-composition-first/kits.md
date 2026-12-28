# Kits — which one for each need

**Read this table before planning a system.** If a row covers what the game asks for, do not write it by hand: offer the kit, load its skill and add its folder to the tree (`[+] addons/<kit>/`). The user decides; without their OK nothing is copied.

Each kit is an addon copied into the game with `./install.sh --addon <project> <kit>`, and depends on no other. What the kit does not do (the rules, the score, the movement) stays in the game.

| If the game needs | Kit | Skill | Command | Start from |
|---|---|---|---|---|
| Multiplayer (LAN, dedicated, online) | MpKit | [godot-mp-kit](../godot-mp-kit/SKILL.md) | `/new-mp-feature` (and *Setup game* in the editor) | `addons/mp_kit/examples/minimal_2d/boot.tscn` |
| An actor's states (Idle, Move, Hurt) | FsmKit | [godot-fsm](../godot-fsm/SKILL.md) | `/add-state-machine` | `addons/fsm_kit/examples/minimal_2d/` |
| Forgiving 2D platformer jumps | PlatKit | [godot-platformer-2d](../godot-platformer-2d/SKILL.md) | `/add-platformer-2d` | `addons/plat_kit/examples/minimal_2d/` |
| RTS selection and orders | RtsKit | [godot-rts-kit](../godot-rts-kit/SKILL.md) | `/add-rts-controls` | `addons/rts_kit/examples/minimal_2d/` |
| Placed props and their navmesh; trees ready to plant | PropKit | [godot-prop-kit](../godot-prop-kit/SKILL.md) | `/add-props` | `addons/prop_kit/examples/minimal_3d/` |
| 3D grass | GrassKit | [godot-grass-kit](../godot-grass-kit/SKILL.md) | `/add-grass` | `addons/grass_kit/examples/minimal_3d/` |
| Enemies or guards that see and hear | PerceptionKit | [godot-perception-kit](../godot-perception-kit/SKILL.md) | `/add-perception` | `addons/perception_kit/examples/minimal_3d/` |
| Blood, marks and puddles (or oil, slime, ink) | SpillKit | [godot-spill-kit](../godot-spill-kit/SKILL.md) | `/add-spill` | `addons/spill_kit/examples/minimal_3d/` |
| Bots that play like a person (shooter, arena) | BotKit | [godot-bot-kit](../godot-bot-kit/SKILL.md) | `/add-bots` | `addons/bot_kit/examples/minimal_3d/` |
| A turn-based bot that picks by score (utility AI) | BotKit (`BotBrain`) | [godot-bot-kit](../godot-bot-kit/SKILL.md) | `/add-bots` | `addons/bot_kit/examples/turn_based/` |
| Boards of hexagons or squares, fog of war | GridKit | [godot-grid-kit](../godot-grid-kit/SKILL.md) | `/add-grid` | `addons/grid_kit/examples/minimal_3d/` |
| Turns, phases, rounds and time per turn | TurnKit | [godot-turn-kit](../godot-turn-kit/SKILL.md) | `/add-turns` | `addons/turn_kit/examples/minimal/` |
| Resources and coins (limits, costs, substitutes) | WalletKit | [godot-wallet-kit](../godot-wallet-kit/SKILL.md) | `/add-wallet` | `addons/wallet_kit/examples/minimal/` |
| Validated moves with undo and replay | CommandKit | [godot-command-kit](../godot-command-kit/SKILL.md) | `/add-commands` | `addons/command_kit/examples/minimal/` |
| Tech, talent or skill trees | UnlockKit | [godot-unlock-kit](../godot-unlock-kit/SKILL.md) | `/add-unlocks` | `addons/unlock_kit/examples/minimal/` |
| Stats with bonuses (equipment, buffs, techs) | StatKit | [godot-stat-kit](../godot-stat-kit/SKILL.md) | `/add-stats` | `addons/stat_kit/examples/minimal/` |
| Deck, hand and discard (draw, seeded shuffle, refill) | DeckKit | [godot-deck-kit](../godot-deck-kit/SKILL.md) | `/add-deck` | `addons/deck_kit/examples/minimal/` |
| Dice (roll, add up, count symbols, seed) | DiceKit | [godot-dice-kit](../godot-dice-kit/SKILL.md) | `/add-dice` | `addons/dice_kit/examples/minimal/` |
| Touch gestures (swipe, double tap, long press, pinch, twist) | GestureKit | [godot-gesture-kit](../godot-gesture-kit/SKILL.md) | `/add-gestures` | `addons/gesture_kit/examples/minimal/` |
| A hitch the first time an effect appears (warm shaders behind a loading screen) | WarmupKit | [godot-warmup-kit](../godot-warmup-kit/SKILL.md) | `/add-warmup` | `addons/warmup_kit/examples/minimal/` |
| Soft parts that jiggle (a hat, ears, a tail, a belly, a jelly) | JiggleKit | [godot-jiggle-kit](../godot-jiggle-kit/SKILL.md) | `/add-jiggle` | `addons/jiggle_kit/examples/minimal/` |
| Post-process on the web too (depth of field, speed blur, glare, shockwaves, god rays, AO, contact shadows, vignette) | PostKit | [godot-post-kit](../godot-post-kit/SKILL.md) | `/add-post` | `addons/post_kit/examples/minimal/` |
| A sky of any kind, a day and night cycle, clouds, weather and lightning, clouds' shadows | SkyKit | [godot-sky-kit](../godot-sky-kit/SKILL.md) | `/add-sky` | `addons/sky_kit/examples/minimal/` |
| Low mist that reacts (bodies part it, swords and spells push it), in banks, over a big world | MistKit | [godot-mist-kit](../godot-mist-kit/SKILL.md) | `/add-mist` | `addons/mist_kit/examples/minimal/` |
| Motion in steps, rotoscoped (on twos, on threes, stop motion) while the rest runs smooth | RotoKit | [godot-roto-kit](../godot-roto-kit/SKILL.md) | `/add-rotoscope` | `addons/roto_kit/examples/minimal/` |
| Hair and fur: hair cards on a character, strand textures, card, physical and toon hair, fur shells, locks that swing with wind | HairKit | [godot-hair-kit](../godot-hair-kit/SKILL.md) | `/add-hair` | `addons/hair_kit/examples/minimal/` |
| A look over the whole screen, 2D or 3D (a palette, pixels, dithering, a tube TV, film, sepia, a miniature) | FilterKit | [godot-filter-kit](../godot-filter-kit/SKILL.md) | `/add-filter` | `addons/filter_kit/examples/minimal/` |
| Points joined by links (rooms and doors, roads, trails, a dialogue) that open and close without cutting anybody off, and their map | GraphKit | [godot-graph-kit](../godot-graph-kit/SKILL.md) | `/add-graph` | `addons/graph_kit/examples/minimal/` |
| A ground that gives way (mud, snow, sand) with footprints and puddles, in Forward+ | GroundKit | [godot-ground-kit](../godot-ground-kit/SKILL.md) | `/add-ground` | `addons/ground_kit/examples/surfaces/` |

## When two look alike

| Doubt | Which |
|---|---|
| A map: cells, or points joined? | Cells with distance, reach and fog: GridKit. Rooms, cities, trails or the nodes of a map, with no cells: GraphKit |
| Nodes with arrows | Bought once, with a cost and requirements: UnlockKit. Travelled, and opened or closed: GraphKit |
| A dialogue with branches | GraphKit holds the lines and the answers; the text box is the game's |
| A maze | With corridors made of cells: GridKit. Clearings joined by trails, or one that changes without shutting anybody in: GraphKit |
| Something leaves a mark on the floor | It sinks (footprints, wheels, a blow in the snow): GroundKit. It colours a floor: SpillKit. It colours grass: GrassKit |
| The ground of a 3D level | Mud, snow or sand that give way, in Forward+: GroundKit. On the web, or a hard floor: an ordinary material (Material Maker) |
| Trees | Placing them, and eight ready to plant: PropKit. Making them sway, and the light of their crown: GrassKit |
| An effect over the whole screen | It reads the depth (blur, occlusion, god rays): PostKit. Only the picture (palette, pixels, film): FilterKit |
| Fog | Low on the ground, and it reacts: MistKit. Fog of war on a board: GridKit. The one on the horizon: the `Environment` |

**The renderer decides.** GroundKit is not drawn in Compatibility, which is what the web uses: do not offer it for a web game.
