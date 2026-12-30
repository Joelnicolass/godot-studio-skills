extends "res://addons/mist_kit/tests/mist_test.gd"

## The node with no display: the ground it reads from the colliders, its window and how it follows,
## the effects it takes, its warnings. Headless it does not draw; its core works the same.

const GUST := "res://addons/mist_kit/presets/gust.tres"


func test_reads_the_ground() -> void:
	var holder := world(1.0)
	var field: MistField3D = await field_in(holder, func(f: MistField3D) -> void: f.position = Vector3(0.0, 3.0, 0.0))
	check(not field.is_drawing() and field.sim_texture() == null, "headless: no drawing")
	var cells := field.patch.ground_cells
	check(field.read_ground() == cells.x * cells.y, "ground under every cell")
	check(
		absf(field.patch.ground_at(Vector3.ZERO) + 2.0) < 0.001,
		"the ground 2 m under the field: %f" % field.patch.ground_at(Vector3.ZERO),
	)
	check(field._get_configuration_warnings().is_empty(), "no warning: %s" % [field._get_configuration_warnings()])
	drop(holder)


func test_cells_follow_the_resolution() -> void:
	var holder := world()
	var field: MistField3D = await field_in(holder, func(f: MistField3D) -> void:
		f.size = Vector2(40.0, 20.0)
		f.resolution = 130)
	check(
		field.patch.ground_cells == Vector2i(65, 32), "half the simulation's texels, even: %s" % field.patch.ground_cells
	)
	check(field.patch.size == Vector2(40.0, 20.0), "the window's size")
	drop(holder)


func test_post_pokes_out() -> void:
	var holder := world()
	holder.add_child(box_body(Vector3(0.4, 3.0, 0.4), Vector3(0.0, 1.5, 0.0)))
	holder.add_child(box_body(Vector3(4.0, 1.0, 4.0), Vector3(6.0, 0.5, 0.0), 2))
	var field: MistField3D = await field_in(holder)
	check(
		absf(field.patch.ground_at(Vector3.ZERO)) < 0.01,
		"the mist lies on the ground under a post, not on its top: %f" % field.patch.ground_at(Vector3.ZERO),
	)
	check(absf(field.patch.ground_at(Vector3(6.0, 0.0, 0.0))) < 0.01, "a collider off ground_mask is not ground")
	field.ground_mask = 3
	field.read_ground()
	check(
		absf(field.patch.ground_at(Vector3(6.0, 0.0, 0.0))) < 0.01,
		"a block standing on the ground pokes out too: %f" % field.patch.ground_at(Vector3(6.0, 0.0, 0.0)),
	)
	drop(holder)


func test_tilted_ground() -> void:
	var holder := Node3D.new()
	tree.root.add_child(holder)
	var ramp := box_body(Vector3(60.0, 1.0, 60.0), Vector3.ZERO)
	ramp.rotation.z = deg_to_rad(10.0)
	holder.add_child(ramp)
	var field: MistField3D = await field_in(holder)
	var left := field.patch.ground_at(Vector3(-8.0, 0.0, 0.0))
	var right := field.patch.ground_at(Vector3(8.0, 0.0, 0.0))
	check(absf((right - left) - 16.0 * tan(deg_to_rad(10.0))) < 0.1, "the slope read: %f over 16 m" % (right - left))
	drop(holder)


func test_flat_and_no_ground() -> void:
	var holder := Node3D.new()
	tree.root.add_child(holder)
	var field: MistField3D = await field_in(holder)
	check(field.read_ground() == 0, "no collider: no ground found")
	check(not field._get_configuration_warnings().is_empty(), "and it warns")
	field.ground_from = MistField3D.GroundFrom.FLAT
	field.read_ground()
	check(field._get_configuration_warnings().is_empty(), "flat: no warning")
	check(field.patch.ground_range() == Vector2.ZERO, "flat at the field's height")
	check(_read_only(field, "ground_mask"), "flat: ground_mask is greyed out")
	check(_read_only(field, "mask_outside"), "no mask: mask_outside is greyed out")
	field.ground_from = MistField3D.GroundFrom.COLLIDERS
	check(not _read_only(field, "ground_mask"), "colliders: ground_mask counts again")
	drop(holder)


func test_follows_in_cells() -> void:
	var holder := world()
	var target := Node3D.new()
	holder.add_child(target)
	var field: MistField3D = await field_in(holder, func(f: MistField3D) -> void:
		f.size = Vector2(16.0, 16.0)
		f.resolution = 64
		f.follow = target)
	var cell := field.patch.cell_size()
	check(cell.is_equal_approx(Vector2(0.5, 0.5)), "cells of half a metre: %s" % cell)
	target.position = Vector3(10.3, 0.0, -4.1)
	await frames(3)
	check(
		field.patch.center.is_equal_approx(Vector2(10.5, -4.0)),
		"the window around the target, on a cell: %s" % field.patch.center,
	)
	await physics_frames(2)
	await frames(4)
	check(field.patch.unread_count() == 0, "the cells that came in were read")
	check(absf(field.patch.ground_at(Vector3(17.0, 0.0, -4.0))) < 0.01, "the ground read where the window went")
	field.stir(Vector3(10.0, 0.2, -4.0), Vector3.ZERO)
	var at: Vector4 = field.patch.take_pushes()[0][0]
	check(
		Vector2(at.x, at.y).is_equal_approx(field.patch.uv_of(Vector3(10.0, 0.0, -4.0))),
		"a stir lands where it is in the moved window: %s" % at,
	)
	field.follow = null
	await frames(3)
	check(field.patch.center == Vector2.ZERO, "no target: back around the field")
	field.follow = target
	await frames(2)
	target.queue_free()
	await frames(3)
	check(field.patch.center == Vector2.ZERO, "the target freed: back around the field")
	drop(holder)


