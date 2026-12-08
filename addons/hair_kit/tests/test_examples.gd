extends "res://addons/hair_kit/tests/hair_test.gd"

## The examples run as a person would see them, with no error: the minimal chibi's 24 locks swing on its
## HairLocks3D, 1 to 5 change the look, W blows the wind and a click shakes the hair; the gallery's fur grows from
## its parents' meshes, its locks find their chains, its cards are HairCardMesh, ← → move along and W blows on every
## head. No node of the kit warns. A game that deleted the examples skips them.

const MINIMAL := "res://addons/hair_kit/examples/minimal/minimal.tscn"
const GALLERY := "res://addons/hair_kit/examples/gallery/gallery.tscn"
const MATERIALS := "res://addons/hair_kit/presets/materials/%s.tres"


## The kit's nodes under `scene`: its HairLocks3D and HairShells3D.
func kit_nodes(scene: Node) -> Array[Node]:
	var found: Array[Node] = []
	for node in scene.find_children("*", "", true, false):
		if node is HairLocks3D or node is HairShells3D:
			found.append(node)
	return found


func warnings_of(nodes: Array[Node]) -> Array[String]:
	var found: Array[String] = []
	for node in nodes:
		for warning in node._get_configuration_warnings():
			found.append("%s: %s" % [node.name, warning])
	return found


## Whether `path` is still in the project (a game may delete the examples).
func here(path: String) -> bool:
	if ResourceLoader.exists(path):
		return true
	check(true, "%s was deleted: skipped" % path.get_file())
	return false


func test_minimal_runs() -> void:
	if not here(MINIMAL):
		return
	logged_errors()
	var scene := (load(MINIMAL) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	await frames(3)
	var logged := logged_errors()
	check(logged <= 0, "it loads and runs with no error: %d" % logged)
	var locks := scene.find_child("HairLocks3D", true, false) as HairLocks3D
	var hair := scene.find_child("Hair", true, false) as MeshInstance3D
	var brows := scene.find_child("Brows", true, false) as MeshInstance3D
	var label := scene.find_child("Label", true, false) as Label
	check(locks.locks.count() == 24 and locks.get_setting_count() == 24, "the chibi's 24 locks: %s" % locks.found)
	check(locks.found.begins_with("24 locks, 96 bones"), "%s" % locks.found)
	check(warnings_of(kit_nodes(scene)).is_empty(), "no warning: %s" % [warnings_of(kit_nodes(scene))])
	check(label.text.contains("24 locks"), "it says so: %s" % label.text)
	check(hair.material_override == load(MATERIALS % "cards_brown"), "it starts on cards")
	var looks := ["physical_brown", "physical_blonde", "physical_salt_pepper", "toon_cards"]
	for index in looks.size():
		scene._unhandled_input(_key((KEY_2 + index) as Key))
		var name: String = looks[index]
		check(hair.material_override == load(MATERIALS % name), "%d: %s" % [index + 2, name])
		check(brows.material_override is ShaderMaterial, "with its brows")
	scene._unhandled_input(_key(KEY_W))
	check(locks.wind != Vector3.ZERO and label.text.contains("wind (on)"), "W: wind: %s" % label.text)
	await frames(2)
	check(locks.external_force != Vector3.ZERO, "it blows on the locks")
	scene._unhandled_input(_key(KEY_W))
	await frames(2)
	check(locks.external_force == Vector3.ZERO, "W again: calm")
	scene._unhandled_input(_click())
	await frames(1)
	check(locks.external_force.y > 0.0, "a click tosses the hair: %s" % locks.external_force)
	scene.queue_free()
	await frames(1)
	logged = logged_errors()
	check(logged <= 0, "and goes with no error: %d" % logged)


func test_gallery_runs() -> void:
	if not here(GALLERY):
		return
	logged_errors()
	var scene := (load(GALLERY) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	await frames(3)
	var logged := logged_errors()
	check(logged <= 0, "it loads and runs with no error: %d" % logged)
	var nodes := kit_nodes(scene)
	check(warnings_of(nodes).is_empty(), "no warning: %s" % [warnings_of(nodes)])
	var shells := 0
	var locks: Array[String] = []
	for node in nodes:
		if node is HairShells3D:
			var fur := node as HairShells3D
			var parent := fur.get_parent() as MeshInstance3D
			shells += 1
			check(
				fur.mesh != null and vertex_count(fur.mesh) == vertex_count(parent.mesh) * fur.shells,
				"%s: %d copies of its parent's mesh" % [scene.get_path_to(fur), fur.shells]
			)
		elif node is HairLocks3D:
			var lock_node := node as HairLocks3D
			locks.append("%s %d" % [scene.get_path_to(lock_node).get_name(0), lock_node.locks.count()])
	check(shells == 4, "fur on the teddy and three balls: %d" % shells)
	check(locks == ["BobBangs 24", "Ponytail 6", "Braid 1", "Toon 24"], "each head's locks: %s" % [locks])
	var cards := 0
	for card in scene.get_node("Cards").get_children():
		var mesh := (card as MeshInstance3D).mesh
		if mesh is HairCardMesh and vertex_count(mesh) > 0:
			cards += 1
	check(cards == 6, "six cards made in Godot: %d" % cards)
	var label := scene.find_child("Label", true, false) as Label
	scene._unhandled_input(_key(KEY_RIGHT))
	check(label.text.begins_with("2. Ponytail"), "→: the next: %s" % label.text)
	scene._unhandled_input(_key(KEY_LEFT))
	scene._unhandled_input(_key(KEY_LEFT))
	check(label.text.begins_with("7. HairCardMesh"), "← from the first: the last: %s" % label.text)
	scene._unhandled_input(_key(KEY_W))
	var blowing := true
	for node in nodes:
		if node is HairLocks3D:
			blowing = blowing and (node as HairLocks3D).wind != Vector3.ZERO
	check(blowing and label.text.contains("wind (on)"), "W: wind on every head")
	scene.queue_free()
	await frames(1)
	logged = logged_errors()
	check(logged <= 0, "and goes with no error: %d" % logged)


func _key(code: Key) -> InputEventKey:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	return key


func _click() -> InputEventMouseButton:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	return click
