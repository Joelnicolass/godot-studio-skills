extends "res://addons/fire_kit/tests/fire_test.gd"

## Flames3D and Flames2D in a tree with no display: what burns, its window, its warnings, and going out.


func _window(fire: Node) -> Rect2:
	fire.call(&"_reshape")
	return fire.get(&"_window")


func _box(fire: Node) -> Rect2:
	fire.call(&"_reshape")
	return fire.get(&"_box")


func _shows(fire: Node, name: String) -> bool:
	for property in fire.get_property_list():
		if property["name"] == name:
			return property["usage"] & PROPERTY_USAGE_EDITOR != 0
	return false


func test_a_new_one_is_a_campfire() -> void:
	var fires: Array[Node] = [fire_3d(), fire_2d()]
	for fire in fires:
		check(fire.get("style") != null and (fire.get("style") as FlameStyle).energy > 0.0, "it has a style")
		check((fire.call(&"_get_configuration_warnings") as PackedStringArray).is_empty(), "no warning")
		check(fire.get("burning") and fire.get("lit") == 1.0, "and it burns whole")
		await frames(2)
		check(fire.get_child_count(true) == 0, "with no display it draws nothing")
		fire.free()


func test_room_for_the_flames() -> void:
	var fire := fire_3d({"flame_height": 1.0, "width": 2.0, "thickness": 0.1})
	var window := _window(fire)
	check(window.position.y <= -1.5, "above, more than their height: %.2f m" % -window.position.y)
	check(window.end.x > 1.5 and window.end.y > 0.2, "and some at the sides and under it")
	fire.flame_height = 2.0
	check(_window(fire).position.y <= -3.0, "taller flames, more room")
	fire.room = 2.0
	check(_window(fire).position.y <= -6.0, "or the one it is told")
	fire.free()


func test_what_burns() -> void:
	var picture := ImageTexture.create_from_image(Image.create_empty(40, 20, false, Image.FORMAT_RGBA8))
	for fire: Node in [fire_3d({"width": 2.0, "thickness": 0.1}), fire_2d({"width": 2.0, "thickness": 0.1})]:
		check(_box(fire).size.is_equal_approx(Vector2(2.0, 0.1)), "a line")
		fire.set("shape", FlameFluid.Shape.RING)
		check(_box(fire).size.is_equal_approx(Vector2(2.0, 2.0)), "a ring, as tall as wide")
		fire.set("shape", FlameFluid.Shape.IMAGE)
		fire.set("image", picture)
		check(_box(fire).size.is_equal_approx(Vector2(2.0, 1.0)), "a drawing keeps its proportions")
		check(_box(fire).get_center().is_zero_approx(), "in the middle of the node")
		fire.free()


func test_the_inspector_shows_what_counts() -> void:
	for fire: Node in [fire_3d(), fire_2d()]:
		check(_shows(fire, "thickness") and not _shows(fire, "image") and not _shows(fire, "covers"), "a line")
		fire.set("shape", FlameFluid.Shape.IMAGE)
		check(_shows(fire, "image") and _shows(fire, "covers") and not _shows(fire, "thickness"), "a drawing")
		fire.free()
	var burned := fire_3d({"shape": FlameFluid.Shape.BODIES})
	check(_shows(burned, "bodies") and not _shows(burned, "width") and not _shows(burned, "faces"), "bodies")
	burned.free()
	var flat := fire_2d()
	flat.shape = FlameFluid.Shape.BODIES
	check(flat.shape == FlameFluid.Shape.IMAGE, "in 2D there are no bodies")
	flat.free()


func test_warnings() -> void:
	for fire: Node in [fire_3d(), fire_2d()]:
		fire.set("style", null)
		check((fire.call(&"_get_configuration_warnings") as PackedStringArray).size() == 1, "no style")
		fire.set("style", load(STYLES + "witch.tres"))
		fire.set("shape", FlameFluid.Shape.IMAGE)
		check((fire.call(&"_get_configuration_warnings") as PackedStringArray).size() == 1, "no drawing")
		fire.set("shape", FlameFluid.Shape.RING)
		fire.set("catches", FlameFluid.Catches.FROM_IMAGE)
		check((fire.call(&"_get_configuration_warnings") as PackedStringArray).size() == 1, "an order from no drawing")
		fire.free()


