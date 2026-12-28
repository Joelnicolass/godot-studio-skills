# Kit architecture

How the chat orchestrates, how a Godot game is built, and what one iteration looks like. The [README](../README.md) covers what the kit is and how to install it. Interactive diagram: [docs/diagram/](diagram/README.md).

## Orchestrator architecture

The main chat talks to you. It does not implement the title alone. It loads Godot skills, runs product commands, and invokes **one role at a time**.

```mermaid
flowchart TB
  you[You]
  orch[Main chat — orchestrator]

  you <--> orch

  subgraph kit [This framework]
    skills[Godot skills]
    cmds[PRD / RFC commands]
    agents[Subagents]
    mpkit[MpKit addon]
    fsmkit[FsmKit addon]
    platkit[PlatKit addon]
    rtskit[RtsKit addon]
    propkit[PropKit addon]
    grasskit[GrassKit addon]
    perceptionkit[PerceptionKit addon]
    spillkit[SpillKit addon]
    botkit[BotKit addon]
  end

  subgraph playtest [godot-studio-playtest]
    agentkit[AgentKit addon]
  end

  subgraph game [Your Godot project]
    arts[PRD FEATURES RULES VISUAL RFCs]
    code["Scenes, Resources, and game code"]
  end

  orch --> skills
  orch --> cmds
  cmds --> arts
  orch --> agents
  agents --> code
  mpkit -.-> code
  agentkit -.-> code
  fsmkit -.-> code
  platkit -.-> code
  rtskit -.-> code
  propkit -.-> code
  grasskit -.-> code
  perceptionkit -.-> code
  spillkit -.-> code
  botkit -.-> code
```

Roles (subagent tool — `Agent` in Claude Code, `Task` in Cursor — → `subagent_type`):

