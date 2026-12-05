extends "res://addons/warmup_kit/tests/warmup_test.gd"

## WarmupGhost: a copy of what a scene, a material or a node draws, with no code. What draws keeps its saved values
## and shows; physics, sound, cameras and scripts never come along; scenes inside scenes are followed.


func test_a_3d_ghost_draws_what_the_scene_draws_and_runs_nothing() -> void:
	var sub_root := Node3D.new()
	sub_root.name = "Pickup"
	var sprite := Sprite3D.new()
	sprite.name = "Icon"
	sprite.texture = PlaceholderTexture2D.new()
	sub_root.add_child(sprite)
	var sub := saved(pack(sub_root), "user://warmup_test_pickup.tscn")

	var root := Node3D.new()
	root.name = "Enemy"
	root.set_script(make_script("Node3D", "@export var speed_m_s := 2.0"))
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = BoxMesh.new()
	body.material_override = StandardMaterial3D.new()
	body.visible = false
	body.position = Vector3(0.0, 1.0, 0.0)
	root.add_child(body)
	var hitbox := StaticBody3D.new()
	hitbox.name = "Hitbox"
	hitbox.position = Vector3(2.0, 0.0, 0.0)
	root.add_child(hitbox)
	var shield := MeshInstance3D.new()
	shield.name = "Shield"
	shield.mesh = SphereMesh.new()
	hitbox.add_child(shield)
	var sound := AudioStreamPlayer3D.new()
	sound.name = "Sound"
	sound.autoplay = true
	root.add_child(sound)
	var eye := Camera3D.new()
	eye.name = "Eye"
	root.add_child(eye)
	var sparks := GPUParticles3D.new()
	sparks.name = "Sparks"
	sparks.amount = 500
	sparks.emitting = false
	sparks.process_material = ParticleProcessMaterial.new()
	sparks.draw_pass_1 = QuadMesh.new()
	root.add_child(sparks)
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton"
	skeleton.add_bone("hip")
	skeleton.add_bone("leg")
	root.add_child(skeleton)
	var placed := sub.instantiate()
	placed.name = "Drop"
	root.add_child(placed)
	var scene := pack(root)

	Engine.remove_meta(RAN)
	var ghost := WarmupGhost.of_scene(scene)
	check(ghost != null, "a scene that draws has a ghost")
	check(not Engine.has_meta(RAN), "building it ran no script of the game")
	check(scriptless(ghost), "no node of the ghost has a script")
	check(not WarmupGhost.is_2d(ghost), "a 3D scene makes a 3D ghost")
	var ghost_body := ghost.get_node_or_null("Body") as MeshInstance3D
	check(ghost_body != null and ghost_body.visible, "the mesh that starts hidden is copied and shown")
	check(
		ghost_body != null and ghost_body.mesh is BoxMesh and ghost_body.material_override is StandardMaterial3D,
		"with its own mesh and material"
	)
	check(ghost_body != null and ghost_body.position == Vector3(0.0, 1.0, 0.0), "where it was")
	var ghost_hitbox := ghost.get_node_or_null("Hitbox")
	check(
		ghost_hitbox != null and not ghost_hitbox is CollisionObject3D and ghost_hitbox is Node3D,
		"a physics body stands in as a plain Node3D"
	)
	check(
		ghost_hitbox != null and (ghost_hitbox as Node3D).position == Vector3(2.0, 0.0, 0.0), "that keeps where it was"
	)
	check(ghost.get_node_or_null("Hitbox/Shield") is MeshInstance3D, "and what draws under it")
	check(not ghost.get_node_or_null("Sound") is AudioStreamPlayer3D, "no sound")
	check(not ghost.get_node_or_null("Eye") is Camera3D, "no camera")
	var ghost_sparks := ghost.get_node_or_null("Sparks") as GPUParticles3D
	tree.root.add_child(ghost)
	check(ghost_sparks != null and ghost_sparks.emitting, "particles that wait emit in the ghost, once it is drawn")
	tree.root.remove_child(ghost)
	check(
		ghost_sparks != null and ghost_sparks.amount == WarmupGhost.GHOST_PARTICLES,
		"a few of them (%d)" % (ghost_sparks.amount if ghost_sparks != null else -1)
	)
	var ghost_skeleton := ghost.get_node_or_null("Skeleton") as Skeleton3D
	check(ghost_skeleton != null and ghost_skeleton.get_bone_count() == 2, "a skeleton keeps its bones")
	check(ghost.get_node_or_null("Drop/Icon") is Sprite3D, "a scene placed inside is followed")
	ghost.free()


