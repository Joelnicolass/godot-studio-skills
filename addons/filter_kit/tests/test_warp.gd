extends "res://addons/filter_kit/tests/filter_test.gd"

## ScreenWarp3D: what a camera sees of them (place, size, order, the most at once, none that does not reach the
## screen), and the filter handing them to its shader only when the style warps, where they are in that same frame.


## Moves a warp after the filter's own _process, as a game's nodes may.
class Mover:
	extends Node
	var warp: ScreenWarp3D

	func _process(_delta: float) -> void:
		warp.position.x += 0.1


func test_seen_where_it_is() -> void:
	var world := _world()
	var warp := _warp(world, Vector3(0.0, 0.0, -4.0), 1.0, 0.5)
	var camera: Camera3D = world.get_node("Camera")
	var seen := ScreenWarp3D.seen_by(camera)
	check(seen.size() == 1, "one in sight")
	var height := 4.0 * tan(deg_to_rad(camera.fov) * 0.5) * 2.0
	check(absf(seen[0].x) < 0.001 and absf(seen[0].y) < 0.001, "in the middle of the screen")
	check(absf(seen[0].z - 1.0 / height) < 0.01, "its radius in heights of the screen")
	check(is_equal_approx(seen[0].w, 0.5), "its strength")
	warp.position.y = 1.0
	check(ScreenWarp3D.seen_by(camera)[0].y < 0.0, "above the middle is negative")
	warp.position.z = 4.0
	check(ScreenWarp3D.seen_by(camera).is_empty(), "behind the camera: none")
	world.free()


func test_only_those_that_warp() -> void:
	var world := _world()
	var camera: Camera3D = world.get_node("Camera")
	var warp := _warp(world, Vector3(0.0, 0.0, -4.0), 1.0, 0.0)
	check(ScreenWarp3D.seen_by(camera).is_empty(), "strength 0: none")
	warp.strength = 1.0
	warp.visible = false
	check(ScreenWarp3D.seen_by(camera).is_empty(), "hidden: none")
	for i in ScreenWarp3D.MOST + 3:
		_warp(world, Vector3(0.0, 0.0, -4.0), 0.1 * (i + 1), 1.0)
	var seen := ScreenWarp3D.seen_by(camera)
	check(seen.size() == ScreenWarp3D.MOST, "the most at once")
	check(seen[0].z > seen[seen.size() - 1].z, "the biggest first")
	world.free()
	check(ScreenWarp3D._all.is_empty(), "none is left when they go")


func test_only_those_that_reach_the_screen() -> void:
	var world := _world()
	var camera: Camera3D = world.get_node("Camera")
	var warp := _warp(world, Vector3(0.0, 0.0, -4.0), 0.5, 1.0)
	# The screen's edge at 4 m, and 0.8 m past it: the rim is at 0.5 m, and the air goes on for as many radii as asked.
	var screen := camera.get_viewport().get_visible_rect().size
	warp.position.x = 4.0 * tan(deg_to_rad(camera.fov) * 0.5) * screen.x / screen.y + 0.8
	check(ScreenWarp3D.seen_by(camera, 1.0).size() == 1, "out of the screen, and its air is not")
	check(ScreenWarp3D.seen_by(camera, 0.5).is_empty(), "with less reach it does not get there")
	world.free()


## Each with its own fray, in the order they are drawn, also two in the same place; and a ragged one gets farther, so it
## is not left out before its air is gone.
func test_each_brings_its_fray() -> void:
	var world := _world()
	var camera: Camera3D = world.get_node("Camera")
	_warp(world, Vector3(0.0, 0.0, -4.0), 0.2, 1.0).fray = 0.25
	var biggest := _warp(world, Vector3(1.0, 0.0, -4.0), 0.8, 1.0)
	biggest.fray = 0.75
	_warp(world, Vector3(0.0, 0.0, -4.0), 0.2, 1.0).fray = 0.5
	var frays := PackedVector2Array([Vector2(9.0, 9.0)])
	var seen := ScreenWarp3D.seen_by(camera, 1.0, frays)
	check(seen.size() == 3 and frays.size() == 3, "one for each, and nothing of before")
	check(is_equal_approx(frays[0].x, 0.75), "the biggest first")
	check(is_equal_approx(frays[1].x + frays[2].x, 0.75) and frays[1].x != frays[2].x, "two in the same place: both")
	check(frays[0].y != frays[1].y and frays[1].y != frays[2].y, "and no two with the same swells")
	var filter := filter_in_tree(func(f: ScreenFilter) -> void: f.style = style_with({"warp_bend": 20.0}))
	await frames(2)
	var drawn: PackedVector2Array = filter.material().get_shader_parameter(&"warp_frays")
	check(drawn.size() == ScreenWarp3D.MOST and is_equal_approx(drawn[0].x, 0.75), "the shader has them")
	biggest.fray = 0.5
	await frames(2)
	drawn = filter.material().get_shader_parameter(&"warp_frays")
	check(is_equal_approx(drawn[0].x, 0.5), "one that changes with nothing moving gets there too")
	biggest.fray = 2.0
	check(biggest.fray == 1.0, "never more than all")
	world.free()
	drop(filter)


