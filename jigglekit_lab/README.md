# jigglekit_lab

- **What it is:** a small Godot project that runs JiggleKit's example, tests, editor check and screenshot probe with no game.
- **What it is not:** a game. `addons/jiggle_kit` is a symlink to the kit's canonical copy. It uses the Compatibility renderer, the one a web build gets.
- **Who talks to whom:** nobody else. The tests build their own meshes and Jiggle3D nodes, step the lattice with fixed frames and read what was written to the materials, without a display.
- **Verify:** `godot --headless --path jigglekit_lab --script res://addons/jiggle_kit/tests/jiggle_test_runner.gd` → `JIGGLEKIT TESTS PASS (n)`. The first time, import once before (`godot --headless --path jigglekit_lab --import`). The project has GDScript's strict warnings on (`untyped_declaration` and `unsafe_*`).
- **Install in an empty project:** create a folder with a minimal `project.godot`, run `./install.sh --addon-only <folder> jiggle_kit` from the repo root, import (`godot --headless --path <folder> --import`) and run the kit's tests there (`--script res://addons/jiggle_kit/tests/jiggle_test_runner.gd`). It must give the same `PASS`.
- **Play:** open the project and press F5: the walker walks, turns and hops, its hat swings and stays off its head, its ears curl in a turn; Space hops, and a click on the jelly wobbles it there.
- **Look at it:** `godot --path jigglekit_lab --script res://probe/shot.gd -- <out_dir> [seconds...]` opens the example in a 960 × 540 window and saves a screenshot at each moment (0.5, 1, 1.6 and 2.2 s by default). It prints `JIGGLE SHOT <file>` per screenshot and the largest offset of each Jiggle3D's lattice. Add `--rendering-method forward_plus` (or `mobile`) to look at Forward+ (or Mobile). Checked on a Mac: Compatibility (OpenGL), Forward+ and Mobile (Metal), the bend, its normals and the head ball, with no shader errors.
- **On the web:** export the example with a Web preset (Compatibility), serve it and open it in a browser with the tab in front (a hidden tab gets few frames, and its long frames are simulated shorter, so it looks slower). Checked in WebGL 2: the same bend, no shader errors.
- **Editor check:** `godot --headless --editor --path jigglekit_lab -- --jigglekit-editor-check` → `JIGGLEKIT EDITOR CHECK PASS (n)`.
  - The `editor_check` plugin only acts with that argument; without it, the lab opens normally.
  - It checks that `Jiggle3D`, `JiggleSphere3D` and `JiggleProfile` are classes with their icons, opens `minimal.tscn` (no warnings, nothing runs in the editor, every material as in the file, the lattice drawn by the gizmo).
  - Through the inspector: its fields and the **Wobble** button; holding the hat at the top (the gizmo's held layer moves up) and a lattice too big (a warning), each undone with the shortcut.
  - **Wobble** shakes the hat for a few seconds through the RenderingServer only: a copy saved meanwhile carries no override and no jiggle value; then it stops, rests and lets go of its copies. A new lattice while it wobbles stops it (undone with the shortcut).
  - A JiggleSphere3D's **Fit to parent mesh** takes the head's radius, and the shortcut undoes it in one step.
  - It never saves the example: it saves a copy in `editor_check/tmp`, checks it and deletes it. At the end it checks that the example on disk did not change.
