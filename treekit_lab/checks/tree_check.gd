extends SceneTree

## Draws the kit's shaders in a small window and measures them: how a tree moves, its night, and which side of a leaf is
## lit however its card is turned.
##   godot --path treekit_lab --rendering-method gl_compatibility --fixed-fps 60 --script res://checks/tree_check.gd
## The same with forward_plus and mobile. It prints TREEKIT CHECK PASS or FAIL.

const Meter := preload("tree_meter.gd")
const SHADERS := "res://addons/tree_kit/shaders/"

var _fails := 0


func _initialize() -> void:
	await process_frame
	DisplayServer.window_set_size(Vector2i(320, 180))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _try_wind()
	await _try_leaf_axes()
	print("TREEKIT CHECK %s" % ("PASS" if _fails == 0 else "FAIL: %d" % _fails))
	quit(mini(_fails, 1))


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL %s" % what)


func _try_wind() -> void:
	var meter := Meter.new(self, load(SHADERS + "bark.gdshader") as Shader, load(SHADERS + "leaves.gdshader") as Shader)
	var blow := func(strength: float) -> void:
		for part in meter.parts():
			part.set_shader_parameter(&"wind_strength", strength)
	for problem in await meter.problems(blow):
		_check(false, problem)
	meter.world.free()


# A card whose normals look up, as those of a clump, with a photo of leaves that lean to its right. It is the photo that
# says which side is lit, however the card is turned.
func _try_leaf_axes() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	camera.position.z = 2.0
	world.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 0.4
	world.add_child(sun)
	# No light but the sun's.
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	world.add_child(air)
	var leaves := ShaderMaterial.new()
	leaves.shader = load(SHADERS + "leaves.gdshader") as Shader
	leaves.set_shader_parameter(&"leaf_color", Meter.plain(Color.WHITE))
	leaves.set_shader_parameter(&"leaf_normal", Meter.plain(Color(0.9, 0.5, 0.8)))
	leaves.set_shader_parameter(&"wind_strength", 0.0)
	leaves.set_shader_parameter(&"see_through", 0.0)
	leaves.set_shader_parameter(&"bumps", 1.0)
	# From behind, one sees the back of a leaf that leans away: on the screen it leans to the same side. A mirrored card
	# is that very one.
	for turn: Array in [
		["as it is", Vector3.ZERO, false, Vector3.RIGHT],
		["on its side", Vector3(0.0, 0.0, PI * 0.5), false, Vector3.UP],
		["from behind", Vector3(0.0, PI, 0.0), false, Vector3.RIGHT],
		["mirrored", Vector3.ZERO, true, Vector3.RIGHT]
	]:
		var card := Meter.strip(-0.5, 0.5, 0.0, leaves, true, turn[2])
		card.rotation = turn[1]
		card.scale.x = 5.0
		world.add_child(card)
		var lit: Array[float] = []
		for from: float in [1.0, -1.0]:
			var way: Vector3 = turn[3] * from + Vector3(0.0, 0.0, 0.3)
			sun.look_at_from_position(way, Vector3.ZERO, Vector3.BACK)
			lit.append(await _light_in_the_middle())
		_check(lit[0] > lit[1] * 1.5, "a card %s, lit from where its leaves lean and against: %s" % [turn[0], lit])
		card.free()
	world.free()


func _light_in_the_middle() -> float:
	for i in 3:
		await process_frame
		RenderingServer.force_draw()
	var seen := root.get_texture().get_image()
	var middle := seen.get_size() / 2
	return seen.get_pixelv(middle).get_luminance()