| Role | Subagent | When |
|------|----------|------|
| Tech lead | `studio-tech-lead` | Plan for **one** RFC **with a tree**, no code |
| Developer | `studio-developer` | Implements that plan |
| Reviewer | `studio-reviewer` | After the code (one pass) |
| Tester | `studio-tester` | Only if you ask for tests or RULES requires them |
| Playtester | `studio-playtester` | After review, plays the scene named on the `F<n>`. [Playtest module](https://github.com/Joelnicolass/godot-studio-playtest). If it is not installed: a manual checklist or skip |
| Visual | `studio-visual` | Only if you ask for a UI pass; needs `VISUAL.md` or refs |

Subagents **do not** see this chat. The prompt passes repo, RFC, project size, and tells them to read the artifacts.

## Game architecture (the size is asked)

There is **one style** in **two sizes**. The game is built the way a kit is: each system is a node you can see in the editor, with its `@export`s and its signals, and next to it an optional pure core (`RefCounted`) for the rules that deserve a test. The agent asks for the size and recommends the default.

```mermaid
flowchart TB
  ask{Which size?}

  ask -->|"Small (the default)"| ent[By entity]
  ask -->|"Lots of content, or someone tunes without programming"| sys["Systems + content"]

  ent --> entf["player/ enemies/ levels/ match/ ui/ shared/"]
  sys --> sysf["systems/ content/ ui/"]

  entf --> common[In both]
  sysf --> common

  common --> node["Visible node + pure core next to it"]
  node --> owner["One owner per number: the type or the root"]
  owner --> tuning["docs/tuning.md: what to open for each thing"]
  tuning --> f6[Every scene runs with F6 and shows in the editor]
```

| Size | When | Shape |
|------|------|-------|
| **By entity** (default) | One or two programmers, up to about 10 entity types | One folder per subject at the root, with its scene, script, `.tres`, and art; shared things in `shared/` |
| **Systems + content** | Lots of content, someone who tunes values without programming, or systems meant for reuse | Rules in `systems/`, everything design and art edit in `content/`, `ui/` apart. `content` uses `systems`, never the reverse |

Clean layered (`features → core → domain`) is no longer offered to a new project: it stays for repos that already declare it or when you ask for it by name.

In both sizes:

- **One owner per number.** The design numbers of an entity are in the `.tres` of its type or on the root of its scene, never in two places.
- **`docs/tuning.md`** says, for each thing that can be tuned, which file, which node, and which property.
- **The name says the type:** `bat_type.tres`, `stone_material.tres`, `forest_env.tres`.
- **What shows at runtime shows in the editor**, and each `@export` has a tooltip, a range, and a unit.
- Autoloads in `autoloads/`, only for global services (MpKit **if there is MP**, the `Events` bus with signals only). Test scenes in `debug/`, out of the export.

The full trees: skill `godot-layered-architecture` (`by-entity.md`, `systems-content.md`). The rules for data, folders, and suffixes: skill `godot-code-quality` §0 and §1.

## Multiplayer (always ask)

Do not copy `addons/mp_kit` “just in case”. Ask the type **before** RPCs or the addon.

```mermaid
flowchart TB
  mp{What multiplayer?}

  mp -->|None| none[No MpKit, no RPCs]
  mp -->|Local / Wi-Fi| lan[MpKit.host listen-server]
  mp -->|Online| net[MpKit.host_dedicated + clients / VPS]
```

| Type | MpKit |
|------|--------|
| **No multiplayer** | Do not install |
| **Local / Wi-Fi** | `host()` — the host process is a player |
| **Online** (internet / VPS) | `host_dedicated()` — same project, peer 1 is not a player. Develop dedicated + clients; the VPS is the same binary |

Tests: skill `godot-testing` (GUT / GdUnit4 and the CI workflow) **only** if you ask. Standard formatting and lint (`gdformat`, `gdlint`, `UNSAFE_*` warnings) live in `godot-code-quality`.

## Development flow

From idea to a **playable** base. The first RFC is the vertical slice, not endless infra.

```mermaid
sequenceDiagram
  participant U as You
  participant O as Orchestrator
  participant T as Tech lead
  participant D as Developer
  participant R as Reviewer
  participant P as Playtester
  U->>O: One feature
  O->>T: Cut with a tree or a test scene
  T-->>U: Tree + res://debug
  U->>O: OK, once
  O->>D: Implement the plan
  D->>R: Diff
  R->>P: Scene from F n
  P->>O: Report
  Note over O: Broken criterion returns to D. A cheating scene returns to R. Cache is fixed by O.
  O->>U: FEATURES.md up to date
```

A small cut (one component, one `@export`, no test scene that could cheat) skips the tech lead: the orchestrator draws the tree, and it is still shown and waits for the OK.

The test scene is not invented by whoever plays. The tech lead names it on the tree (`res://debug/…`, product pieces, initial state, InputMap action). The developer builds it. The reviewer checks that the criterion’s outcome is not already in the `.tscn`. The playtester only runs that scene with mapped input. A debug `.tres` (other numbers, same script) avoids playing the whole game to reach the criterion; a parallel script or a `call()` that leaves the goal already done does not test it.

In a new chat, with the kit installed, ask for the game or **one feature**. The orchestrator runs `/implement-feature` without a full GDD. A visual pass is asked. GUT tester only if you ask. A large RFC: `/implement-rfc`. Scope mid-build: `/manage-changes`. Where we are: `/workflow-status`.

Done when: the project parses headless, `gdformat` / `gdlint` (if the project uses them) pass, the slice plays, every criterion has review evidence, and `FEATURES.md` + memory are up to date (full checklist in the `godot-studio-workflow` skill).

Interactive diagram of this flow and of how a kit enters your game: [docs/diagram/](diagram/README.md).

## The kits in your game

Each kit is an addon copied into the game with `./install.sh --addon <project> <kit>`, depending on no other kit. The orchestrator offers it when the feature needs it, with its command, and the tree includes the addon's folder (`[+] addons/<kit>/`).

| If the game needs | Kit | Command | Start from |
|---|---|---|---|
| Multiplayer (LAN, dedicated, online) | MpKit | `/new-mp-feature` (and *Setup game* in the editor) | `addons/mp_kit/examples/minimal_2d/boot.tscn` |
| An actor's states (Idle, Move, Hurt) | FsmKit | `/add-state-machine` | `addons/fsm_kit/examples/minimal_2d/` |
| Forgiving 2D platformer jumps | PlatKit | `/add-platformer-2d` | `addons/plat_kit/examples/minimal_2d/` |
| RTS selection and orders | RtsKit | `/add-rts-controls` | `addons/rts_kit/examples/minimal_2d/` |
| Placed props and their navmesh | PropKit | `/add-props` | `addons/prop_kit/examples/minimal_3d/` |
| 3D grass | GrassKit | `/add-grass` | `addons/grass_kit/examples/minimal_3d/` |
| Enemies or guards that see and hear | PerceptionKit | `/add-perception` | `addons/perception_kit/examples/minimal_3d/` |
| Blood, marks and puddles (or oil, slime, ink) | SpillKit | `/add-spill` | `addons/spill_kit/examples/minimal_3d/` |
| Bots that play like a person (shooter, arena) | BotKit | `/add-bots` | `addons/bot_kit/examples/minimal_3d/` |
| A turn-based bot that picks by score (utility AI) | BotKit (`BotBrain`) | `/add-bots` | `addons/bot_kit/examples/turn_based/` |
| Boards of hexagons or squares, fog of war | GridKit | `/add-grid` | `addons/grid_kit/examples/minimal_3d/` |
| Turns, phases, rounds and time per turn | TurnKit | `/add-turns` | `addons/turn_kit/examples/minimal/` |
| Resources and coins (limits, costs, substitutes) | WalletKit | `/add-wallet` | `addons/wallet_kit/examples/minimal/` |
| Validated moves with undo and replay | CommandKit | `/add-commands` | `addons/command_kit/examples/minimal/` |
| Tech, talent or skill trees | UnlockKit | `/add-unlocks` | `addons/unlock_kit/examples/minimal/` |
| Stats with bonuses (equipment, buffs, techs) | StatKit | `/add-stats` | `addons/stat_kit/examples/minimal/` |
| Deck, hand and discard (draw, seeded shuffle, refill) | DeckKit | `/add-deck` | `addons/deck_kit/examples/minimal/` |
| Dice (roll, add up, count symbols, seed) | DiceKit | `/add-dice` | `addons/dice_kit/examples/minimal/` |
| Touch gestures (swipe, double tap, long press, pinch, twist) | GestureKit | `/add-gestures` | `addons/gesture_kit/examples/minimal/` |
| A hitch the first time an effect appears (warm shaders behind a loading screen) | WarmupKit | `/add-warmup` | `addons/warmup_kit/examples/minimal/` |
| Soft parts that jiggle (a hat, ears, a tail, a belly, a jelly) | JiggleKit | `/add-jiggle` | `addons/jiggle_kit/examples/minimal/` |
| Post-process on the web too (depth of field, speed blur, glare, shockwaves, god rays, AO, contact shadows, vignette) | PostKit | `/add-post` | `addons/post_kit/examples/minimal/` |
| A sky of any kind, a day and night cycle, clouds, weather and lightning, clouds' shadows | SkyKit | `/add-sky` | `addons/sky_kit/examples/minimal/` |
| Low mist that reacts (bodies part it, swords and spells push it), in banks, over a big world | MistKit | `/add-mist` | `addons/mist_kit/examples/minimal/` |
| Motion in steps, rotoscoped (on twos, on threes, stop motion) while the rest runs smooth | RotoKit | `/add-rotoscope` | `addons/roto_kit/examples/minimal/` |
| Hair and fur: hair cards on a character, strand textures, card, physical and toon hair, fur shells, locks that swing with wind | HairKit | `/add-hair` | `addons/hair_kit/examples/minimal/` |
| A look over the whole screen, 2D or 3D (a palette, pixels, dithering, a tube TV, film, sepia, a miniature) | FilterKit | `/add-filter` | `addons/filter_kit/examples/minimal/` |

The minimal example is the smallest integration that works; each kit's README explains its code and adds tips and recommendations. What the kit does not do (the rules, the score, how an RTS unit moves) stays in the game.

## Priorities (always)

- Simple and predictable: changing a number opens 2 files at most.
- A person can find it: `docs/tuning.md` says what to open for each thing.
- Composition before inheritance.
- Nodes and the editor before code.
- Reusable components.

## Shaders, 2D sprites, and 3D

Do not invent FX or art from memory.

- Shaders: [Godot Shaders](https://godotshaders.com/shader/?orderby=date&order=DESC) first; [Shadertoy](https://www.shadertoy.com) if you need to port. One pass = one packed scene.
- 2D sprites: **ask** if you want Aseprite MCP / sprite creation, and ask for **references**. Animation: skill `godot-animation`. Juicy feel: `/add-juicy` + skill `godot-juicy`. Without OK: placeholder.
- **3D**: **ask** if you want the [Blender](https://www.blender.org/lab/mcp-server/) MCP. If yes: install it (Blender 5.1 + Lab add-on + server in Claude Code or Cursor), ask for references, and the model comes in as the `.blend` itself or as a `.glb`. Without OK: placeholder. Details: `skills/godot-composition-first/assets.md`.
- Procedural materials / textures: **ask** if you want them created with [Material Maker](https://github.com/RodZill4/material-maker) (`.ptex` → PNGs + `.tres`). Skill `godot-material-maker`, `/create-material`. Without OK: placeholder.
- Many variants of a realistic 3D prop: **ask** if you want them generated with [Infinigen](https://github.com/princeton-vl/infinigen). Skill `godot-infinigen`. The other outside tools (each with its skill) and the ones that do not apply to Godot: `skills/godot-composition-first/tools.md`.
- A mechanic “like in X”: the orchestrator **researches** it, on the web (its wiki, devlogs and talks, source code, frame data, gameplay video) and, if the game can be opened, by decompiling it, and **deduces** how it works. The report goes into the `F<n>` and `/implement-feature` follows. Skill `godot-feature-research`, `/research-feature`.
