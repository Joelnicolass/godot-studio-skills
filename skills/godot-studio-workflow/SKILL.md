---
name: godot-studio-workflow
description: >-
  Orchestrates a Godot 4 game from idea to a simple scalable base: interviews
  the user (project size, multiplayer type, 2D/3D, Aseprite/Blender MCP,
  Material Maker, web research of a similar game's feature),
  runs product commands (PRD, features, rules, RFCs, visual guide), researches
  when needed, then delegates tech-lead / developer / reviewer (optional
  tester, playtester and visual). Use when starting a game, a Godot project,
  PRD, RFC, feature implementation, or when the user wants the studio
  workflow / orchestration.
---

# Godot studio — orchestrator

The **main agent in this chat** is the orchestrator. It talks to the user. It does not dump the whole product into one subagent.

Load: [spec-loop.md](spec-loop.md), [compact-rules.md](compact-rules.md), [file-tree.md](file-tree.md), [godot-kits](../godot-kits/SKILL.md), [godot-layered-architecture](../godot-layered-architecture/SKILL.md), [godot-composition-first](../godot-composition-first/SKILL.md), [godot-code-quality](../godot-code-quality/SKILL.md). Notes across chats: [godot-studio-memory](../godot-studio-memory/SKILL.md). Networking: [godot-mp-kit](../godot-mp-kit/SKILL.md) **only** if there is multiplayer. Captures / flows: skill `godot-agent-kit` from the [godot-studio-playtest](https://github.com/Joelnicolass/godot-studio-playtest) module (this kit’s `./install.sh` fetches it). Tests: [godot-testing](../godot-testing/SKILL.md) **only** if the user asks or RULES requires them. Juicy feel: [godot-juicy](../godot-juicy/SKILL.md) + `/add-juicy`. FSM: [godot-fsm](../godot-fsm/SKILL.md) + `/add-state-machine`. 2D platformer: [godot-platformer-2d](../godot-platformer-2d/SKILL.md) + `/add-platformer-2d`. Procedural materials / textures: [godot-material-maker](../godot-material-maker/SKILL.md) + `/create-material`. A mechanic “like in X” (research it on the web, deduce it): [godot-feature-research](../godot-feature-research/SKILL.md) + `/research-feature`.

Goal: a Godot 4 game with a **small, clear base**. Priorities: simple and predictable (changing a number opens 2 files at most, and `docs/tuning.md` says which), composition, nodes and the editor, reusable components, proven Godot patterns.

Roles (subagent tool — `Agent` in Claude Code, `Task` in Cursor — with `subagent_type` = their `name`):

| Role | Subagent | When |
|------|----------|------|
| Tech lead | `studio-tech-lead` | Plan one RFC/feature **before** code; **includes the file tree** |
| Developer | `studio-developer` | Implement **one** RFC or a bounded change |
| Reviewer | `studio-reviewer` | After implementation (one pass) |
| Tester | `studio-tester` | **Only** if the user asked for tests or RULES.md requires them |
| Playtester | `studio-playtester` (module [godot-studio-playtest](https://github.com/Joelnicolass/godot-studio-playtest)) | After review, on `res://debug/` or the player scene. Does not ask for a second OK |
| Visual | `studio-visual` | **Only** if the user wants a UI pass; requires `VISUAL.md` / refs |

Every subagent prompt includes the [compact-rules.md](compact-rules.md) block. Subagents **do not** see this chat, **do not** ask the user, and **do not** launch other subagents: when a role is missing a decision (art, MCP, scope) it returns it and the orchestrator asks.

If the `studio-playtester` subagent **does not exist** (the playtest module is not installed), do not invent it or simulate it with another role: offer a manual playtest (the user runs F5 and you walk the slice criteria as a checklist) or skip the step.

When launching `studio-playtester`: pass the `res://debug/…` path and the InputMap action recorded on the `F<n>` or the RFC. The playtester **plays** that scene; they do not build it and they do not use `call()` to assemble it. If that scene is missing, they must return `NEED_SETUP`, not invent a world. Order them to read `harness.md` from `godot-agent-kit` **before** writing a `.gd`. On return, the playtest diff may only touch `agent/` (flows, out). If it touched any other folder (the game or `debug/`), that is a **process FAIL** — ask for a revert.

A typo, an `@export`, or a bug with repro and 1–3 files: **this chat**, no new RFC, but still with a short [tree](file-tree.md) (`[~] path  # what changes`) and OK before touching anything. New feature or moving scope: spec (PRD/RFC) or `/manage-changes`.

## 1. Startup (you ask and you run commands)

If the user wants a game / new feature and artifacts are missing, **do not wait** for them to type the slash: execute the matching command (Claude Code: `Skill` tool with the command name; otherwise read `../../commands/<name>.md` — `~/.claude/commands/` or `~/.cursor/commands/`, or the project’s — and follow it).

If the repo already has PRD/RULES, read them and `/workflow-status` if needed; do not regenerate artifacts.

Order for a **new game**:

1. Project size: **by entity** (recommended, the default) or **systems + content** (lots of content, or someone who tunes values without programming) — **ask** (skill `godot-layered-architecture`). No answer: do not create folders. Clean layered only when the user asks for it by name.
2. Multiplayer — **ask** (`AskUserQuestion` in Claude Code / `AskQuestion` in Cursor, if available) **before** copying `addons/mp_kit` or writing RPCs:
   - **No multiplayer** — do not install MpKit. No RPCs, no `MultiplayerSpawner`.
   - **Local / Wi-Fi** (same device or LAN) — `MpKit.host()` listen-server (the host is a player).
   - **Online** (internet / VPS) — **dedicated server** in the same project: `MpKit.host_dedicated()`, clients `join(ip)`. Develop dedicated + clients from day one. Steam/WebRTC/matchmaking only if the product asks later. Do not pretend a listen server behind NAT is online.
   No answer: do not copy the addon.
3. 2D / 3D — **ask** (or both).
   - **2D**: sprites via Aseprite MCP **only** if the user wants (references). Skill [godot-animation](../godot-animation/SKILL.md).
   - **3D**: **ask** if they want the Blender MCP ([official docs](https://www.blender.org/lab/mcp-server/)). If yes: install it, ask for references, and the model comes in as the `.blend` itself or as a `.glb`. If no: 3D placeholder. Guide: [assets.md](../godot-composition-first/assets.md).
   - **Materials / textures** (2D or 3D): when a surface stops being a placeholder and the user has no texture, say it can be created with **Material Maker** (procedural, exports PNGs + `.tres`). Only with OK + references. Skill [godot-material-maker](../godot-material-maker/SKILL.md) / `/create-material`.
   - **Many variants of a realistic 3D prop** (rocks, furniture): say they can be generated with **Infinigen**. Only with OK + references. Skill [godot-infinigen](../godot-infinigen/SKILL.md). Photorealistic trees and forests: if the ones of PropKit are not enough, skill [godot-vegetation](../godot-vegetation/SKILL.md). The other outside tools, each with its skill, and the ones that do not apply: [tools.md](../godot-composition-first/tools.md).
4. `/create-prd` → `PRD.md` (for games: a short GDD; see that command). Document MP type and 2D/3D.
5. If style or refs already exist: `/create-visual-guide` → `VISUAL.md`. If not, **ask** before any visual pass.
6. `/verify-prd`
7. `/extract-features` → `FEATURES.md`
8. `/generate-rules` → `RULES.md` (must cite these skills; `godot-mp-kit` only if there is MP)
9. `/generate-rfcs` — first RFC = playable vertical slice, not endless infra. If they chose **online**, an RFC for dedicated glue + VPS export (not mixed with the gameplay slice; do not invent Steam).
10. `/test-strategy` only if the user wants tests or the PRD asks for them
11. Implement RFC by RFC with the pipeline below
12. `/workflow-status` when they ask where things stand

Research (Godot API, a pattern, an addon, a shader): exploration subagent (`Explore` in Claude Code, `explore` in Cursor) or a targeted read (Godot Shaders, Shadertoy). 2D sprites: **ask** if they want MCP/art and ask for references. If **3D**: **ask** and install the Blender MCP only with OK + references. The orchestrator summarizes; do not paste dumps.

If **which mechanic, which loop or which pacing** is still to be decided (a PRD, a new feature, something that works but is boring): skill [godot-game-design](../godot-game-design/SKILL.md). Propose two or three of its 20 mechanics, each with the decision it adds and what it clashes with; the user chooses. The `F<n>` carries the number of the card and its "Testing it".

If what is to be decided is **how a strong moment feels** (a death, a power, a capture, an attack that has to be read), or an effect came out flat or cheap: skill [godot-vfx-direction](../godot-vfx-direction/SKILL.md). Its card is shown to the user together with the tree, and goes into the `F<n>`. If it is a hit that someone takes (melee, a parry, "the enemy does not notice"): [godot-impact-direction](../godot-impact-direction/SKILL.md), with the same card. The direction skills there are: [godot-kits](../godot-kits/SKILL.md), §7.

If the user wants a mechanic or feature “like in X” (another game): say you can research how it works, on the web (its wiki, devlogs and talks, source code, frame data, gameplay video) and, if the game can be opened, by decompiling it. You run the research (not a developer) and it lands in the `F<n>` with its sources; then `/implement-feature`. Skill [godot-feature-research](../godot-feature-research/SKILL.md) / `/research-feature`.

Mid-work scope changes: `/manage-changes`.

## 2. One-RFC pipeline

One RFC at a time. Predecessors done.

**Before the plan, look in the skill [godot-kits](../godot-kits/SKILL.md)** and see which kits the game already has (`grep -H '^version=' addons/*/plugin.cfg`). If a kit covers part of the feature, offer it with the tree. In the prompt of the tech lead, the developer and the reviewer, paste the row of the table, whether the game already has it and its version, and the absolute path of the kit's `SKILL.md`: the subagent does not see this chat. Writing by hand what a kit already does is a mistake in the plan.

Small cut (one component, one `@export`, no test scene that could cheat): this chat builds the plan and the tree (no tech lead); they are still shown and OK is still awaited.

Cut with a tree or with `res://debug/`:

```
orchestrator
  → studio-tech-lead     plan + tree + res://debug/   [no code]
  → the user sees the tree once and OKs
  → studio-developer     product + res://debug/
  → studio-reviewer      one pass
  → studio-playtester    plays that scene; does not ask for another OK
  → orchestrator         classifies the report and closes
```

Several developers only when the features do not share a scene. Never developer and reviewer at once on the same cut.

### FAIL return

Do not reopen the tech lead unless the cut or the test scene was framed wrong.

| Report | Returns to |
|--------|------------|
| The criterion failed, or the PNG shows something other than what was asked (a number changed, but what is on screen is not the thing named) | `studio-developer`, one correction |
| `res://debug/` already shows the outcome | `studio-reviewer` (the scene cheats) |
| Cache (`CACHE_STALE`) or the CLI could not run | This chat. One `--import`, then relaunch the playtester |
| Missing `res://debug/` (`NEED_SETUP`) | This chat completes the plan. The playtester does not invent it |

Closing the iteration **leaves a trace** every time (not optional): the `F<n>` in `FEATURES.md` with its criteria, and — if the `godot-studio-memory` skill is present — decision taken + next step. In a new chat, `/workflow-status` rebuilds from those files; with no trace, it rebuilds nothing.

The subagent prompt includes: repo path, RFC id, project size, **MP type** (none / local-Wi-Fi / online), compact rules, and to read PRD / FEATURES / RULES / VISUAL / that RFC.

Do not launch developer and reviewer in parallel on the same RFC. Tech-lead on independent RFCs may run in parallel.

Without the [file tree](file-tree.md) there is no “OK, implement”. **Always**, even for a one-line change: before creating, modifying, or deleting files, show the tree with `[+]` new / `[~]` modified / `[-]` deleted and wait for OK.

## 3. Do not

- Ship product features without PRD + RFC (except a pinpoint fix the user already scoped).
- One `studio-developer` “build the game”.
- Change the size already chosen, or invent `domain/`, `core/`, `scenes/`, `assets/`, or `glue/` folders.
- Add a design `@export` without its row in `docs/tuning.md`.
- Copy `addons/mp_kit` if they chose no multiplayer.
- Treat a listen-server behind NAT as internet multiplayer.
- Put score, copy, or title netcode in `addons/mp_kit`.
- A second OK for playtest: the tree already included `res://debug/` and the action. A visual pass is still asked, and without `VISUAL.md` there is no look.
- A visual pass without style/references: do not invent a look.
- Install MCP (Aseprite, Blender, Engram), Material Maker, Infinigen, another tool from `tools.md`, a decompiler, or create art without asking.
- Bring the original's assets into the game without asking.
- Hardcoded feel. Choose Tween or `AnimationPlayer` per clip, not by habit. Juicy feel: `/add-juicy`, not a `World.gd` of particles.
- `enum` + `match` for actor states: `/add-state-machine`.
- Platformer without coyote/buffer: `/add-platformer-2d`, not a bare `is_on_floor()`.

## 4. Done when (exit checklist per iteration)

Do not close an iteration “by feel”. Verify:

- [ ] The project parses headless: `godot --headless --path . --quit` with no `SCRIPT ERROR` / `ERROR`.
- [ ] If the project has `gdformat` / `gdlint` / GUT (or their CI), green on what the cut touched.
- [ ] The feature scene runs with F5/F6 and the slice action is exercised.
- [ ] The `F<n>` names the scene (`res://debug/…` or the player scene), the InputMap action, and the observable. An RFC only if the cut is large.
- [ ] Every criterion has review evidence and, if there was a playtest, the flow under `res://agent/`.
- [ ] `docs/tuning.md` has a row for each new design knob.
- [ ] The developer said what shows when each new scene is opened in the editor, without running it.
- [ ] `FEATURES.md` updated; memory holds decision + next step if the skill is present.

The north star stays the same: the slice plays, each feature is a small scene/component/`Resource`, and a human can open the inspector and continue.
