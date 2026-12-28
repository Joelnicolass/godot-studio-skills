extends SceneTree

## GrassKit's crown (wind/grass_crown.gdshaderinc, in sway_leaves.gdshader) in a real renderer (it
## renders, so it needs a window):
##   godot --path grasskit_lab --script res://checks/crown_check.gd [--rendering-method gl_compatibility|mobile]
## 1. Two cards at the same spot of a crown, one showing the camera its front and one its back: lit
##    the same (Godot turns a back face's normal before fragment() runs). With no crown they are the
##    same too.
## 2. Two cards at the crown's rim, tilted the mirror way (one shows the camera a side that faces into
##    the crown, the other a side that faces out), crown_soften 0.5, the light from the side: lit the
##    same, as the crown takes the side of each card that faces out of it. With no crown they differ.
## 3. A card deep in a crown and one at its rim, both facing the camera, crown_soften 0: the deep one
##    darker and cooler, by crown_inner against crown_outer.
## 4. A card moved after the crown is read (as the wind moves a leaf): its light stays as it was
##    where it rests. Read after the move instead, the light changes: what a crown that swayed would do.
## 5. The example's crown of cards (grove.gd, plain white cards, so only the light shows) in a light
##    from its right: card by card, the half away from the light is the lighter one (each card shows
##    the camera its face) and both are mottled; as one volume, the lit half is clearly brighter than
##    the shaded one, and each half is smoother.
## Prints CROWN CHECK PASS (exit 0) or CROWN CHECK FAIL: n. With CROWN_PNG=<folder> it also saves
## the frames; with CROWN_SHOTS=<folder>, the wind_3d example from beside its lone tree, frozen in
## its wind, card by card (crown_before.png) and as one volume (crown_after.png).

const LEAVES := "res://addons/grass_kit/wind/sway_leaves.gdshader"
const GROVE := "res://addons/grass_kit/examples/wind_3d/grove.gd"
const EXAMPLE := "res://addons/grass_kit/examples/wind_3d/wind_3d.tscn"
## Most a channel may differ between two cards lit the same, in 0..1 (two steps of 8 bits).
const TOLERANCE := 2.0 / 255.0
## A shader that reads the crown and moves the card by `push`, before or after reading it.
const MOVED := """shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
#include "res://addons/grass_kit/wind/grass_crown.gdshaderinc"
uniform vec3 push;
uniform bool read_after_the_move = false;
varying vec3 ball;
varying vec3 spot;
void vertex() {
	if (!read_after_the_move) {
		ball = grasskit_crown_ball(VERTEX, MODEL_MATRIX);
		spot = grasskit_crown_spot(VERTEX);
	}
	VERTEX += push;
	if (read_after_the_move) {
		ball = grasskit_crown_ball(VERTEX, MODEL_MATRIX);
		spot = grasskit_crown_spot(VERTEX);
	}
}
void fragment() {
	ALBEDO = grasskit_from_linear(vec3(0.6) * grasskit_crown_tint(spot));
	NORMAL = grasskit_crown_normal(NORMAL, ball, VIEW_MATRIX);
	ROUGHNESS = 0.9;
}
"""

var _fails := 0
var _world: Node3D
var _camera: Camera3D
var _png := OS.get_environment("CROWN_PNG")


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _initialize() -> void:
	print("CROWN renderer: %s" % RenderingServer.get_current_rendering_method())
	await _front_and_back()
	await _facing_in_and_out()
	await _deep_and_rim()
	await _at_rest()
	await _a_crown_of_cards()
	if not OS.get_environment("CROWN_SHOTS").is_empty():
		await _shots(OS.get_environment("CROWN_SHOTS"))
	print("CROWN CHECK %s" % ("PASS" if _fails == 0 else "FAIL: %d" % _fails))
	quit(0 if _fails == 0 else 1)


