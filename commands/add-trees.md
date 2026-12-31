---
description: "Makes photorealistic 3D trees and bushes of your own, solid and in the wind, by day and by night (TreeKit)."
---

Make **trees or bushes** for the **game's Godot project** with the TreeKit addon: leaves taken out of a scanned tree, limbs that grow looking for light, a solid trunk, and shaders for leaves and bark.

This does **not** plant the forest or draw thousands (PropKit, `/add-props`, which also brings eight trees ready), is **not** grass (GrassKit) and is **no** good for low poly or pixel art.

Load: `godot-vegetation`, `godot-composition-first`.

If `addons/tree_kit/` is not there:

```bash
bash <repo>/install.sh --addon-only /ABS/GODOT_ROOT tree_kit  # <repo>: the clone of the kits (skill godot-kits, §5)
```

Enable **TreeKit**. It takes Blender 4.2 or newer on the machine: if it is not there, ask before installing it. If `godot-studio-workflow` is loaded: orchestrator → tree (this chat if it is 1–3 files; if not, `studio-tech-lead`) → OK → `studio-developer`. No extra subagent.

## 1. Scope

If something is missing, ask in one go:

1. What place it is (jungle, grove, park, scrub) and a reference photo.
2. Are PropKit's eight trees enough? If so, `/add-props`.
3. With the leaves of the kit's example, with scans that the user already has, or downloading one from Poly Haven? Say which ones and how much they weigh, and wait for the OK.
4. How many kinds, how tall, and whether they are seen at night.
5. Which renderer and which kits the game has: PropKit to plant them, GrassKit for the wind, ImpostorKit for far away.

## 2. Plan

Show the file tree before touching the game (`[+]` new, `[~]` changes, `[-]` is deleted), for example:

```
[+] addons/tree_kit/
[+] trees/forest.tres             # TreeRecipe: the species and their numbers
[+] trees/*.glb                   # written by "Grow", with leaves_*.png, bark_*.jpg and the materials
[~] levels/forest/forest.tscn     # where they go
[~] project.godot                 # TreeKit plugin
```

The scans stay out of the game.

## 3. Implement

Follow `godot-vegetation` and `addons/tree_kit/README.md`.

- A person chooses the branches, or you look at the small sheet and say which ones and why.
- First a single tree, seen at eye level; then the rest.
- What changes with the hour (`night`) is written by the game in every material of the trees.

## 4. Done when

- **Check** tells of nothing, or you say why that note is fine.
- `tools/look_at_trees.gd` says OK and you looked at its pictures, by day and by night.
- One bumps into the trunks and not into the bushes.
- The screenshot of the forest is next to the reference photo.