func test_a_2d_ghost_draws_on_its_own_and_takes_no_input() -> void:
	var root := Node2D.new()
	root.name = "Coin"
	root.set_script(make_script("Node2D"))
	var shine := Sprite2D.new()
	shine.name = "Shine"
	shine.texture = PlaceholderTexture2D.new()
	shine.material = CanvasItemMaterial.new()
	shine.visible = false
	root.add_child(shine)
	var area := Area2D.new()
	area.name = "Area"
	root.add_child(area)
	var shape := CollisionShape2D.new()
	shape.name = "Shape"
	shape.shape = CircleShape2D.new()
	area.add_child(shape)
	var label := Label.new()
	label.name = "Amount"
	label.text = "+5"
	root.add_child(label)
	var scene := pack(root)

	Engine.remove_meta(RAN)
	var ghost := WarmupGhost.of_scene(scene)
	check(ghost != null and WarmupGhost.is_2d(ghost), "a 2D scene makes a 2D ghost")
	check(not Engine.has_meta(RAN) and scriptless(ghost), "with no code")
	var ghost_shine := ghost.get_node_or_null("Shine") as Sprite2D
	check(ghost_shine != null and ghost_shine.visible, "the hidden sprite shows")
	check(ghost_shine != null and ghost_shine.material is CanvasItemMaterial, "with its material")
	check(not ghost.get_node_or_null("Area") is CollisionObject2D, "no physics area")
	check(not ghost.get_node_or_null("Area/Shape") is CollisionShape2D, "no collision shape")
	var ghost_label := ghost.get_node_or_null("Amount") as Label
	check(ghost_label != null and ghost_label.text == "+5", "a Control that draws is copied")
	check(
		ghost_label != null and ghost_label.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"and takes no clicks from the game"
	)
	ghost.free()


func test_a_scene_that_draws_nothing_has_no_ghost() -> void:
	var root := Node.new()
	root.name = "Rules"
	var timer := Timer.new()
	timer.name = "Clock"
	root.add_child(timer)
	check(WarmupGhost.of_scene(pack(root)) == null, "no ghost for a scene with nothing to draw")
	check(WarmupGhost.of_scene(null) == null, "nor for no scene")


func test_a_material_is_drawn_on_its_own() -> void:
	var mesh := WarmupGhost.of_material(StandardMaterial3D.new()) as MeshInstance3D
	check(mesh != null and mesh.material_override is StandardMaterial3D, "a 3D material on a mesh")
	var rect := WarmupGhost.of_material(CanvasItemMaterial.new()) as ColorRect
	check(rect != null and rect.material is CanvasItemMaterial, "a 2D material on a rectangle")
	check(rect != null and rect.mouse_filter == Control.MOUSE_FILTER_IGNORE, "that takes no clicks")
	var particles := WarmupGhost.of_material(ParticleProcessMaterial.new()) as GPUParticles3D
	check(particles != null and particles.emitting, "a particle material on particles that emit")
	var kinds := {
		"spatial": Shader.MODE_SPATIAL,
		"canvas_item": Shader.MODE_CANVAS_ITEM,
		"particles": Shader.MODE_PARTICLES,
		"sky": -1,
		"fog": -1,
	}
	for shader_type: String in kinds:
		var shader := Shader.new()
		shader.code = "shader_type %s;\n" % shader_type
		var material := ShaderMaterial.new()
		material.shader = shader
		check(
			WarmupGhost.kind_of(material) == kinds[shader_type],
			"a %s shader is kind %d" % [shader_type, kinds[shader_type]]
		)
	var sky_material := ShaderMaterial.new()
	sky_material.shader = Shader.new()
	sky_material.shader.code = "shader_type sky;\n"
	check(WarmupGhost.of_material(sky_material) == null, "a sky material has no ghost: the environment draws it")
	for node: Node in [mesh, rect, particles]:
		if node != null:
			node.free()