func test_a_jump_reads_the_whole_window() -> void:
	var holder := world()
	var target := Node3D.new()
	holder.add_child(target)
	var field: MistField3D = await field_in(holder, func(f: MistField3D) -> void:
		f.size = Vector2(16.0, 16.0)
		f.resolution = 64
		f.follow = target)
	target.position = Vector3(60.0, 0.0, 0.0)
	await frames(2)
	check(field.patch.center.is_equal_approx(Vector2(60.0, 0.0)), "the window jumped: %s" % field.patch.center)
	check(field.patch.unread_count() == 0, "and read all of its ground at once: %d left" % field.patch.unread_count())
	check(absf(field.patch.ground_at(Vector3(60.0, 0.0, 0.0))) < 0.01, "the ground there")
	drop(holder)


func test_cells_with_no_ground() -> void:
	var holder := Node3D.new()
	tree.root.add_child(holder)
	holder.add_child(box_body(Vector3(12.0, 1.0, 40.0), Vector3(-6.0, -3.5, 0.0)))
	var field: MistField3D = await field_in(holder)
	var cells := field.patch.ground_cells
	var found := field.read_ground()
	check(found > 0 and found < cells.x * cells.y, "ground under half the window: %d" % found)
	check(
		absf(field.patch.ground_at(Vector3(8.0, 0.0, 0.0)) + 3.0) < 0.01,
		"the cells with none take the nearest ground's height: %f" % field.patch.ground_at(Vector3(8.0, 0.0, 0.0)),
	)
	check(
		field.patch.ground_range().is_equal_approx(Vector2(-3.0, -3.0)),
		"no wall of mist at the field's height: %s" % field.patch.ground_range(),
	)
	drop(holder)


func test_ground_far_above_the_field() -> void:
	var holder := Node3D.new()
	tree.root.add_child(holder)
	holder.add_child(box_body(Vector3(60.0, 1.0, 60.0), Vector3(0.0, 299.5, 0.0)))
	var target := Node3D.new()
	target.position = Vector3(0.0, 301.0, 0.0)
	holder.add_child(target)
	var field: MistField3D = await field_in(holder, func(f: MistField3D) -> void: f.follow = target)
	check(field.read_ground() > 0, "a mountain 300 m over the field: looked for around the followed node")
	check(absf(field.patch.ground_at(Vector3.ZERO) - 300.0) < 0.01, "its top: %f" % field.patch.ground_at(Vector3.ZERO))
	drop(holder)


func test_size_and_resolution_at_runtime() -> void:
	var holder := world()
	var field: MistField3D = await field_in(holder)
	field.size = Vector2(30.0, 30.0)
	field.resolution = 60
	await frames(2)
	check(field.patch.ground_cells == Vector2i(30, 30), "its cells: %s" % field.patch.ground_cells)
	check(
		field._ground_found == 900 and field.patch.unread_count() == 0, "its ground read again: %d" % field._ground_found
	)
	drop(holder)


func test_leave_and_come_back() -> void:
	var holder := world()
	var field: MistField3D = await field_in(holder)
	holder.remove_child(field)
	check(not field.is_in_group(MistField3D.GROUP), "out of the tree: out of the group")
	holder.add_child(field)
	await physics_frames(2)
	await frames(2)
	var cells := field.patch.ground_cells
	check(
		field.is_in_group(MistField3D.GROUP) and field._ground_found == cells.x * cells.y, "back: it reads its ground again"
	)
	field.play(load(GUST) as MistPush, Vector3(0.0, 0.5, 0.0))
	await frames(2)
	check(field.patch.playing() == 1, "an effect played goes on while nothing is drawn")
	drop(holder)


func test_out_of_global_illumination() -> void:
	var holder := world()
	var field: MistField3D = await field_in(holder)
	check(field.gi_mode == GeometryInstance3D.GI_MODE_DISABLED, "the box stays out of global illumination by default")
	# Headless the field draws nothing: build its drawing by hand to see the box it draws in.
	field._build()
	check(field._mesh != null and field._mesh.gi_mode == GeometryInstance3D.GI_MODE_DISABLED, "the box takes it")
	field.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	check(field._mesh.gi_mode == GeometryInstance3D.GI_MODE_STATIC, "a change reaches the box at once")
	field._unbuild()
	field._build()
	check(field._mesh.gi_mode == GeometryInstance3D.GI_MODE_STATIC, "and a box built again")
	field._unbuild()
	drop(holder)


