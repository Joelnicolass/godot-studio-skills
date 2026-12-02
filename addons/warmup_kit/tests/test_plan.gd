extends "res://addons/warmup_kit/tests/warmup_test.gd"

## WarmupPlan: what to warm, each thing once, and how far it got. `scan` finds the scenes and materials a game's
## exports point to (also inside its own resource types and inside the scenes they name) and the nodes that start
## hidden, but not what is already on screen.


func test_scan_finds_what_the_exports_point_to() -> void:
	var impact := pack(_mesh_scene("Impact"))
	var bullet_root := Node3D.new()
	bullet_root.name = "Bullet"
	bullet_root.set_script(make_script("Node3D", "@export var impact: PackedScene"))
	bullet_root.set(&"impact", impact)
	var trail := MeshInstance3D.new()
	trail.name = "Trail"
	trail.mesh = BoxMesh.new()
	var trail_material := StandardMaterial3D.new()
	trail.material_override = trail_material
	bullet_root.add_child(trail)
	var bullet := pack(bullet_root)
	var wave_a := pack(_mesh_scene("WaveA"))
	var wave_b := pack(_mesh_scene("WaveB"))
	var flash := StandardMaterial3D.new()
	var kind_script := GDScript.new()
	kind_script.source_code = "extends Resource\n\n@export var scene: PackedScene\n@export var hit: Material\n"
	kind_script.reload()
	var kind := Resource.new()
	kind.set_script(kind_script)
	var kind_scene := pack(_mesh_scene("Kind"))
	var hit := CanvasItemMaterial.new()
	kind.set(&"scene", kind_scene)
	kind.set(&"hit", hit)

	var level := Node3D.new()
	level.name = "Level"
	var spawner := Node3D.new()
	spawner.name = "Spawner"
	spawner.set_script(
		make_script(
			"Node3D",
			(
				"@export var bullet: PackedScene\n@export var waves: Array[PackedScene] = []\n"
				+ "@export var flash: Material\n@export var kind: Resource\n@export var count := 3"
			)
		)
	)
	spawner.set(&"bullet", bullet)
	var waves: Array[PackedScene] = [wave_a, wave_b, wave_a]
	spawner.set(&"waves", waves)
	spawner.set(&"flash", flash)
	spawner.set(&"kind", kind)
	level.add_child(spawner)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "Floor"
	floor_mesh.mesh = PlaneMesh.new()
	var floor_material := StandardMaterial3D.new()
	floor_mesh.material_override = floor_material
	level.add_child(floor_mesh)
	tree.root.add_child(level)

	var plan := WarmupPlan.new()
	plan.scan(level)
	var found := plan.items()
	check(found.has(bullet), "the scene of an export")
	check(found.has(impact), "a scene that scene's own script points to")
	check(found.has(wave_a) and found.has(wave_b), "each scene of an Array[PackedScene]")
	check(found.count(wave_a) == 1, "each once, even when named twice")
	check(found.has(flash), "a material of an export")
	check(found.has(kind_scene) and found.has(hit), "the scene and material of a resource of the game's type")
	check(not found.has(floor_material), "not a material already on screen")
	check(not found.has(trail_material), "nor a material the scene's own ghost draws")
	check(plan.size() == 7, "seven in all (%d)" % plan.size())
	level.free()


func test_scan_takes_the_nodes_that_start_hidden() -> void:
	var level := Node3D.new()
	level.name = "Level"
	var shown := MeshInstance3D.new()
	shown.name = "Shown"
	shown.mesh = BoxMesh.new()
	level.add_child(shown)
	var hidden := MeshInstance3D.new()
	hidden.name = "Hidden"
	hidden.mesh = BoxMesh.new()
	hidden.visible = false
	level.add_child(hidden)
	var menu := Control.new()
	menu.name = "Menu"
	menu.visible = false
	level.add_child(menu)
	var title := Label.new()
	title.name = "Title"
	menu.add_child(title)
	var smoke := GPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.emitting = false
	level.add_child(smoke)
	tree.root.add_child(level)
	var plan := WarmupPlan.new()
	plan.scan(level)
	var found := plan.items()
	check(found.has(hidden), "a hidden mesh")
	check(found.has(title), "what paints under a hidden parent")
	check(found.has(smoke), "particles that do not emit yet")
	check(not found.has(shown), "not what shows already")
	check(not found.has(menu), "not a node that only holds others")
	level.free()


func test_scan_follows_each_scene_once() -> void:
	var a_root := Node3D.new()
	a_root.name = "A"
	a_root.set_script(make_script("Node3D", "@export var next: PackedScene"))
	var a := pack(a_root)
	var b_root := Node3D.new()
	b_root.name = "B"
	b_root.set_script(make_script("Node3D", "@export var next: PackedScene"))
	b_root.set(&"next", a)
	var b := pack(b_root)
	var holder := Node.new()
	holder.set_script(make_script("Node", "@export var first: PackedScene\n@export var second: PackedScene"))
	holder.set(&"first", a)
	holder.set(&"second", b)
	tree.root.add_child(holder)
	var plan := WarmupPlan.new()
	plan.scan(holder)
	check(plan.size() == 2, "each scene once, and the scan ends (%d)" % plan.size())
	holder.free()


