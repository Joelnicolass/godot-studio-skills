---
name: godot-testing
description: >-
  Test Godot 4 projects with GUT (GDScript) or GdUnit4 (C#) and run them in CI
  (GitHub Actions: gdformat, gdlint, headless import, and GUT). Use when
  writing unit tests, scene tests, Resource, signal, pure-rule, or RefCounted
  pure-core tests, when setting up headless CI, or when choosing a Godot test
  runner. Also for memory leaks (counting objects, weakref), a scene that
  measures with no window, and reading the log and memory on a phone (iOS,
  Android).
---

# Godot — tests and CI

Do not invent a runner. Detect the one already there (GUT, GdUnit4, repo script). If there is none and the user asked for tests: **GUT** for GDScript, **GdUnit4** if the project is C#. Do not install a framework without saying so.

Architecture: [godot-layered-architecture](../godot-layered-architecture/SKILL.md). Composition: [godot-composition-first](../godot-composition-first/SKILL.md). Lint and type warnings: [godot-code-quality](../godot-code-quality/SKILL.md).

## What to test

| Layer | How |
|------|------|
| Pure rules (`class_name` + `static func`) and a node's pure core (`RefCounted`, next to the node) | `MyRule.new()` or the static call. No scene, no autoloads. This is the first batch |
| Type Resource | Construct the Resource or load the `.tres`; do not mutate the shared asset |
| Node / component | Add it as a child of the test with `add_child_autofree`. Test signals |
| What runs in a loop (a bot's decisions, a day cycle, notices that come and go) | Count the objects before and after N rounds, and a `weakref` of what must be freed ([below](#what-runs-in-a-loop-does-not-grow)) |
| Feel / camera / juicy | Annotated playtest. A green unit test does not prove it feels right |

No filler tests. Each test must **fail** if an acceptance criterion breaks.

## GUT (GDScript)

- **Install:** "GUT - Godot Unit Testing" from the Asset Library, or a release of [bitwes/Gut](https://github.com/bitwes/Gut/releases). GUT 9.x is for Godot 4; pick the release whose notes name your Godot version. Enable the plugin.
- **Folders:** `res://test/unit/` (fast, pure rules) and `res://test/integration/` (scenes). Files `test_*.gd`, `extends GutTest`, functions `test_*`.
- `before_each` / `after_each` per test; `before_all` / `after_all` per script.
- Nodes: `add_child_autofree(scene.instantiate())`; `assert_no_new_orphans()` when you suspect leaks.
- Signals: `watch_signals(node)` and `assert_signal_emitted(node, "died")`.
- Input: GUT helpers (`GutInputSender`), and **clear** them in teardown.
- `test/` and `addons/gut/` stay out of the export (the preset's exclude filter).
- Default options in `res://.gutconfig.json`; command-line options override them.

```bash
# From the project root (where project.godot is)
godot --headless --path "$PWD" --import      # clean checkout: builds the class_name cache
godot --headless --path "$PWD" -s addons/gut/gut_cmdln.gd \
  -gdir=res://test/unit -ginclude_subdirs -gexit
```

It returns `0` if everything passes and `1` if anything fails: CI relies on that code. `-gjunit_xml_file=<path>` writes a JUnit report. Paste the real output.

## What runs in a loop does not grow

A leak breaks no rules test: it grows little by little until the phone closes the game. Everything that runs over and over gets a test that counts:

```gdscript
func test_thirty_decisions_leave_nothing_behind() -> void:
	var bot := TurnBot.new(rules)
	for i in 5:
		bot.decide()  # warm-up: caches and first allocations
	var before := Performance.get_monitor(Performance.OBJECT_COUNT)
	for i in 30:
		bot.decide()
	var grown := Performance.get_monitor(Performance.OBJECT_COUNT) - before
	assert_lt(grown, 300.0, "30 decisions keep at most a few objects (%d)" % grown)


func test_a_finished_match_is_freed() -> void:
	var rules := MatchRules.new()
	var ref: WeakRef = weakref(rules)
	rules.play_to_end()
	rules = null
	assert_null(ref.get_ref(), "nothing keeps a finished match alive")
```

- `OBJECT_COUNT` counts the whole process: the cap is loose (not zero) and the warm-up rounds go before measuring.
- A `RefCounted` cycle does not show in `assert_no_new_orphans()`, which counts nodes: you need the count or the `weakref`. How to break the cycle: [godot-code-quality](../godot-code-quality/SKILL.md) §4.
- For a whole match, a scene in `debug/` that plays on its own and prints the objects, the memory and the frame time every N frames, run with no window:

  ```gdscript
  extends Node
  ## Prints objects, memory and frame time every `every_frames` frames.
  ## What runs in a loop must stay flat.

  @export_range(1, 6000, 1, "suffix:frames") var every_frames := 120

  var _frames := 0


  func _process(_delta: float) -> void:
  	_frames += 1
  	if _frames % every_frames != 0:
  		return
  	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
  	var memory_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
  	var frame_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
  	print("soak frame=%d objects=%d mem_mb=%.1f ms=%.2f" % [_frames, objects, memory_mb, frame_ms])
  ```

  ```bash
  godot --headless --path "$PWD" res://debug/soak.tscn --quit-after 3600
  ```

  After the first seconds, objects and memory stay flat. `MEMORY_STATIC` only exists in a debug build, and with no window the frame time is the scripts', not the GPU's.

## On the phone

A mobile game is measured on the phone: the PC shows neither the device's memory nor its heat.

- **The log.** `debug/file_logging/enable_file_logging` is off outside the PC: turn it on for test builds (with a `.mobile` override). The log is at `user://logs/godot.log` (`debug/file_logging/log_path`).
  - iOS: `user://` is the app's `Documents` folder.

    ```bash
    xcrun devicectl device copy from --device <udid> --domain-type appDataContainer \
      --domain-identifier <bundle-id> --source Documents/logs --destination ./phone_logs
    ```

  - Android: `adb logcat -s godot` while it runs.
- **iOS closes it with no crash log** (signal 9; with Xcode attached, `EXC_RESOURCE RESOURCE_TYPE_MEMORY`): it is almost always memory (jetsam), not an exception. Do not look for an error: watch Xcode's memory gauge (Debug navigator) while you play. Without Xcode, it is logged as a `JetsamEvent` in Settings › Privacy & Security › Analytics & Improvements › Analytics Data. Memory that goes up and never down is a leak: find it with the count above.
- The same numbers as the `debug/` scene (objects, memory, ms per frame) in the phone's log tell whether it grows there too.
- **A hitch only the first time something appears** (an effect, a bullet, an enemy), worst on the web: it is its shader compiling, not a leak. WarmupKit (`godot-warmup-kit`) draws it once behind a loading screen; its lab measures the longest frame cold and warmed (`warmupkit_lab/run/stutter.sh`).

## GdUnit4 (C#)

- Use the project’s GdUnit4 runner: scene runner and `simulate_action_*` per its API.
- Do not mix GUT and GdUnit4 in the same title without a reason.

## CI (GitHub Actions)

One workflow that runs, on every push and PR, the same thing you run by hand: format, lint, import, and tests. Pin the project's exact Godot version.

```yaml
# .github/workflows/godot-checks.yml
name: Godot checks
on: [push, pull_request]

jobs:
  checks:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-python@v5
        with:
          python-version: "3.12"
      - run: pip install "gdtoolkit==4.*"
      - run: gdformat --check scenes test
      - run: gdlint scenes test
      - uses: chickensoft-games/setup-godot@v2
        with:
          version: 4.x.y          # the project's exact version
          use-dotnet: false
          include-templates: false
      - run: godot --headless --path "$PWD" --import
      - run: godot --headless --path "$PWD" -s addons/gut/gut_cmdln.gd -gdir=res://test/unit -ginclude_subdirs -gexit
```

- Match the folders to the project's, and set `working-directory` if the game lives in a subfolder.
- In an older project with many lint findings, the existing code can run with `continue-on-error: true` until the `gdformat` pass. Tests and new code block from day one.
- `npm test` and TS typechecks do not apply.

## Anti-patterns

- Installing GUT “just in case” in a game the user did not want tests for.
- Testing the whole `.tscn` for a sum that lives in a pure rule.
- Leaving nodes without free.
- Something that runs in a loop (a bot, a day cycle) with no test that it does not grow.
- Claiming feel coverage with an `assert_eq` on a shader float.
- A CI that runs something different from what you run by hand.