func _read_only(field: MistField3D, property: String) -> bool:
	for entry in field.get_property_list():
		if entry["name"] == property:
			return (int(entry["usage"]) & PROPERTY_USAGE_READ_ONLY) != 0
	return false


func test_effects_only_where_the_mist_is() -> void:
	var holder := world()
	var field: MistField3D = await field_in(holder)
	field.stir(Vector3(1.0, 0.3, 0.0), Vector3(2.0, 0.0, 0.0))
	check(field.patch.waiting() == 1, "a body in the mist stirs it")
	field.stir(Vector3(1.0, 5.0, 0.0), Vector3(2.0, 0.0, 0.0))
	check(field.patch.waiting() == 1, "high over it: nothing")
	field.stir(Vector3(30.0, 0.0, 0.0), Vector3(2.0, 0.0, 0.0))
	check(field.patch.waiting() == 1, "off the window: nothing")
	var packed := field.patch.take_pushes()
	check(packed[0][0].z == MistField3D.WALK.radius, "no effect given: the walk")
	field.play(load(GUST) as MistPush, Vector3(0.0, 0.5, 0.0))
	check(field.patch.playing() == 1, "an effect played")
	field.play(null, Vector3.ZERO)
	check(field.patch.playing() == 1, "no effect: nothing")
	field._try()
	check(field.patch.playing() == 2, "Try plays its effect")
	drop(holder)


func test_a_turned_field() -> void:
	var holder := world()
	var field: MistField3D = await field_in(holder, func(f: MistField3D) -> void:
		f.rotation.y = PI * 0.5
		f.wind = Vector2(1.0, 0.0))
	field.stir(Vector3(0.0, 0.2, 0.0), Vector3(3.0, 0.0, 0.0))
	var motion: Vector4 = field.patch.take_pushes()[1][0]
	check(
		Vector2(motion.x, motion.y).is_equal_approx(Vector2(0.0, 3.0)), "its velocity in the field's own space: %s" % motion
	)
	check(field._local(Vector2(1.0, 0.0)).is_equal_approx(Vector2(0.0, 1.0)), "and the wind")
	drop(holder)


func test_mask() -> void:
	var holder := world()
	var field: MistField3D = await field_in(holder)
	field.mask = MistMap.new()
	check(not field._get_configuration_warnings().is_empty(), "a mask with no image warns")
	var map := MistMap.new(Rect2(-12.0, -12.0, 24.0, 24.0))
	field.mask = map
	check(field._get_configuration_warnings().is_empty(), "with one, no warning")
	check(map.changed.is_connected(field._mask_changed), "the field listens to its mask")
	field.mask = null
	check(not map.changed.is_connected(field._mask_changed), "and lets go of it")
	drop(holder)


func test_warnings() -> void:
	var holder := world()
	var field: MistField3D = await field_in(holder, func(f: MistField3D) -> void: f.scale = Vector3(2.0, 2.0, 2.0))
	check(field._get_configuration_warnings().size() == 1, "scaled: it warns")
	field.scale = Vector3.ONE
	field.rotation.x = 0.3
	check(field._get_configuration_warnings().size() == 1, "tilted: it warns")
	drop(holder)


func test_billows() -> void:
	var holder := world()
	var field: MistField3D = await field_in(holder)
	field.billow_size = 0.0
	field.billow_stretch = 0.0
	check(field.billow_size == 0.5 and field.billow_stretch == 1.0, "never so small that nothing is left")
	check(field.billows == 0.0 and field.hollow == 0.0 and field.shadow_depth == 1.0, "off until they are asked for")
	drop(holder)


# Needs a window: without one nothing is drawn.
func test_shadow_depth_leaves_the_lamps_alone() -> void:
	if DisplayServer.get_name() == "headless":
		check(true, "nothing to see")
		return
	var view := SubViewport.new()
	view.size = Vector2i(160, 90)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(view)
	var holder := Node3D.new()
	view.add_child(holder)
	holder.add_child(box_body(Vector3(200.0, 1.0, 200.0), Vector3(0.0, -0.5, 0.0)))
	var field: MistField3D = await field_in(holder)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 2.0, 6.0), Vector3.ZERO)
	camera.make_current()
	var dark := await _brightness(view)
	var lamp := OmniLight3D.new()
	lamp.light_energy = 2.0
	lamp.omni_range = 4.0
	lamp.position = Vector3(0.0, 2.0, 0.0)
	view.add_child(lamp)
	var lit := await _brightness(view)
	check(lit > dark + 0.005, "the lamp lights the mist: %.4f, and %.4f without it" % [lit, dark])
	field.shadow_depth = 0.0
	var spread := await _brightness(view)
	check(absf(spread - lit) < 0.002, "and as much with softer shadows: %.4f and %.4f" % [spread, lit])
	view.free()


func _brightness(view: SubViewport) -> float:
	await frames(12)
	var image := view.get_texture().get_image()
	image.resize(1, 1, Image.INTERPOLATE_BILINEAR)
	return image.get_pixel(0, 0).srgb_to_linear().get_luminance()