func test_it_gives_its_items_in_batches() -> void:
	var plan := WarmupPlan.new()
	check(plan.progress() == 1.0 and plan.is_done(), "empty: done")
	var materials: Array[Material] = []
	for i in 5:
		materials.append(StandardMaterial3D.new())
		plan.add_material(materials[i])
	plan.add_material(materials[0])
	var sky := ShaderMaterial.new()
	sky.shader = Shader.new()
	sky.shader.code = "shader_type sky;\n"
	plan.add_material(sky)
	check(plan.size() == 5, "a second add and a sky material are left out (%d)" % plan.size())
	check(plan.progress() == 0.0 and not plan.is_done(), "nothing given yet")
	var first := plan.next(2)
	check(first.size() == 2 and first[0] == materials[0], "the first two, in order")
	check(is_equal_approx(plan.progress(), 0.4), "two of five")
	plan.next(2)
	var last := plan.next(2)
	check(last.size() == 1 and plan.is_done() and plan.progress() == 1.0, "the last one, and done")
	check(plan.next(2).is_empty(), "nothing after the end")
	plan.rewind()
	check(plan.taken() == 0 and plan.size() == 5, "rewind gives them again")
	plan.clear()
	check(plan.size() == 0, "clear forgets them")
	plan.add_scene(null)
	check(plan.size() == 0, "no null")


func _mesh_scene(scene_name: String) -> Node3D:
	var root := Node3D.new()
	root.name = scene_name
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = BoxMesh.new()
	root.add_child(mesh)
	return root


func test_scan_skips_the_kit_and_other_levels_and_takes_environments() -> void:
	var other_level := Node3D.new()
	other_level.name = "OtherLevel"
	var other_warmup := Warmup.new()
	other_warmup.name = "Warmup"
	other_level.add_child(other_warmup)
	other_level.add_child(_mesh_scene("Rock"))
	var next_level := pack(other_level)
	var level := Node3D.new()
	level.name = "Level"
	var doors := Node3D.new()
	doors.name = "Doors"
	doors.set_script(make_script("Node3D", "@export var next_level: PackedScene\n@export var night: Environment"))
	doors.set(&"next_level", next_level)
	var night := Environment.new()
	doors.set(&"night", night)
	level.add_child(doors)
	var warmup := Warmup.new()
	warmup.name = "Warmup"
	warmup.auto_start = false
	warmup.screen = load("res://addons/warmup_kit/screen/warmup_screen.tscn") as PackedScene
	level.add_child(warmup)
	tree.root.add_child(level)
	var plan := WarmupPlan.new()
	plan.scan(level)
	check(not plan.items().has(warmup.screen), "not the Warmup's own screen")
	check(not plan.items().has(next_level), "not a scene with its own Warmup (another level)")
	check(plan.items().has(night), "an environment of an export")
	check(plan.size() == 1, "only that (%d)" % plan.size())
	level.free()


func test_a_hidden_node_freed_before_its_turn_is_skipped() -> void:
	var level := Node3D.new()
	level.name = "Level"
	var kept := MeshInstance3D.new()
	kept.name = "Kept"
	kept.mesh = BoxMesh.new()
	kept.visible = false
	level.add_child(kept)
	var gone := MeshInstance3D.new()
	gone.name = "Gone"
	gone.mesh = BoxMesh.new()
	gone.visible = false
	level.add_child(gone)
	tree.root.add_child(level)
	var plan := WarmupPlan.new()
	plan.scan(level)
	check(plan.size() == 2, "both hidden meshes are listed (%d)" % plan.size())
	gone.free()
	check(plan.items() == [kept], "items() leaves out the one the level freed")
	var given := plan.next(2)
	check(given == [kept], "next() gives only the one still there (%s)" % [given])
	check(plan.is_done() and plan.progress() == 1.0, "and the freed one counts as given")
	level.free()


func test_a_warmup_whose_hidden_node_is_freed_still_finishes() -> void:
	var level := Node3D.new()
	level.name = "Level"
	var camera := Camera3D.new()
	level.add_child(camera)
	var hidden: Array[Node] = []
	for i in 6:
		var mesh := MeshInstance3D.new()
		mesh.name = "Hidden%d" % i
		mesh.mesh = BoxMesh.new()
		mesh.visible = false
		level.add_child(mesh)
		hidden.append(mesh)
	var warmup := Warmup.new()
	warmup.name = "Warmup"
	warmup._draws = true
	warmup.per_batch = 1
	level.add_child(warmup)
	tree.root.add_child(level)
	await tree.process_frame
	await tree.process_frame
	for i in range(3, 6):
		hidden[i].free()
	for i in 60:
		if warmup.is_done():
			break
		await tree.process_frame
	check(warmup.is_done(), "it finishes after the level freed nodes it had listed")
	level.free()