func test_a_ragged_one_gets_farther() -> void:
	var world := _world()
	var camera: Camera3D = world.get_node("Camera")
	var warp := _warp(world, Vector3(0.0, 0.0, -4.0), 0.5, 1.0)
	# 1.2 m past the screen's edge: its even air ends at 1 m, and the ragged one at 1.3 m.
	var screen := camera.get_viewport().get_visible_rect().size
	warp.position.x = 4.0 * tan(deg_to_rad(camera.fov) * 0.5) * screen.x / screen.y + 1.2
	check(ScreenWarp3D.seen_by(camera, 1.0).is_empty(), "even: it does not get to the screen")
	warp.fray = 0.5
	check(ScreenWarp3D.seen_by(camera, 1.0).size() == 1, "ragged: it does")
	world.free()


func test_a_camera_that_goes_through() -> void:
	var world := _world()
	var camera: Camera3D = world.get_node("Camera")
	var warp := _warp(world, Vector3(0.0, 0.0, -1.0), 1.0, 0.8)
	check(is_equal_approx(ScreenWarp3D.seen_by(camera)[0].w, 0.8), "at the rim: all of it")
	warp.position.z = -0.25
	check(is_equal_approx(ScreenWarp3D.seen_by(camera)[0].w, 0.2), "a quarter of the way in: a quarter")
	warp.strength = 3.0
	check(warp.strength == 3.0, "strength goes over what the style says")
	warp.strength = -1.0
	check(warp.strength == 0.0, "but not under 0")
	world.free()


func test_every_view_of_its_world() -> void:
	var world := _world()
	_warp(world, Vector3(0.0, 0.0, -4.0), 1.0, 1.0)
	var view := SubViewport.new()
	view.size = Vector2i(64, 64)
	var camera := Camera3D.new()
	view.add_child(camera)
	world.add_child(view)
	check(ScreenWarp3D.seen_by(camera).size() == 1, "a second view of the same world sees it")
	view.own_world_3d = true
	check(ScreenWarp3D.seen_by(camera).is_empty(), "a view of another world does not")
	world.free()


func test_where_it_is_in_that_frame() -> void:
	var world := _world()
	var warp := _warp(world, Vector3(0.0, 0.0, -4.0), 1.0, 1.0)
	var filter := filter_in_tree(func(f: ScreenFilter) -> void: f.style = style_with({"warp_bend": 20.0}))
	var mover := Mover.new()
	mover.warp = warp
	tree.root.add_child(mover)
	await frames(3)
	var drawn := (filter.material().get_shader_parameter(&"warps") as PackedVector4Array)[0]
	var now := ScreenWarp3D.seen_by(world.get_node("Camera") as Camera3D)[0]
	check(drawn.is_equal_approx(now), "moved after the filter: %s, not %s" % [now, drawn])
	mover.free()
	filter.enabled = false
	warp.position.x = -1.0
	await frames(2)
	filter.enabled = true
	await frames(1)
	drawn = (filter.material().get_shader_parameter(&"warps") as PackedVector4Array)[0]
	check(drawn.x < 0.0, "shown again: where it is now, in its first frame")
	world.free()
	drop(filter)


func test_a_new_speed_does_not_jump() -> void:
	var world := _world()
	_warp(world, Vector3(0.0, 0.0, -4.0), 1.0, 1.0)
	var style := style_with({"warp_bend": 20.0, "warp_speed": 0.0})
	var filter := filter_in_tree(func(f: ScreenFilter) -> void: f.style = style)
	filter._warp_time = 100.0
	await frames(2)
	check(filter.material().get_shader_parameter(&"warp_time") == 100.0, "at 0 the whorls stand still")
	style.warp_speed = 4.0
	await frames(3)
	var flowed: float = filter.material().get_shader_parameter(&"warp_time") - 100.0
	check(flowed > 0.0 and flowed < 4.0, "they go on from where they were: %.3f" % flowed)
	world.free()
	drop(filter)


func test_the_filter_draws_them() -> void:
	var world := _world()
	_warp(world, Vector3(0.0, 0.0, -4.0), 1.0, 1.0)
	var filter := filter_in_tree(func(f: ScreenFilter) -> void: f.style = style_with({"mono": 1.0}))
	await frames(2)
	check(not filter.material().get_shader_parameter(&"warp_count"), "a style that does not warp: none")
	filter.style = style_with({"warp_bend": 20.0})
	await frames(2)
	check(filter.material().get_shader_parameter(&"warp_count") == 1, "one that does: the shader has it")
	check(
		(filter.material().get_shader_parameter(&"warps") as PackedVector4Array).size() == ScreenWarp3D.MOST,
		"in a full array"
	)
	world.free()
	await frames(2)
	check(filter.material().get_shader_parameter(&"warp_count") == 0, "and lets it go")
	drop(filter)


func _world() -> Node3D:
	var world := Node3D.new()
	var camera := Camera3D.new()
	camera.name = "Camera"
	world.add_child(camera)
	tree.root.add_child(world)
	camera.make_current()
	return world


func _warp(world: Node3D, at: Vector3, radius: float, strength: float) -> ScreenWarp3D:
	var warp := ScreenWarp3D.new()
	warp.radius = radius
	warp.strength = strength
	world.add_child(warp)
	warp.position = at
	return warp
