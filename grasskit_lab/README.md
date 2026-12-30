# grasskit_lab

- **What**: a small Godot project that runs GrassKit's examples and tests without any game.
- **Not**: a game. `addons/grass_kit` is a symlink to the kit's own copy.
- **Talks to**: nothing else. The tests build their own scenes; `test_examples` plays the examples (`minimal_3d`, `grass_3d`, `wind_3d`, `stains_3d`, `crown_3d`) through their own keys and methods.
- **Check**: `godot --headless --path grasskit_lab --script res://addons/grass_kit/tests/grass_test_runner.gd` gives `GRASSKIT TESTS PASS (n)`.
  - One file: `-- --only=test_field`.
  - After adding a script with a new `class_name`, import once first: `godot --headless --path grasskit_lab --import`.
- **Editor check**: `GRASSKIT_EDITOR_CHECK=1 godot --headless --editor --path grasskit_lab` drives a real editor the way a person does and prints `EDITOR CHECK PASS`:
  - the grass around the 3D view, the flat-ground warning, Bake ground and its undo;
  - selecting the field, painting with the mouse (Ctrl erases), undo and redo, the keys, saving the scene;
  - the Kind brush, the menu's Fill and Clear;
  - the area's and a clearing's handles;
  - a new field setting itself up, a quality preset button;
  - **Fit crown** in the inspector of a tree with a crown material: fits, undoes, redoes, saves; the crown is drawn while it is selected;
  - a `.glb` imported with **Use External** to a crown material and instanced: **Fit crown** on its root fits the leaves inside and draws their rings in their own colour, in front of the leaves; undone, the inspector says there is no crown and the rings go; it saves; a crown material saved inside an instanced scene is left alone, and the inspector says why;
  - a mesh `.tres` with its crown material inside is fitted and saved in that file; two trees selected together get one **Fit crown**.

  It works on a copy of the example in `scratch/editor_check/` (the addon's files stay as they are). The lab's own plugin `addons/grasskit_editor_check` does it; it does nothing without that variable.
  - `GRASSKIT_EDITOR_SHOTS=<folder> godot --editor --path grasskit_lab` (with a window) saves what the 3D view shows, and the whole editor while a brush is up.
- **Ground-colour bake** (it renders, so it needs a window): `godot --path grasskit_lab --script res://checks/bake_color_check.gd` (and with `--rendering-method gl_compatibility`) prints `BAKE COLOR CHECK PASS`; `BAKE_COLOR_PNG=<file>` saves the image.
- **Colour in every renderer** (it renders, so it needs a window): `godot --path grasskit_lab --script res://checks/sway_color_check.gd` (and with `--rendering-method gl_compatibility` or `mobile`) prints `SWAY COLOR CHECK PASS`. It sets `sway_leaves` (recoloured) and `sway_solid` (with moss) beside a StandardMaterial3D of the colour they should give, in the same light, and the two must read the same; it also draws the wind particles so their shader compiles. `SWAY_COLOR_PNG=<file>` saves the frame. With the shaders of 0.3.0 it fails in Compatibility.
- **The crown** (it renders, so it needs a window): `godot --path grasskit_lab --script res://checks/crown_check.gd` (and with `--rendering-method gl_compatibility` or `mobile`) prints `CROWN CHECK PASS`. A card showing its front and one showing its back are lit the same, and so are two cards tilted the mirror way at the crown's rim; a leaf inside and one at the rim are tinted by `crown_inner` against `crown_outer`; a card moved after the crown is read keeps the light of where it rests; the example's crown of cards has the sun's side light and looks less mottled. `CROWN_PNG=<folder>` saves the frames and `CROWN_SHOTS=<folder>` the example before and after (`crown_before.png`, `crown_after.png`).
- **The crown by clumps** (it renders, so it needs a window, which may be covered): `godot --path grasskit_lab --script res://checks/crown_bake_check.gd` (and with `--rendering-method gl_compatibility` or `mobile`) prints `CROWN BAKE CHECK PASS`. A card showing its front and one showing its back, with the normal of their clump, are lit the same by the two leaf shaders, on the side of the light and on the other.
- **The stains** (it renders, so it needs a window): `godot --path grasskit_lab --script res://checks/stain_check.gd` (and with `--rendering-method gl_compatibility` or `mobile`) prints `STAIN CHECK PASS`. On bare ground a stain gives the colour of a StandardMaterial3D of that colour; on the grass, its middle takes its colour and no pixel changes beyond it; a long one lies ahead of where it hit; with other texels or the node somewhere else, the stain stays where it was; `clear()` gives back the frame of before. `STAIN_PNG=<folder>` saves the frames and the example with every substance of `stains/` (`stains.png`).
- **The wave** (it renders, so it needs a window): `godot --path grasskit_lab --script res://checks/wave_check.gd` (and with `--rendering-method gl_compatibility` or `mobile`) prints `WAVE CHECK PASS`. The grass and a post with no sway go up as much as the wave says where the crest is, and nothing does farther away; a post leans away from it; once it is over, the frame is the one of before. `WAVE_PNG=<file>` saves the frame of the wave.
- **Shader globals**: `project.godot` declares GrassKit's (as the plugin does), so the example's ground shader compiles from the start.
- **Play**: open the project. F5 runs `grass_3d`; `godot --rendering-method gl_compatibility --path grasskit_lab` runs it in Compatibility.
