extends SceneTree

## Looks at trees in Godot, in a small window that closes on its own, and says in numbers what only shows there: how
## bright each one is by day and by night, and how sharp it stays in the wind with temporal smoothing. It saves a sheet
## of pictures too, to look at: a row per tree, by day, against the light, from below and at night.
##
##   godot --path <game> --script res://addons/tree_kit/tools/look_at_trees.gd -- <pictures.jpg> <tree.glb> ...
##
## Give the pictures a whole path: a short one is from the game. Any scene will do, so what takes the place of a tree
## far away can be compared with the tree: the same view, one after the other.

const PX := 360
# The sun's turn and height, where the camera looks from (shares of the tree's height) and whether it is night.
const VIEWS: Array[Array] = [
	["day", Vector2(80.0, -38.0), Vector3(0.0, 0.1, 1.35), 0.55, false],
	["against the light", Vector2(165.0, -30.0), Vector3(0.0, 0.1, 1.35), 0.55, false],
	["from below", Vector2(150.0, -50.0), Vector3(0.0, 0.08, 0.3), 0.85, false],
	["night", Vector2(165.0, -40.0), Vector3(0.0, 0.1, 1.35), 0.55, true],
]
# What is left of the sharpness of a still picture when the wind blows: less than this, and leaves smear.
const LEAST_SHARP := 0.8
const FRAME_S := 1.0 / 60.0

var _camera := Camera3D.new()
var _sun := DirectionalLight3D.new()
var _around := Environment.new()
# Where the tree is over the ground: a leaning one is not over its foot.
var _middle := Vector3.ZERO


func _initialize() -> void:
	await process_frame
	var words := OS.get_cmdline_user_args()
	if words.size() < 2 or DisplayServer.get_name() == "headless":
		print("It needs a window, a file for the pictures and one tree or more: see the top of this script.")
		quit(1)
		return
	DisplayServer.window_set_size(Vector2i(PX, PX))
	_set_up()
	var sheet := Image.create(PX * VIEWS.size(), PX * (words.size() - 1), false, Image.FORMAT_RGB8)
	var is_well := true
	for i in range(1, words.size()):
		is_well = await _look_at(words[i], sheet, i - 1) and is_well
	sheet.save_jpg(words[0], 0.92)
	quit(0 if is_well else 1)


func _set_up() -> void:
	var air := WorldEnvironment.new()
	_around.background_mode = Environment.BG_COLOR
	_around.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment = _around
	_sun.shadow_enabled = true
	_camera.fov = 45.0
	for node: Node in [air, _sun, _camera]:
		root.add_child(node)