func test_the_tip() -> void:
	var fire := fire_3d({"shape": FlameFluid.Shape.RING, "width": 2.0, "faces": Flames3D.Faces.FIXED, "lit": 0.25})
	fire.position = Vector3(0.0, 5.0, 0.0)
	check(fire.tip().is_equal_approx(Vector3(1.0, 5.0, 0.0)), "a quarter of a ring, clockwise: %s" % fire.tip())
	fire.lit = 0.0
	check(fire.tip().is_equal_approx(Vector3(0.0, 6.0, 0.0)), "from the top: %s" % fire.tip())
	fire.shape = FlameFluid.Shape.LINE
	check(fire.tip().is_equal_approx(Vector3(-1.0, 5.0, 0.0)), "a line, from the left: %s" % fire.tip())
	fire.free()
	var flat := fire_2d({"shape": FlameFluid.Shape.RING, "width": 100.0, "lit": 0.25})
	flat.position = Vector2(10.0, 10.0)
	check(flat.tip().is_equal_approx(Vector2(60.0, 10.0)), "and in 2D: %s" % flat.tip())
	flat.free()


func test_bodies() -> void:
	var body := Node3D.new()
	body.position = Vector3(3.0, 0.0, 0.0)
	body.add_child(box(Vector3(1.0, 2.0, 1.0), Vector3(0.0, 1.0, 0.0)))
	var arm := Node3D.new()
	arm.add_child(box(Vector3(2.0, 0.2, 0.2), Vector3(0.0, 1.5, 0.0)))
	body.add_child(arm)
	body.add_child(GPUParticles3D.new())
	tree.root.add_child(body)
	var fire := fire_3d({"shape": FlameFluid.Shape.BODIES}, body)
	var other := fire_3d({}, body)
	other.add_child(box(Vector3.ONE * 50.0))
	fire.call(&"_find_bodies")
	var outline := fire.get(&"_outline") as FlameOutline
	check(fire._get_configuration_warnings().is_empty(), "the ones of the node it hangs from")
	var around := outline.box()
	check(around.position.is_equal_approx(Vector3(2.0, 0.0, -0.5)), "all of them, wherever they hang: %s" % around)
	check(around.size.is_equal_approx(Vector3(2.0, 2.0, 1.0)), "with neither sparks nor another fire: %s" % around)
	check(_box(fire).size.y >= 2.0 and _box(fire).size.x >= 2.0, "its window holds them")
	var alone := box(Vector3.ONE, Vector3(9.0, 0.0, 0.0))
	tree.root.add_child(alone)
	fire.bodies = [alone]
	check(outline.box().get_center().is_equal_approx(Vector3(9.0, 0.0, 0.0)), "or the ones it is told")
	alone.free()
	check(outline.box().size == Vector3.ZERO, "one that is gone does not break it")
	await frames(2)
	body.free()
	var lost := fire_3d({"shape": FlameFluid.Shape.BODIES})
	lost.bodies = [Node3D.new()]
	check(lost._get_configuration_warnings().size() == 1, "nothing to burn: it says so")
	lost.bodies[0].free()
	lost.free()


func test_it_goes_out_and_rests() -> void:
	for fire: Node in [fire_3d(), fire_2d()]:
		var out: Array[int] = [0]
		fire.connect(&"went_out", func() -> void: out[0] += 1)
		fire.call(&"_process", STEP)
		fire.set("burning", false)
		for i in 150:
			fire.call(&"_process", STEP)
		check(out[0] == 1 and not fire.is_processing(), "out, and it costs nothing")
		fire.set("burning", true)
		check(fire.is_processing(), "lit again")
		fire.call(&"_process", STEP)
		fire.set("strength", 0.0)
		for i in 150:
			fire.call(&"_process", STEP)
		check(out[0] == 2 and not fire.is_processing(), "with no strength too")
		fire.free()


func test_it_moves_a_light() -> void:
	var lamp := OmniLight3D.new()
	tree.root.add_child(lamp)
	var fire := fire_3d({"light": lamp, "light_energy": 4.0})
	fire._process(STEP)
	check(lamp.light_energy > 2.0 and lamp.light_energy <= 4.0, "as bright as the flames: %.2f" % lamp.light_energy)
	fire.burning = false
	fire._process(STEP)
	check(lamp.light_energy == 0.0, "and out with them")
	lamp.free()
	fire.burning = true
	fire._process(STEP)
	check(fire.is_processing(), "a light that is gone does not break it")
	fire.free()


func test_two_fires_with_one_style() -> void:
	var style := FlameStyle.new()
	var one := fire_3d({"style": style})
	var other := fire_2d({"style": style})
	style.energy = 3.0
	one.style = load(STYLES + "witch.tres")
	other.free()
	style.energy = 2.0
	check(one.style.energy != 2.0, "each one has its own")
	one.free()
