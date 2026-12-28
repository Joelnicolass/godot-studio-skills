---
name: godot-blender-skills
description: >-
  Uses the Blender Agent Skills (EL4CTEO) with a Godot 4 project: 28 skills
  and 45 tools that run Blender in the background, with no MCP and no window,
  to measure a mesh, bake, build a rig and check a .glb before importing it.
  Use when the user names Blender Skills, there are many models to process in a
  batch, or a Blender export reaches Godot broken. Ask before installing.
---

# Godot — Blender Agent Skills

[Blender Agent Skills](https://github.com/EL4CTEO/blender-skills) (EL4CTEO, MIT) teaches the agent to work in Blender and gives it ready-made programs for each task. It runs Blender in the background on a saved `.blend`: there is no need to have it open or to set up an MCP.

It needs **Blender 5.2 LTS or 5.3** and Python 3.9 or newer.

## When to offer it

| Situation | With what |
|---|---|
| A batch of models to review or convert | These skills |
| Checking that a `.glb` came out right (sizes, UVs, materials, bones, animation) | These skills |
| Looking at the scene together and touching it up live | The official MCP: [assets.md](../godot-composition-first/assets.md) |
| Bringing in catalog models | [godot-blender-mcp](../godot-blender-mcp/SKILL.md) |
| Hair and fur for a character | [godot-hair-kit](../godot-hair-kit/SKILL.md) |

## Install (only with OK)

Claude Code:

```text
/plugin marketplace add EL4CTEO/blender-skills
/plugin install blender-agent-skills@blender-agent-skills
```

Cursor, in the project folder (Node 18+). Pick the ones you need, since all 28 take up context:

```bash
npx @el4cteo/blender-skills --project . --agent cursor --skills blender-core,blender-export-pipelines,blender-game-optimization,blender-asset-qa
```

Open a new session. To remove them: the same command with `uninstall` after `blender-skills`.

There is another package with almost the same name, [arjun988/blender-skills](https://github.com/arjun988/blender-skills) (95 skills for styles and genres). It needs the community MCP. Do not install both.

## Flow for Godot

The paths are relative to where the skills ended up (`.claude/skills/`, `.cursor/skills/` or the plugin's folder). `//` is the `.blend`'s folder.

1. **Measure** against a budget:

   ```bash
   python skills/blender-core/scripts/run_in_blender.py --blend crate.blend \
     --tool mesh_stats -- --objects SM_Crate --budget mobile
   ```

2. **Export** with the Godot preset:

   ```bash
   python skills/blender-core/scripts/run_in_blender.py --blend crate.blend \
     --tool export_asset -- --preset godot --objects SM_Crate --out //export/crate.glb
   ```

3. **Check**: it reopens the `.glb` and compares it with the original. It exits with 3 if something does not match.

   ```bash
   python skills/blender-core/scripts/run_in_blender.py --blend crate.blend \
     --tool check_export --require-pass -- --file //export/crate.glb \
     --source-objects SM_Crate --require materials uv
   ```

4. Copy the `.glb` into the entity's folder and look at the result in Godot. The check is against Blender: Godot's collision and materials are checked in Godot.

`--tool NAME -- --help` shows each tool's actual options.

## What to watch

- **Do not use the `web` preset** or `--draco`: they compress the mesh and Godot will not open it ([godot-meshoptimizer](../godot-meshoptimizer/SKILL.md)).
- **Do not build the levels of detail** with `make_lods`: Godot makes them on import.
- The ones that simulate, light or render are for an image or a video. They do not reach the game.
- They run Python on your file: work on a copy and look at what `--save` writes.
