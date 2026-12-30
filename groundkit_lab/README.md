# groundkit_lab

- **What:** a small Godot project, in Forward+, that runs GroundKit's example and tests without any game.
- **Not:** a game. `addons/ground_kit` is a symlink to the kit's own copy.
- **Talks to:** nothing else. The tests put their own grounds and walkers in the tree.
- **Check:** `godot --headless --path groundkit_lab --script res://addons/ground_kit/tests/ground_test_runner.gd` → `GROUNDKIT TESTS PASS (n)`. The first time, import once before (`godot --headless --path groundkit_lab --import`). Some tests look at what is drawn (that the mark shows up, that the front of the footprint goes ahead, that a puddle reflects a wall): they check something only without `--headless`, with a window.
- **Editor check:** `godot --headless --editor --path groundkit_lab -- --groundkit-editor-check` → `GROUNDKIT EDITOR CHECK PASS (n)`. The `editor_check` plugin acts only with that argument. It opens a copy of the example, changes the layers and the detail as the inspector does, undoes, saves, and checks that what the node builds does not stay in the scene.
- **Picture:** `godot --path groundkit_lab --resolution 1280x720 --script res://probe/shot.gd -- <folder> 9` saves the example at 9 seconds. With `from=x,y,z to=x,y,z` it looks from somewhere else.
- **The wave:** `godot --path groundkit_lab --script res://checks/wave_check.gd` (and with `--rendering-method mobile`) → `GROUND WAVE CHECK PASS`. It needs a window. The ground goes up as much as the wave says where the crest is, even with the node moved and turned; a tall crest close by, seen from below, has no holes; once it is over, the frame is the one of before.
- **The rain:** `godot --path groundkit_lab --script res://checks/rain_check.gd` (and with `--rendering-method mobile`) → `GROUND RAIN CHECK PASS`. It needs a window. The harder it rains the more the water changes, what it reflects too; the dry ground and what is far stay as they were; when it stops, the frame is the one of before. With a folder after `--`, it saves the pictures.
- **Play:** open the project. F5 runs `surfaces`: mud, sand and snow, with two walkers. A click leaves a round mark.