func test_a_hidden_node_is_copied_without_children_or_code() -> void:
	var node := MeshInstance3D.new()
	node.set_script(make_script("MeshInstance3D"))
	node.mesh = CylinderMesh.new()
	node.visible = false
	node.add_child(MeshInstance3D.new())
	var ghost := WarmupGhost.of_node(node) as MeshInstance3D
	check(ghost != null and ghost.visible and ghost.mesh is CylinderMesh, "a copy that shows, with its mesh")
	check(ghost != null and ghost.get_script() == null and ghost.get_child_count() == 0, "no script, no children")
	var area := Area3D.new()
	check(WarmupGhost.of_node(area) == null, "a node that does not draw has no ghost")
	for each: Node in [node, ghost, area]:
		if each != null:
			each.free()


func test_what_draws_and_what_stands_in() -> void:
	for type: StringName in [&"MeshInstance3D", &"Sprite3D", &"GPUParticles3D", &"OmniLight3D", &"Decal", &"Label3D"]:
		check(WarmupGhost.copies(type), "%s is copied" % type)
	for type: StringName in [&"Sprite2D", &"GPUParticles2D", &"Label", &"ColorRect", &"Line2D"]:
		check(WarmupGhost.copies(type), "%s is copied" % type)
	for type: StringName in [
		&"CSGBox3D", &"ReflectionProbe", &"VoxelGI", &"Area2D", &"CollisionShape2D", &"Camera2D", &"TileMapLayer"
	]:
		check(not WarmupGhost.copies(type), "%s is left out" % type)
	for type: StringName in [&"StaticBody3D", &"AudioStreamPlayer", &"Timer", &"AnimationPlayer", &"Camera3D"]:
		check(not WarmupGhost.copies(type), "%s stands in" % type)
	for type: StringName in [&"Node2D", &"Control", &"VBoxContainer", &"Skeleton3D"]:
		check(WarmupGhost.copies(type) and not WarmupGhost.paints(type), "%s is copied but paints nothing" % type)
	for type: StringName in [&"Sprite2D", &"Label", &"MeshInstance3D", &"PanelContainer"]:
		check(WarmupGhost.paints(type), "%s paints" % type)


func test_what_plays_simulates_or_collides_is_not_copied() -> void:
	for type: StringName in [
		&"AudioStreamPlayer2D",
		&"AudioStreamPlayer3D",
		&"VideoStreamPlayer",
		&"SoftBody3D",
		&"RayCast2D",
		&"ShapeCast2D",
		&"PinJoint2D",
		&"Area2D",
		&"CSGBox3D",
		&"Marker2D",
	]:
		check(not WarmupGhost.copies(type), "%s is not copied" % type)
	var root := Node2D.new()
	root.name = "Blast"
	var boom := AudioStreamPlayer2D.new()
	boom.name = "Boom"
	boom.autoplay = true
	root.add_child(boom)
	var smoke := Sprite2D.new()
	smoke.name = "Smoke"
	smoke.texture = PlaceholderTexture2D.new()
	root.add_child(smoke)
	var ghost := WarmupGhost.of_scene(pack(root))
	check(ghost != null and ghost.find_children("*", "AudioStreamPlayer2D", true, false).is_empty(), "no sound in it")
	check(ghost != null and ghost.get_node_or_null("Smoke") is Sprite2D, "only what draws")
	ghost.free()


func test_what_is_saved_faded_out_is_drawn_at_full_alpha() -> void:
	var root := Node2D.new()
	root.name = "Popup"
	var number := Label.new()
	number.name = "Number"
	number.modulate.a = 0.0
	root.add_child(number)
	var glow := Sprite2D.new()
	glow.name = "Glow"
	glow.texture = PlaceholderTexture2D.new()
	glow.self_modulate.a = 0.0
	root.add_child(glow)
	var ghost := WarmupGhost.of_scene(pack(root))
	var ghost_number := ghost.get_node("Number") as Label
	var ghost_glow := ghost.get_node("Glow") as Sprite2D
	check(ghost_number.modulate.a == 1.0 and ghost_glow.self_modulate.a == 1.0, "a 2D node saved at alpha 0 draws")
	check(ghost_number.focus_mode == Control.FOCUS_NONE, "and a Control takes no focus")
	ghost.free()
	var fade := Node3D.new()
	fade.name = "Fade"
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = BoxMesh.new()
	mesh.transparency = 1.0
	mesh.visibility_range_end = 5.0
	fade.add_child(mesh)
	var ghost_3d := WarmupGhost.of_scene(pack(fade))
	var ghost_mesh := ghost_3d.get_node("Mesh") as MeshInstance3D
	check(
		ghost_mesh.transparency == 0.0 and ghost_mesh.visibility_range_end == 0.0,
		"a 3D mesh saved transparent or far-only draws"
	)
	ghost_3d.free()


