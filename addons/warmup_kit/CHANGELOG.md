# WarmupKit changes

## 0.1.2

- **The example's flash looks the same on the web.** `examples/minimal/burst_flash.gdshader` brightens its colour in linear: in Compatibility (the web's renderer), which takes colours as they are, the flash came out darker. Forward+ and Mobile draw exactly as before.

Nothing to update in your project.

## 0.1.1

- **No error from particles in a copy.** A copy turned its particles on before it was in the tree, and a CPUParticles3D then asks for its global transform: Godot printed «Condition "!is_inside_tree()" is true» once per copy, dozens of times per Warmup (found by the Agsy runner). Now particles start emitting as the copy enters the tree.

Nothing to update in your project.

## 0.1.0

First version:

- `Warmup` (Node): draws once, behind a loading screen, what a level shows later, so the first time it appears in play there is no hitch while its shader compiles.
  - What: `scenes`, `materials`, `environments`, and `scan` (on by default), which finds the scenes, materials and environments in your scripts' exports, follows them into your own resource types and into the scenes they name, and takes the nodes that start hidden or do not emit. It leaves out the kit's own nodes and a scene with its own Warmup (another level).
  - Where: 3D copies in front of the camera, in a grid that fits what it sees (a camera of its own when the level has none yet); each 2D copy on the level's canvas and on a layer under the screen; each environment on the camera for a batch.
  - How long: `per_batch` at a time, `frames_per_batch` frames each, and the whole list again while a pass had a slow frame (`max_passes`, 3): a driver can drop the frame after a long compile, and a batch drawn then never compiled.
  - `progressed(ratio)` and `finished`; `start()` (or `auto_start`), and `start()` again warms everything again. It keeps going while the tree is paused, and finishes at once without a display (a dedicated server, headless tests).
  - Editor: warnings (nothing to warm, no screen, a sky or fog material) and a **List what it warms** button.
- `WarmupScreen` (CanvasLayer, `warmup_screen.tscn`): a bar and what it is doing. `change_scene(tree, path)` covers a scene change: it is drawn first (`frames_before_load`), loads the scene on a thread, swaps it, and hands itself to the new scene's Warmup (or closes); `failed(path)` when the scene does not load; a second call while one is on its way returns that screen. `show_progress` and `close` for your own load. Make an inherited scene for your look.
- `WarmupGhost`: a copy of what a scene, a material or a node draws, rebuilt from the saved scene (inherited and placed scenes too) without instancing it. Only the classes that draw are copied, shown at full alpha; scripts, physics, sound, video, timers, cameras and animation players are not.
- `WarmupPlan`: the list of what to warm, each once, given in batches. A hidden node the level frees before its turn is skipped (it counts as given), so a level that frees nodes while it warms does not stop the load.
- Example `examples/minimal` (a menu and a level with a burst), `warmupkit_lab` with its tests, an editor check and `run/stutter.sh`, which measures the hitch with a window: on Compatibility 225–334 ms cold and 3–8 ms warmed (an idle frame); on Forward+ no pipeline compiled during play once warmed.