## A dark world lit from the right (or along `sun_along`), the camera on +Z looking down -Z.
func _stage(eye: Vector3, ambient: float, sun_along := Vector3(-1.0, -0.35, -0.45)) -> void:
	if _world != null:
		_world.queue_free()
		await process_frame
	_world = Node3D.new()
	root.add_child(_world)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = ambient
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	_world.add_child(world_environment)
	_camera = Camera3D.new()
	_camera.transform = Transform3D(Basis.IDENTITY, eye)
	_world.add_child(_camera)
	_camera.make_current()
	var sun := DirectionalLight3D.new()
	# It shines along its -Z: from the right, a little from above and the front.
	sun.transform = Transform3D(Basis.looking_at(sun_along), Vector3.ZERO)
	sun.light_energy = 0.9
	_world.add_child(sun)


func _frame(name: String) -> Image:
	for i in 8:
		await process_frame
	RenderingServer.force_draw(false, 0.02)
	var image := root.get_texture().get_image()
	if not _png.is_empty():
		image.save_png(_png.path_join("crown_%s_%s.png" % [name, RenderingServer.get_current_rendering_method()]))
	return image


func _leaves(texture: Texture2D = null) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(LEAVES) as Shader
	if texture != null:
		material.set_shader_parameter(&"albedo_texture", texture)
	material.set_shader_parameter(&"ao_strength", 0.0)
	material.set_shader_parameter(&"shade_variation", 0.0)
	return material


# A 0.5 m card on the XY plane, its front (Godot's clockwise winding) toward +Z or -Z, the normal
# with it.
func _card(front_to_z: float) -> ArrayMesh:
	var h := 0.25
	var corners := [Vector3(-h, h, 0), Vector3(h, h, 0), Vector3(h, -h, 0), Vector3(-h, -h, 0)]
	if front_to_z < 0.0:
		corners.reverse()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(corners)
	var normal := Vector3(0.0, 0.0, signf(front_to_z))
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([normal, normal, normal, normal])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _put(mesh: Mesh, material: Material, at: Vector3) -> void:
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.material_override = material
	model.position = at
	_world.add_child(model)


func _pixel(image: Image, at: Vector3) -> Color:
	var spot := _camera.unproject_position(at) * Vector2(image.get_size()) / Vector2(root.size)
	return image.get_pixelv(Vector2i(spot))


func _same(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) <= TOLERANCE and absf(a.g - b.g) <= TOLERANCE and absf(a.b - b.b) <= TOLERANCE


func _front_and_back() -> void:
	await _stage(Vector3(0.0, 0.0, 3.0), 0.15)
	var material := _leaves()
	# White tints: only the normal changes the light here.
	material.set_shader_parameter(&"crown_inner", Color.WHITE)
	material.set_shader_parameter(&"crown_outer", Color.WHITE)
	var front := Vector3(-0.4, 0.0, 0.0)
	var back := Vector3(0.4, 0.0, 0.0)
	_put(_card(1.0), material, front)
	_put(_card(-1.0), material, back)
	var shots: Array[Image] = []
	for soften in [-1.0, 0.5, 1.0]:
		# The card at the crown's right rim, a little in front of its centre: in each card's own
		# space, so both are at the same spot of their crowns.
		if soften < 0.0:
			GrassCrown.write(material, AABB())
		else:
			GrassCrown.write(material, AABB(Vector3(-1.6, -1.0, -1.4), Vector3(2.0, 2.0, 2.0)))
			material.set_shader_parameter(&"crown_soften", soften)
		var image := await _frame("front_back_%s" % soften)
		shots.append(image)
		var a := _pixel(image, front)
		var b := _pixel(image, back)
		var what := "no crown" if soften < 0.0 else "crown_soften %.1f" % soften
		_check(a.get_luminance() > 0.05 and _same(a, b), "%s: front %s and back %s lit the same" % [what, a, b])
	var lit := _pixel(shots[2], front).get_luminance()
	var plain := _pixel(shots[0], front).get_luminance()
	_check(
		lit > plain + 0.05,
		"at the lit rim, the crown's light is brighter than the card's own (%.3f > %.3f)" % [lit, plain]
	)


