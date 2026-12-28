# impostorkit_lab

- **What it is:** a small Godot project, in Forward+, that runs ImpostorKit's example and tests without any game.
- **What it is not:** a game. `addons/impostor_kit` is a symlink to the kit's canonical copy.
- **Who talks to whom:** nobody else. The tests build their own models.
- **Verify:** `godot --resolution 64x64 --path impostorkit_lab --script res://addons/impostor_kit/tests/impostor_test_runner.gd` → `IMPOSTORKIT TESTS PASS (n)`. The first time, import once before (`godot --headless --path impostorkit_lab --import`). With `--headless` it also prints PASS, but the tests that look at what is drawn check nothing.
- **Play:** open the project. F5 runs `minimal`: a tree and a house beside their photos, and 4000 behind. The photos are taken when it starts.