func _look_at(path: String, sheet: Image, row: int) -> bool:
	var scene := load(path) as PackedScene
	if scene == null:
		print("TREES %s is not a scene" % path)
		return false
	var tree := scene.instantiate() as Node3D
	root.add_child(tree)
	await process_frame
	var tall := _size_of(tree)
	_middle = _middle_of(tree)
	var said := ""
	for i in VIEWS.size():
		var view := VIEWS[i]
		_go_to(view, tall, tree)
		said += ", %s %.3f" % [view[0], _light_of(await _picture(3))]
		_around.background_color = Color(0.02, 0.025, 0.04) if view[4] else Color(0.55, 0.65, 0.76)
		var picture := await _picture(1)
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(PX, PX, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(picture, Rect2i(0, 0, PX, PX), Vector2i(i, row) * PX)
	var is_well := true
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		if _materials_of(tree).any(func(paint: ShaderMaterial) -> bool: return _has_wind(paint)):
			var left := await _sharp_in_wind(tree, tall)
			said += ", sharp in the wind %.2f" % left
			is_well = left >= LEAST_SHARP
		else:
			# It takes a tree that can be held still to compare with.
			said += ", sharp in the wind: not measured, its wind is not the kit's"
	print("TREES %s %s%s" % [path.get_file(), "OK" if is_well else "LOOK", said])
	tree.free()
	return is_well


func _go_to(view: Array, tall: float, tree: Node3D) -> void:
	var is_night: bool = view[4]
	_sun.rotation_degrees = Vector3((view[1] as Vector2).y, (view[1] as Vector2).x, 0.0)
	_sun.light_energy = 1.2 if is_night else 2.5
	_sun.light_color = Color(0.73, 0.82, 1.0) if is_night else Color(1.0, 0.95, 0.86)
	_around.background_color = Color.BLACK
	_around.ambient_light_color = Color(0.08, 0.1, 0.14) if is_night else Color(0.5, 0.58, 0.7)
	var aim := _middle + Vector3(0.0, (view[3] as float) * tall, 0.0)
	_camera.look_at_from_position(_middle + (view[2] as Vector3) * tall, aim)
	_camera.far = tall * 10.0
	for material in _materials_of(tree):
		material.set_shader_parameter(&"night", 1.0 if is_night else 0.0)


# How much of the sharpness of a still tree is left while it moves, drawn at half size and put together over time.
func _sharp_in_wind(tree: Node3D, tall: float) -> float:
	_go_to(VIEWS[0], tall * 0.6, tree)
	_camera.look_at_from_position(_middle + Vector3(0.0, 0.55, 0.6) * tall, _middle + Vector3(0.0, tall * 0.7, 0.0))
	root.scaling_3d_mode = (
		Viewport.SCALING_3D_MODE_METALFX_TEMPORAL if OS.get_name() == "macOS" else Viewport.SCALING_3D_MODE_FSR2
	)
	root.scaling_3d_scale = 0.5
	var moving := _sharpness_of(await _picture(40))
	var before: Dictionary[ShaderMaterial, Variant] = {}
	for material in _materials_of(tree):
		before[material] = material.get_shader_parameter(&"wind_strength")
		material.set_shader_parameter(&"wind_strength", 0.0)
	var still := _sharpness_of(await _picture(40))
	for material in before:
		material.set_shader_parameter(&"wind_strength", before[material])
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = 1.0
	return moving / maxf(still, 0.0001)


func _picture(frames: int) -> Image:
	for i in 2:
		await process_frame
	for i in frames:
		# A covered window is not drawn on its own, and then the clock of the shaders stands still.
		RenderingServer.force_draw(true, FRAME_S)
	return root.get_texture().get_image()


# How bright what is not background is, on average.
func _light_of(picture: Image) -> float:
	picture.convert(Image.FORMAT_L8)
	var data := picture.get_data()
	var sum := 0
	var count := 0
	for value in data:
		if value > 2:
			sum += value
			count += 1
	return sum / 255.0 / maxi(count, 1)


# How much neighbouring pixels differ, against how bright they are.
func _sharpness_of(picture: Image) -> float:
	picture.convert(Image.FORMAT_L8)
	var data := picture.get_data()
	var wide := picture.get_width()
	var change := 0
	var light := 1
	for i in range(0, data.size() - wide - 1):
		change += absi(data[i] - data[i + 1]) + absi(data[i] - data[i + wide])
		light += data[i]
	return float(change) / light


# How tall it is, or how wide, if it is a bush.
func _size_of(tree: Node3D) -> float:
	var size := 0.5
	for mesh: MeshInstance3D in tree.find_children("*", "MeshInstance3D", true, false):
		var box := mesh.global_transform * mesh.get_aabb()
		size = maxf(size, maxf(box.end.y, maxf(box.size.x, box.size.z)))
	return size


func _middle_of(tree: Node3D) -> Vector3:
	var box := AABB()
	for mesh: MeshInstance3D in tree.find_children("*", "MeshInstance3D", true, false):
		box = box.merge(mesh.global_transform * mesh.get_aabb())
	var middle := box.get_center()
	return Vector3(middle.x, 0.0, middle.z)


func _has_wind(paint: ShaderMaterial) -> bool:
	return paint.shader.get_shader_uniform_list().any(
		func(uniform: Dictionary) -> bool: return uniform.name == "wind_strength"
	)


func _materials_of(tree: Node3D) -> Array[ShaderMaterial]:
	var found: Array[ShaderMaterial] = []
	for mesh: MeshInstance3D in tree.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.get_surface_override_material_count():
			var material := mesh.get_active_material(i) as ShaderMaterial
			if material != null and material not in found:
				found.append(material)
	return found