## A card turned `angle` around the vertical (its front toward +Z before the turn).
func _turned_card(angle: float) -> ArrayMesh:
	var arrays := _card(1.0).surface_get_arrays(0)
	var turn := Basis(Vector3.UP, angle)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in vertices.size():
		vertices[i] = turn * vertices[i]
		normals[i] = turn * normals[i]
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _facing_in_and_out() -> void:
	# The light straight from the right, so only how far each normal leans right lights it.
	await _stage(Vector3(0.0, 0.0, 3.0), 0.15, Vector3(-1.0, 0.0, 0.0))
	var material := _leaves()
	material.set_shader_parameter(&"crown_inner", Color.WHITE)
	material.set_shader_parameter(&"crown_outer", Color.WHITE)
	material.set_shader_parameter(&"crown_soften", 0.5)
	var inward := Vector3(-0.4, 0.0, 0.0)
	var outward := Vector3(0.4, 0.0, 0.0)
	# The side the camera sees leans into the crown (left) on one card, out of it (right) on the other.
	_put(_turned_card(-0.6), material, inward)
	_put(_turned_card(0.6), material, outward)
	# Each card at the crown's right rim, level with its centre, in its own space.
	GrassCrown.write(material, AABB(Vector3(-2.0, -1.0, -1.0), Vector3(2.0, 2.0, 2.0)))
	var image := await _frame("facing_in_out")
	var a := _pixel(image, inward)
	var b := _pixel(image, outward)
	_check(
		a.get_luminance() > 0.05 and _same(a, b),
		"crown_soften 0.5: a card facing into the crown and one facing out lit the same (%s, %s)" % [a, b]
	)
	GrassCrown.write(material, AABB())
	image = await _frame("facing_in_out_plain")
	a = _pixel(image, inward)
	b = _pixel(image, outward)
	_check(
		a.get_luminance() + 0.05 < b.get_luminance(),
		"with no crown they differ (%.3f < %.3f)" % [a.get_luminance(), b.get_luminance()]
	)


func _deep_and_rim() -> void:
	await _stage(Vector3(0.0, 0.0, 3.0), 0.15)
	var deep := _leaves()
	var rim := _leaves()
	var inner := Color(0.5, 0.6, 0.8)
	var outer := Color(1.0, 0.95, 0.85)
	for material in [deep, rim]:
		material.set_shader_parameter(&"crown_soften", 0.0)
		material.set_shader_parameter(&"crown_inner", inner)
		material.set_shader_parameter(&"crown_outer", outer)
	# The deep card at the crown's centre (depth under 0.2), the rim card past its edge (depth 1).
	GrassCrown.write(deep, AABB(Vector3(-2.0, -2.0, -2.0), Vector3(4.0, 4.0, 4.0)))
	GrassCrown.write(rim, AABB(Vector3(-2.0, -2.0, -6.0), Vector3(4.0, 4.0, 4.0)))
	_put(_card(1.0), deep, Vector3(-0.4, 0.0, 0.0))
	_put(_card(1.0), rim, Vector3(0.4, 0.0, 0.0))
	var image := await _frame("deep_rim")
	var a := _linear(_pixel(image, Vector3(-0.4, 0.0, 0.0)))
	var b := _linear(_pixel(image, Vector3(0.4, 0.0, 0.0)))
	var want := _linear(inner) / _linear(outer)
	var got := a / b
	_check(
		(got - want).abs() < Vector3(0.04, 0.04, 0.04),
		"deep against rim is crown_inner against crown_outer, in linear (%s, want %s)" % [got, want]
	)
	_check(a.z / a.x > b.z / b.x, "deeper is cooler")


func _at_rest() -> void:
	await _stage(Vector3(0.0, 0.0, 4.0), 0.15)
	var shader := Shader.new()
	shader.code = MOVED
	var material := ShaderMaterial.new()
	material.shader = shader
	# The card at the crown's right rim; the move takes it to the left one.
	GrassCrown.write(material, AABB(Vector3(-1.6, -1.0, -1.0), Vector3(2.0, 2.0, 2.0)))
	var rest := Vector3(0.0, 0.0, 0.0)
	var moved := Vector3(-1.2, 0.0, 0.0)
	_put(_card(1.0), material, rest)
	var still := _pixel(await _frame("rest"), rest)
	material.set_shader_parameter(&"push", moved - rest)
	var swayed := _pixel(await _frame("moved"), moved)
	_check(
		still.get_luminance() > 0.05 and _same(still, swayed),
		"a card moved after the crown is read keeps its light (%s, %s)" % [still, swayed]
	)
	material.set_shader_parameter(&"read_after_the_move", true)
	var flicker := _pixel(await _frame("moved_after"), moved)
	_check(
		flicker.get_luminance() + 0.05 < swayed.get_luminance(),
		(
			"read after the move, its light changes, as a crown that swayed would (%.3f < %.3f)"
			% [flicker.get_luminance(), swayed.get_luminance()]
		)
	)


