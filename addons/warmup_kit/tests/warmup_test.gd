extends RefCounted

## Base of every WarmupKit test file: `check(cond, what)` records one result. The runner calls each `test_*` method.
## The builders make a game's scenes in the test: scripts that say when they run (`RAN`), and packed scenes.

## Set on the Engine by a test script's `_init`: a ghost built while it is cleared must leave it cleared.
const RAN := &"warmup_test_ran"

var fails: int = 0
var passes: int = 0
var tree: SceneTree


func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("  FAIL %s" % what)


## A script made in the test, like one of the game's. `body` goes after `extends <base>` and an `_init` that marks
## `RAN` on the Engine.
func make_script(base: String, body: String = "") -> GDScript:
	var script := GDScript.new()
	script.source_code = (
		'extends %s\n\n\nfunc _init() -> void:\n\tEngine.set_meta(&"%s", true)\n\n\n%s\n' % [base, RAN, body]
	)
	script.reload()
	return script


## Packs `root` and everything under it as a scene (the owners set, the inside of placed scenes kept as theirs),
## then frees the nodes.
func pack(root: Node) -> PackedScene:
	_own(root, root)
	var scene := PackedScene.new()
	scene.pack(root)
	root.free()
	return scene


## Saves `scene` to `path` and loads it back, so placing it makes a scene instance (as from the editor).
func saved(scene: PackedScene, path: String) -> PackedScene:
	ResourceSaver.save(scene, path)
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene


## True when no node under `node` (itself too) has a script.
func scriptless(node: Node) -> bool:
	if node.get_script() != null:
		return false
	for child in node.get_children():
		if not scriptless(child):
			return false
	return true


func frames(count: int) -> void:
	for i in count:
		await tree.process_frame


func _own(node: Node, owner: Node) -> void:
	for child in node.get_children():
		child.owner = owner
		if child.scene_file_path.is_empty():
			_own(child, owner)
