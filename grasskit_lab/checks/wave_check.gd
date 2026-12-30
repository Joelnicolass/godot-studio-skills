extends SceneTree

## GrassKit's wave (GrassWind.show_wave) in a real renderer (it renders, so it needs a window):
##   godot --path grasskit_lab --script res://checks/wave_check.gd [--rendering-method gl_compatibility|mobile]
## A strip of grass and three posts, seen from the side by a camera with no perspective, the wind frozen.
## 1. With the crest 4 m from the middle, the grass and the post there stand a wave higher; the post in the middle and
##    the one far beyond stay where they were. A post with no sway at all is lifted as well.
## 2. The post leans out of the wave's way.
## 3. A height of 0: the frame of before, pixel by pixel.
## Prints WAVE CHECK PASS (exit 0) or WAVE CHECK FAIL: n. With WAVE_PNG=<file> it also saves the frame of the wave.

const SOLID := "res://addons/grass_kit/wind/sway_solid.gdshader"
const SKY := Color(1.0, 0.0, 1.0)
const HIGH := 1.0
const CREST := 4.0
const POSTS: Array[float] = [0.0, 4.0, 9.0]
const TALL := 2.0
# In line with the posts, which stand before the grass.
const MIDDLE := Vector3(0.0, 0.0, 2.0)

var _fails := 0
var _camera: Camera3D


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _initialize() -> void:
	root.size = Vector2i(960, 540)
	var world := Node3D.new()
	root.add_child(world)
	_camera = Camera3D.new()
	_camera.set_orthogonal(12.0, 0.1, 60.0)
	_camera.position = Vector3(3.0, 3.0, 20.0)
	_camera.environment = Environment.new()
	_camera.environment.background_mode = Environment.BG_COLOR
	_camera.environment.background_color = SKY
	_camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_camera.environment.ambient_light_color = Color.GRAY
	world.add_child(_camera)
	_camera.make_current()
	for i in POSTS.size():
		_add_post(world, POSTS[i], 0.05 if i != 1 else 0.0)
	_add_grass(world)
	# The first frames: the field finds its cells and the shaders compile.
	for i in 30:
		await process_frame
	var still := await _shot()
	var grass := _top_around(still, CREST - 1.0)

	GrassWind.show_wave(MIDDLE, CREST, 0.0, HIGH, 1.5)
	var lifted := await _shot()
	if OS.has_environment("WAVE_PNG"):
		lifted.save_png(OS.get_environment("WAVE_PNG"))
	var post := _top(lifted, CREST)
	_check(absf(post - TALL - HIGH) < 0.06, "a post with no sway on the crest: its top at %.2f m" % post)
	_check(absf(_top(lifted, 0.0) - TALL) < 0.06, "the one in the middle: %.2f m" % _top(lifted, 0.0))
	_check(absf(_top(lifted, 9.0) - TALL) < 0.06, "the one far beyond: %.2f m" % _top(lifted, 9.0))
	var gained := _top_around(lifted, CREST - 1.0) - grass
	# From the side one sees the highest blade of the row: somewhere along it is the crest, a circle.
	_check(absf(gained - HIGH) < 0.15, "the grass a metre before it: %.2f m higher" % gained)

	GrassWind.show_wave(MIDDLE, CREST - 1.0, 0.0, 0.01, 1.5, 0.3)
	_check(_middle_of_top(await _shot()) > CREST + 0.1, "ahead of the crest a post leans away from it")
	GrassWind.show_wave(MIDDLE, CREST + 1.0, 0.0, 0.01, 1.5, 0.3)
	_check(_middle_of_top(await _shot()) < CREST - 0.1, "and behind it, back")

	GrassWind.show_wave(Vector3.ZERO, 0.0, 0.0, 0.0)
	var after := await _shot()
	_check(after.get_data() == still.get_data(), "over: the frame of before")
	print("WAVE CHECK %s" % ("PASS" if _fails == 0 else "FAIL: %d" % _fails))
	quit(0 if _fails == 0 else 1)


func _add_post(world: Node3D, x: float, bend_m: float) -> void:
	var post := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.2, TALL, 0.2)
	box.subdivide_height = 8
	# Its foot on the ground: the wave leans by the height over the model's own zero.
	var mesh := ArrayMesh.new()
	var arrays := box.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		vertices[i].y += TALL * 0.5
	arrays[Mesh.ARRAY_VERTEX] = vertices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	post.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = load(SOLID) as Shader
	material.set_shader_parameter(&"sway_bend_m", bend_m)
	material.set_shader_parameter(&"sway_wobble_m", 0.0)
	material.set_shader_parameter(&"sway_height_m", TALL)
	post.material_override = material
	post.position = MIDDLE + Vector3(x, 0.0, 0.0)
	post.extra_cull_margin = 4.0
	world.add_child(post)


func _add_grass(world: Node3D) -> void:
	var field := GrassField3D.new()
	field.ground = GrassGround.new()
	field.ground.area = Rect2(-40.0, -40.0, 80.0, 80.0)
	field.ground.texel_size = 1.0
	field.look = GrassLook.new()
	field.quality = GrassQuality.new()
	field.quality.radius = 30.0
	field.wind = GrassWind.new()
	field.wind.time_override = 1.0
	field.wind.strength = 0.0
	world.add_child(field)


func _shot() -> Image:
	for i in 4:
		await process_frame
	RenderingServer.force_draw(false, 0.016)
	return root.get_texture().get_image()


# The height, in metres, of the highest thing at `x` metres.
func _top(image: Image, x: float) -> float:
	var column := (
		_camera.unproject_position(Vector3(x, 0.0, 0.0)).x * image.get_width() / root.get_visible_rect().size.x
	)
	for y in image.get_height():
		if not _is_sky(image.get_pixel(int(column), y)):
			return _camera.project_position(_to_view(image, Vector2(column, y)), 10.0).y
	return -INF


# The highest of the grass half a metre to each side of `x`: no two blades are as tall.
func _top_around(image: Image, x: float) -> float:
	var top := -INF
	for i in 21:
		top = maxf(top, _top(image, x - 0.5 + i * 0.05))
	return top


# Where the top of the post on CREST is, along x (m).
func _middle_of_top(image: Image) -> float:
	for y in image.get_height():
		var sum := 0.0
		var count := 0
		for x in image.get_width():
			var place := _camera.project_position(_to_view(image, Vector2(x, y)), 10.0).x
			if absf(place - CREST) < 1.5 and not _is_sky(image.get_pixel(x, y)):
				sum += place
				count += 1
		if count > 0:
			return sum / count
	return INF


func _to_view(image: Image, pixel: Vector2) -> Vector2:
	return pixel * root.get_visible_rect().size.x / image.get_width()


func _is_sky(color: Color) -> bool:
	return absf(color.r - SKY.r) + absf(color.g - SKY.g) + absf(color.b - SKY.b) < 0.1
