# treekit_lab

- **Qué es:** un proyecto Godot chico que corre el ejemplo, los tests y los chequeos de TreeKit sin un juego. `addons/tree_kit` es un symlink a la copia canónica del kit.
- **La primera vez**, importá: `godot --headless --path treekit_lab --import`.
- **Tests:** `godot --headless --path treekit_lab --script res://addons/tree_kit/tests/tree_test_runner.gd` → `TREEKIT TESTS PASS (13)`.
- **El programa**, de punta a punta, con un escaneo de juguete que arma él mismo: `blender -b --factory-startup -P treekit_lab/checks/program_check.py` → `PROGRAM CHECK PASS`.
- **Los shaders**, dibujados en una ventana chica (cómo se mueve el árbol, la noche, y qué lado de la hoja se ilumina): `godot --path treekit_lab --rendering-method forward_plus --fixed-fps 60 --script res://checks/tree_check.gd` → `TREEKIT CHECK PASS`. Igual con `gl_compatibility` y `mobile`.
- **El editor:** `godot --headless --editor --path treekit_lab -- --treekit-editor-check` → `TREEKIT EDITOR CHECK PASS`.
- **Mirarlo:** `godot --path treekit_lab --script res://probe/look.gd -- <foto.jpg>`.
- **El ejemplo** se rehace con `tools/make_examples.gd` (las hojas y los árboles, desde `tree_small_02` de Poly Haven, que no está en el repo) y `tools/make_example_scene.gd` (la escena). Entre uno y otro, importá.