func _a_crown_of_cards() -> void:
	await _stage(Vector3(0.0, 0.0, 3.6), 0.25)
	var grove := load(GROVE) as GDScript
	var center := Vector3(0.0, 0.0, 0.0)
	var mesh: ArrayMesh = grove.call(&"card_crown", 110, center, Vector3(2.4, 2.0, 2.4), 0.85, 7)
	var material := _leaves()
	material.set_shader_parameter(&"crown_inner", Color.WHITE)
	material.set_shader_parameter(&"crown_outer", Color.WHITE)
	_put(mesh, material, Vector3.ZERO)
	var off := _halves(await _frame("cards"))
	GrassCrown.fit(material, mesh)
	var on := _halves(await _frame("volume"))
	print("  card by card: lit %.3f, shaded %.3f, mottle %.3f / %.3f" % [off[0], off[1], off[2], off[3]])
	print("  one volume:   lit %.3f, shaded %.3f, mottle %.3f / %.3f" % [on[0], on[1], on[2], on[3]])
	_check(
		off[1] > off[0],
		"card by card, the half away from the light is the lighter one (each card shows the camera its face)"
	)
	_check(on[0] > on[1] + 0.05, "as one volume, the half the light comes from is the lit one")
	_check(on[2] + on[3] < 0.75 * (off[2] + off[3]), "and the crown is smoother (the light jumps less between cards)")


## The crown's pixels (not the black background), cut in a lit right half and a shaded left half:
## [lit mean, shaded mean, lit mottle, shaded mottle] of their luminance. The mottle is how much the
## light jumps between two crown pixels a few pixels apart: at every edge between two cards lit on
## their own, little inside one volume.
func _halves(image: Image) -> Array[float]:
	var step := 3
	var center := _camera.unproject_position(Vector3.ZERO).x / root.size.x * image.get_width()
	var sums := [0.0, 0.0]
	var counts := [0, 0]
	var jumps := [0.0, 0.0]
	var pairs := [0, 0]
	for y in range(0, image.get_height() - step, 2):
		for x in range(0, image.get_width() - step, 2):
			var here := image.get_pixel(x, y).get_luminance()
			if here < 0.02:
				continue
			var side := 0 if x > center else 1
			sums[side] += here
			counts[side] += 1
			for next in [image.get_pixel(x + step, y).get_luminance(), image.get_pixel(x, y + step).get_luminance()]:
				if next >= 0.02:
					jumps[side] += absf(next - here)
					pairs[side] += 1
	var out: Array[float] = []
	for side in 2:
		out.append(sums[side] / maxf(counts[side], 1.0))
	for side in 2:
		out.append(jumps[side] / maxf(pairs[side], 1.0))
	return out


## The example's grove, card by card and as one volume, from the same spot in a frozen wind.
func _shots(folder: String) -> void:
	if _world != null:
		_world.queue_free()
		_world = null
	GrassField3D.draw_anywhere = true
	var scene := (load(EXAMPLE) as PackedScene).instantiate()
	root.add_child(scene)
	var field := scene.get_node(^"GrassField3D") as GrassField3D
	field.wind.time_override = 3.0
	var camera := scene.get_node(^"Camera") as Camera3D
	var eye := Vector3(5.5, 3.2, 13.5)
	camera.global_transform = Transform3D(Basis.looking_at(Vector3(0.0, 3.3, 6.0) - eye), eye)
	camera.fov = 50.0
	var grove := scene.get_node(^"Grove")
	for crowns in [false, true]:
		grove.set(&"crowns", crowns)
		for i in 20:
			await process_frame
		RenderingServer.force_draw(false, 0.02)
		var name := "crown_after.png" if crowns else "crown_before.png"
		root.get_texture().get_image().save_png(folder.path_join(name))
	print("  shots in %s" % folder)
	scene.queue_free()
	GrassField3D.draw_anywhere = false


func _linear(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)
