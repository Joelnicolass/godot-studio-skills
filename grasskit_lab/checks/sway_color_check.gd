extends SceneTree

## GrassKit's sway shaders against a StandardMaterial3D of the colour they should give (it renders,
## so it needs a window):
##   godot --path grasskit_lab --script res://checks/sway_color_check.gd [--rendering-method gl_compatibility]
## Each pair stands side by side in the same light: a quad with sway_leaves (its texture recoloured
## halfway to its palette) or sway_solid (moss on a face that looks up), and a StandardMaterial3D
## whose albedo is that mix worked out here, in linear. The two must read the same in every
## renderer: Compatibility takes colours as they are, so the shaders mix in linear. It also draws the
## wind particles, so their shader compiles. Prints SWAY COLOR CHECK PASS (exit 0) or
## SWAY COLOR CHECK FAIL: n. With SWAY_COLOR_PNG=<file> it also saves the frame.

const LEAVES := "res://addons/grass_kit/wind/sway_leaves.gdshader"
const SOLID := "res://addons/grass_kit/wind/sway_solid.gdshader"
const PARTICLES := "res://addons/grass_kit/wind/wind_particles.tscn"
const TEXTURE_SRGB := Color(0.62, 0.48, 0.3)
const TINT_SRGB := Color(0.9, 0.95, 0.8)
const LIGHT_SRGB := Color(0.5, 0.72, 0.36)
const DARK_SRGB := Color(0.14, 0.34, 0.2)
const MOSS_SRGB := Color(0.3, 0.6, 0.2)
const RECOLOR := 0.5
const MOSS := 0.7
## Most a channel may differ between a pair, in 0..1 (two steps of 8 bits).
const TOLERANCE := 2.0 / 255.0

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _initialize() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	var eye := Vector3(0.0, 1.6, 3.2)
	camera.transform = Transform3D(Basis.looking_at(-eye), eye)
	world.add_child(camera)
	camera.make_current()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 20.0, 0.0)
	sun.shadow_enabled = false
	world.add_child(sun)

	var texture := ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGBA8))
	var image := texture.get_image()
	image.fill(TEXTURE_SRGB)
	texture.update(image)

	# Leaves: facing the camera, the texture tinted then half recoloured by its brightness.
	var leaves := ShaderMaterial.new()
	leaves.shader = load(LEAVES) as Shader
	leaves.set_shader_parameter(&"albedo_texture", texture)
	leaves.set_shader_parameter(&"tint", TINT_SRGB)
	leaves.set_shader_parameter(&"recolor", RECOLOR)
	leaves.set_shader_parameter(&"light_color", LIGHT_SRGB)
	leaves.set_shader_parameter(&"dark_color", DARK_SRGB)
	leaves.set_shader_parameter(&"ao_strength", 0.0)
	leaves.set_shader_parameter(&"shade_variation", 0.0)
	var base := _lin(TEXTURE_SRGB) * _lin(TINT_SRGB)
	var brightness := base.dot(Vector3(0.3, 0.59, 0.11))
	var t := smoothstep(0.1, 0.75, brightness)
	var palette := _lin(DARK_SRGB).lerp(_lin(LIGHT_SRGB), t)
	var leaves_expected := base.lerp(palette, RECOLOR)
	# A QuadMesh faces +Z: turned so it faces the camera.
	var card := QuadMesh.new()
	card.size = Vector2(0.5, 0.5)
	_pair(world, card, leaves, leaves_expected, 0.95, Basis.looking_at(-camera.position.normalized()))

	# Solid: a flat face that looks up, with moss.
	var solid := ShaderMaterial.new()
	solid.shader = load(SOLID) as Shader
	solid.set_shader_parameter(&"albedo_texture", texture)
	solid.set_shader_parameter(&"tint", TINT_SRGB)
	solid.set_shader_parameter(&"moss_color", MOSS_SRGB)
	solid.set_shader_parameter(&"moss_amount", MOSS)
	solid.set_shader_parameter(&"ao_strength", 0.0)
	solid.set_shader_parameter(&"shade_variation", 0.0)
	var solid_expected := base.lerp(_lin(MOSS_SRGB), MOSS)
	# A PlaneMesh faces +Y.
	var face := PlaneMesh.new()
	face.size = Vector2(0.5, 0.5)
	_pair(world, face, solid, solid_expected, -0.75, Basis.IDENTITY)

	var particles := (load(PARTICLES) as PackedScene).instantiate()
	world.add_child(particles)

	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var png := OS.get_environment("SWAY_COLOR_PNG")
	if not png.is_empty():
		frame.save_png(png)
	print("SWAY COLOR renderer: %s" % RenderingServer.get_current_rendering_method())
	_compare(frame, camera, 0.95, "sway_leaves (texture, tint, recolour)")
	_compare(frame, camera, -0.75, "sway_solid (texture, tint, moss)")
	print("SWAY COLOR CHECK %s" % ("PASS" if _fails == 0 else "FAIL: %d" % _fails))
	quit(0 if _fails == 0 else 1)


# `mesh` with the shader at x, and with a StandardMaterial3D of `expected` (linear) beside it.
func _pair(world: Node3D, mesh: Mesh, shader: ShaderMaterial, expected: Vector3, x: float, basis: Basis) -> void:
	var reference := StandardMaterial3D.new()
	reference.albedo_color = Color(expected.x, expected.y, expected.z).linear_to_srgb()
	reference.roughness = 0.95 if x < 0.0 else 0.9
	reference.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	reference.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	reference.cull_mode = BaseMaterial3D.CULL_DISABLED
	shader.set_shader_parameter(&"roughness", reference.roughness)
	for side in 2:
		var quad := MeshInstance3D.new()
		quad.mesh = mesh
		quad.material_override = shader if side == 0 else reference
		quad.transform = Transform3D(basis, Vector3(x + (0.0 if side == 0 else 0.6), 0.0, 0.0))
		world.add_child(quad)


func _compare(frame: Image, camera: Camera3D, x: float, what: String) -> void:
	var at_shader := camera.unproject_position(Vector3(x, 0.0, 0.0))
	var at_reference := camera.unproject_position(Vector3(x + 0.6, 0.0, 0.0))
	var a := _average(frame, at_shader)
	var b := _average(frame, at_reference)
	var worst := maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))
	_check(worst <= TOLERANCE, "%s matches its StandardMaterial3D: %s vs %s (%.4f)" % [what, a, b, worst])


func _average(frame: Image, at: Vector2) -> Color:
	var sum := Color(0.0, 0.0, 0.0, 0.0)
	var n := 0
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			sum += frame.get_pixelv(Vector2i(at) + Vector2i(dx, dy))
			n += 1
	return sum / float(n)


func _lin(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)
