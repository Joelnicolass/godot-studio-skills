# treekit_lab

- **What it is:** a small Godot project that runs the example, the tests and the checks of TreeKit with no game. `addons/tree_kit` is a symlink to the kit's canonical copy.
- **The first time**, import: `godot --headless --path treekit_lab --import`.
- **Tests:** `godot --headless --path treekit_lab --script res://addons/tree_kit/tests/tree_test_runner.gd` → `TREEKIT TESTS PASS (15)`.
- **The program**, end to end, with a toy scan that it makes itself: `blender -b --factory-startup -P treekit_lab/checks/program_check.py` → `PROGRAM CHECK PASS`.
- **The shaders**, drawn in a small window (how the tree moves, the night, and which side of the leaf is lit): `godot --path treekit_lab --rendering-method forward_plus --fixed-fps 60 --script res://checks/tree_check.gd` → `TREEKIT CHECK PASS`. The same with `gl_compatibility` and `mobile`.
- **The editor:** `godot --headless --editor --path treekit_lab -- --treekit-editor-check` → `TREEKIT EDITOR CHECK PASS`.
- **Looking at it:** `godot --path treekit_lab --script res://probe/look.gd -- <picture.jpg>`.
- **The example** is made again with `tools/make_examples.gd` (the leaves and the trees, from Poly Haven's `tree_small_02`, which is not in the repo) and `tools/make_example_scene.gd` (the scene). Import between one and the other.
