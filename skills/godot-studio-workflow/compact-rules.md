# Standards for the subagent

Subagents **do not** see the chat. The orchestrator pastes this block into every subagent prompt.

```markdown
## Project standards

- Authority: PRD.md > FEATURES.md > RULES.md > VISUAL.md > RFC > generated plan.
- Project size (by entity, or systems + content; Clean only if the repo already declares it) and MP type are **already chosen**: do not change them. Folders and file suffixes per RULES.md (skill `godot-code-quality` §1). No MP → no addon, no RPCs. Local/Wi-Fi → listen-server. Online → dedicated (`host_dedicated`), not a listen behind NAT.
- Rule 0 (skill `godot-code-quality` §0): one owner per design number (the type's `.tres`, or the scene root); typed catalogs yes, blind tables no; changing a number opens 2 files at most; each new knob has its row in `docs/tuning.md`.
- Editor: each `@export` with a `##`, a range, and a unit; what shows at runtime shows when the scene is opened; structure variants through an inherited scene.
- Composition: thin container, children / packed, `@export` / `%UniqueName`. One node does not paint + spawn + score + change scene.
- Patterns, proven ones only: past-tense typed signals, signal up / call down, an `Events` autoload with signals only for what crosses systems, FSM, component, command, pool, spawner. No registries, locators, or managers.
- GDScript (skill `godot-code-quality`): real typing (typed collections; no `.get("x")`, `has_method`, or `call` on known types; a class instead of a `Dictionary` with keys in a comment), no magic numbers, `##` only for the API and `#` inside functions, no line cap (split by responsibility).
- Performance (skill `godot-code-quality` §4): `_process` only for what changes every frame. A decision runs on a signal, and an engine property is written only when it changed (the sky and the `Environment`, now and then). A `RefCounted` does not hold whoever created it (a cycle is memory that never comes back). A `Timer` or `Tween` callback does not name a node that can be freed first. What runs in a loop gets a test that it does not grow.
- Code, comments, logs, and warnings in English; what the player sees lives in the translation file (`tr()`), in the product language. Score/copy/title gameplay **out** of `addons/mp_kit`.
- Art: do not invent sprites or models. Aseprite/Blender MCP only with OK + references. Procedural materials / textures: Material Maker only with OK + references; the surface type is a `_material.tres` (skill `godot-material-maker`). Variants of a realistic 3D prop: Infinigen only with OK + references (skill `godot-infinigen`). Photorealistic trees of your own: TreeKit (skill `godot-vegetation`); downloading scans, only with OK. Shaders: Godot Shaders / Shadertoy; one pass = packed scene.
- A feature “like in X”: the orchestrator researches it (web, and decompiling the game when it can be opened). If the `F<n>` carries findings, use them: each number on its owner (rule 0), code adapted to the project's folders. Ask before bringing in the original's assets.
- Motion: 12 principles. Tween **or** `AnimationPlayer` per clip; `@export` / timeline knobs, no magic numbers and no curves (`TRANS_*`, `EASE_*`) in code. Skill `godot-animation`.
- Juicy: shake, VFX, post, impact = local presentation, packed + `@export`. Skill `godot-juicy` / `/add-juicy`. Not score.
- FSM: `FsmState` children under `FsmMachine` (addon `fsm_kit` / `/add-state-machine`). Not a 200-line `enum`.
- 2D platformer: coyote / buffer / apex = `PlatMotor` (addon `plat_kit` / `/add-platformer-2d`). Dash/stamina only if the product asks.
- RTS controls: `RtsUnit` on each unit + the RtsKit rig (addon `rts_kit` / `/add-rts-controls`). The kit commands, the game moves and fights; no network inside the addon.
- Kits: if the plan names a kit (`addons/<kit>`), read its skill and use its API; do not write by hand what it already does. The table of which kit answers each need: the skill `godot-kits`. If the kit is already in the game, its `README.md` and its `CHANGELOG.md` win; do not update it without asking. Edit nothing inside `addons/`.
- Props: scattered as saved nodes (`PropScatter3D` / `PropScatter2D`), drawn in batches (`PropBatch3D`; thousands worked out by code, `PropField3D`, with `is_solid` if they are hit), cutting a navmesh baked in zones (`PropNavZones3D` / `PropNavZones2D`; addon `prop_kit` / `/add-props`). Props in group `prop_obstruction`, on a layer the navmesh does not parse; a change re-bakes only its zones.
- Whoever writes does not self-validate. Playtest ≠ GUT. The test scene is `res://debug/` (tech lead names it, developer builds it, reviewer checks it). The playtester only writes `res://agent/flows` and plays with InputMap / click. No `call()` to build the world. No helpers outside `res://agent/`. Cover **all** criteria of **this** slice. A PNG that does not show what the criterion named is FAIL, even if a number changed. `ERROR` / `SCRIPT ERROR` / `AGENT_STEP_ERROR` = FAIL. Palette and type are the visual pass, not this one. Visual requires `VISUAL.md` or refs. The live detail is `evaluate.md` in the playtest module.
- Approved tree = file contract. Touch only what is marked `[+]` / `[~]` / `[-]` in the tree. Need another file? Stop and return it to the orchestrator; do not create or edit it.
- One RFC or a bounded change. Extra not asked for = scope, not a “improvement”.
```

If RULES.md has extra conventions, add 3–6 bullets **from that file**. Do not paste whole skills.