func test_an_inherited_scene_and_a_placeholder() -> void:
	var base_root := Node3D.new()
	base_root.name = "Base"
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = BoxMesh.new()
	base_root.add_child(body)
	var base := saved(pack(base_root), "user://warmup_test_base.tscn")
	var derived := base.instantiate(PackedScene.GEN_EDIT_STATE_MAIN_INHERITED)
	(derived.get_node("Body") as MeshInstance3D).mesh = SphereMesh.new()
	var extra := MeshInstance3D.new()
	extra.name = "Extra"
	extra.mesh = PrismMesh.new()
	derived.add_child(extra)
	var ghost := WarmupGhost.of_scene(pack(derived))
	check(ghost != null and ghost is Node3D, "an inherited scene is 3D")
	var ghost_body := ghost.get_node_or_null("Body") as MeshInstance3D if ghost != null else null
	check(ghost_body != null and ghost_body.mesh is SphereMesh, "with what it changed in its base")
	check(ghost != null and ghost.get_node_or_null("Extra") is MeshInstance3D, "and what it added")
	if ghost != null:
		ghost.free()
	var holder := Node3D.new()
	holder.name = "Holder"
	var later := base.instantiate()
	later.name = "Later"
	later.set_scene_instance_load_placeholder(true)
	holder.add_child(later)
	var near := MeshInstance3D.new()
	near.name = "Near"
	near.mesh = BoxMesh.new()
	holder.add_child(near)
	var with_placeholder := WarmupGhost.of_scene(pack(holder))
	var stand_in := with_placeholder.get_node_or_null("Later")
	check(stand_in != null and stand_in.get_child_count() == 0, "a placeholder stays a plain node (it loads later)")
	with_placeholder.free()


func test_a_viewport_texture_is_left_out() -> void:
	var root := Node2D.new()
	root.name = "Monitor"
	var view := SubViewport.new()
	view.name = "View"
	root.add_child(view)
	var screen := Sprite2D.new()
	screen.name = "Screen"
	var texture := ViewportTexture.new()
	texture.viewport_path = NodePath("View")
	screen.texture = texture
	root.add_child(screen)
	var ghost := WarmupGhost.of_scene(pack(root))
	var ghost_screen := ghost.get_node_or_null("Screen") as Sprite2D if ghost != null else null
	check(ghost_screen != null and ghost_screen.texture == null, "the sprite comes without the viewport's texture")
	check(ghost != null and not ghost.get_node("View") is SubViewport, "the viewport stands in")
	if ghost != null:
		ghost.free()


func test_particles_copied_outside_the_tree_emit_once_inside_with_no_error() -> void:
	var catch := InsideTreeErrors.new()
	OS.add_logger(catch)
	var root := Node3D.new()
	root.name = "Sparks"
	var cpu := CPUParticles3D.new()
	cpu.name = "Cpu"
	cpu.emitting = false
	root.add_child(cpu)
	var gpu := GPUParticles3D.new()
	gpu.name = "Gpu"
	gpu.emitting = false
	root.add_child(gpu)
	var ghost := WarmupGhost.of_scene(pack(root))
	var before := catch.take()
	tree.root.add_child(ghost)
	var ghost_cpu := ghost.get_node("Cpu") as CPUParticles3D
	var ghost_gpu := ghost.get_node("Gpu") as GPUParticles3D
	check(ghost_cpu.emitting and ghost_gpu.emitting, "both emit once the copy is in the tree")
	var after := catch.take()
	OS.remove_logger(catch)
	check(before == 0 and after == 0, "no «not inside tree» error (%d before, %d after)" % [before, after])
	ghost.free()


## Counts the engine errors about a node that is not in the tree.
class InsideTreeErrors:
	extends Logger
	var _count := 0
	var _lock := Mutex.new()

	func _log_error(
		_function: String,
		_file: String,
		_line: int,
		code: String,
		rationale: String,
		_editor_notify: bool,
		_error_type: int,
		_script_backtraces: Array[ScriptBacktrace],
	) -> void:
		if (code + rationale).contains("is_inside_tree"):
			_lock.lock()
			_count += 1
			_lock.unlock()

	func take() -> int:
		_lock.lock()
		var seen := _count
		_count = 0
		_lock.unlock()
		return seen
