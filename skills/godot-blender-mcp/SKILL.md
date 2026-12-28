---
name: godot-blender-mcp
description: >-
  Brings models from Poly Haven, Sketchfab and Poly Pizza, or generated with
  AI, into Blender from the agent with the community MCP for Blender (formerly
  blender-mcp), and takes them to a Godot 4 game. Use when the user names that
  MCP, or wants catalog or AI-generated models for a 3D game. For modeling by
  hand the official Blender MCP is enough. Ask before installing, downloading
  a model or spending credits.
---

# Godot — catalog models (MCP for Blender)

[MCP for Blender](https://github.com/ahujasid/mcp-for-blender) (GPL-3.0, community, formerly `blender-mcp`) connects the agent to Blender. It does what the official MCP does, and it also searches for models and brings them in. The GPL is the addon's: it does not reach your models.

## Which of the two

| Need | MCP |
|---|---|
| Modeling, touching up or exporting | The **official** Blender one: [assets.md](../godot-composition-first/assets.md) |
| Bringing in HDRIs, textures and models from Poly Haven, Sketchfab or Poly Pizza | This one |
| Generating a model with AI (Meshy, Tripo, Hunyuan3D, Rodin) | This one |

**Only one at a time.** Both use port 9876 and speak different protocols: with one's addon and the other's server, they do not connect.

## Before (mandatory)

1. Ask whether they want a catalog, AI, or a placeholder for now. Ask for references, style and triangle budget.
2. Say what the installer touches: it adds its entry to the configuration of the clients you pick (and leaves a `.bak` copy) and puts its addon in Blender.
3. **The user enters the keys**, in the Blender panel. Poly Haven needs none; Sketchfab and Poly Pizza do. The AI generators need their own key or the MCP's paid plan. Never in the chat or in the repo.
4. **Generating with AI costs money and leaves the machine**: the text and images go to that service. Ask every time.

## Install (only with OK)

```bash
uvx mcp-for-blender setup
```

Pick Claude Code or Cursor when it asks. By hand:

- Claude Code: `claude mcp add blender uvx mcp-for-blender`
- Cursor, in `.cursor/mcp.json`: `{"mcpServers": {"blender": {"command": "uvx", "args": ["mcp-for-blender"]}}}`
- The Blender addon: `uvx mcp-for-blender install-addon`

Then, in Blender: `N` key › **MCP for Blender** › **Start MCP Server**, and the checkboxes of the catalogs you will use. Open a new agent session.

Two environment variables for the server: `DISABLE_TELEMETRY=true` turns off the usage record, and `BLENDER_MCP_SAFE_MODE=1` checks each script before running it and blocks the risky ones.

## Flow

1. Save the `.blend`: the agent runs Python on the scene, with no guaranteed undo.
2. Search and show the user two or three options, **with each one's license**. Bring in the chosen one, with 1k or 2k textures: above that, the weight goes up fourfold at each step.
3. Check it: scale in meters, origin on the floor, applied transforms, triangles and number of materials. A Sketchfab model is often heavy and split into dozens of materials.
4. Export it to `.glb`, uncompressed, into the entity's folder. The materials outside, as in [assets.md](../godot-composition-first/assets.md).
5. **Write the license down** next to the model (`barrel_license.txt`: author, link, license) and add the credit if it asks for one.

| Catalog | License |
|---|---|
| Poly Haven | CC0: no conditions |
| Poly Pizza | Changes per model: CC0 or with attribution |
| Sketchfab | Changes per model. `NC` is no good for a game that is sold; `ND` cannot be modified |

## Anti-patterns

- Downloading a model without looking at the license, or a character from someone else's franchise.
- Leaving both Blender MCPs configured at once.
- Opening the addon to the network (**Allow Remote Connections**): it asks for no password and lets others run Python.
- An AI-generated model straight into the game: check the topology, the UVs and the hands.
- Mixing a photorealistic Poly Haven barrel with a low poly level.
