# graphkit_lab

- **What:** a small Godot project that runs GraphKit's example and tests without any game.
- **Not:** a game. `addons/graph_kit` is a symlink to the kit's own copy.
- **Talks to:** nothing else. The tests build their own graphs (a dialogue, a tree, roads with a toll, one-way streets) and `test_nodes` puts the nodes in the tree.
- **Check:** `godot --headless --path graphkit_lab --script res://addons/graph_kit/tests/graph_test_runner.gd` → `GRAPHKIT TESTS PASS (n)`. The first time, import once before (`godot --headless --path graphkit_lab --import`).
- **Editor check:** `godot --headless --editor --path graphkit_lab -- --graphkit-editor-check` → `GRAPHKIT EDITOR CHECK PASS (n)`. The `editor_check` plugin acts only with that argument. It opens a copy of the example, changes the seed and the number of points as the inspector does, undoes, saves, and checks that the copies the node makes do not stay in the scene.
- **Play:** open the project. F5 runs `minimal`: **New** makes another graph and **Change** closes a link and opens another.
