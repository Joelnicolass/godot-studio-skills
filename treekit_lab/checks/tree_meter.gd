extends RefCounted

## Looks at a trunk and a leaf drawn with the shaders of a tree, and measures how they move: treekit_lab's check uses it
## with the shaders of the kit, and tools/check_skill_code.py with the ones that join it to other kits.

const TALL_M := 2.0

var scene: SceneTree
var camera: Camera3D
var world := Node3D.new()
var bark := ShaderMaterial.new()
var leaves := ShaderMaterial.new()
var held: Node3D
var loose: Node3D


func _init(tree: SceneTree, bark_shader: Shader, leaf_shader: Shader) -> void:
	scene = tree
	tree.root.add_child(world)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color.WHITE
	world.add_child(air)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.6
	camera.position = Vector3(0.0, 1.1, 5.0)
	world.add_child(camera)
	bark.shader = bark_shader
	leaves.shader = leaf_shader
	leaves.set_shader_parameter(&"leaf_color", plain(Color.WHITE))
	bark.set_shader_parameter(&"tint", Color.RED)
	leaves.set_shader_parameter(&"tint", Color.BLUE)
	for part in parts():
		part.set_shader_parameter(&"wind_dir", Vector2(1.0, 0.0))
		part.set_shader_parameter(&"tall_m", TALL_M)
		part.set_shader_parameter(&"lean_m", 0.5)
	world.add_child(strip(0.0, 1.6, 0.0, bark))
	held = strip(1.6, TALL_M, 0.0, leaves)
	loose = strip(1.6, TALL_M, 1.0, leaves)
	world.add_child(held)
	world.add_child(loose)


func parts() -> Array[ShaderMaterial]:
	return [bark, leaves]


## What is wrong with how they move and how they look at night. `blow` sets how strong the wind is.
func problems(blow: Callable) -> PackedStringArray:
	var found := PackedStringArray()
	var still := await _moves(blow, 0.0)
	if still.lean >= 1.0 or still.own >= 1.0:
		found.append("with no wind the tree is not still: %s" % still)
	var windy := await _moves(blow, 1.0)
	if windy.lean <= 6.0:
		found.append("the wind does not lean it: %s" % windy)
	# The leaf is a bit higher than the end of the trunk, so it leans a bit more.
	if windy.apart >= 1.0 + windy.lean * 0.15:
		found.append("the leaf leaves its trunk: %s" % windy)
	if windy.own <= 3.0:
		found.append("the tip of a branch does not move on its own: %s" % windy)
	loose.hide()
	var spot := Vector2i(camera.unproject_position(Vector3(0.0, 0.3, 0.0)))
	var day := (await picture()).get_pixelv(spot)
	bark.set_shader_parameter(&"night", 1.0)
	var night := (await picture()).get_pixelv(spot)
	if day.s < 0.9 or night.s > 0.8 or night.v >= day.v:
		found.append("at night there is not less colour: %s, %s" % [day, night])
	return found


## The same colour all over.
static func plain(color: Color) -> Texture2D:
	var texture := GradientTexture2D.new()
	texture.gradient = Gradient.new()
	texture.gradient.colors = [color, color]
	return texture


## A strip that stands from one height to another, painted like the leaves of the program. With `looks_up`, its normals
## are like those of a clump.
static func strip(
	low: float, high: float, tip: float, material: ShaderMaterial, looks_up := false, is_mirrored := false
) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		for corner: Vector2 in [
			Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)
		]:
			var up := (i + corner.y) / 12.0
			tool.set_color(Color(1.0, 1.0, 0.3))
			tool.set_uv(Vector2(1.0 - corner.x if is_mirrored else corner.x, 1.0 - up))
			tool.set_uv2(Vector2(tip, 0.0))
			tool.set_normal(Vector3.UP if looks_up else Vector3.BACK)
			tool.add_vertex(Vector3((corner.x - 0.5) * 0.2, lerpf(low, high, up), 0.0))
	tool.generate_tangents()
	var made := MeshInstance3D.new()
	made.mesh = tool.commit()
	made.material_override = material
	return made


func picture() -> Image:
	for i in 3:
		await scene.process_frame
		# macOS does not draw a window that is covered.
		RenderingServer.force_draw()
	return scene.root.get_texture().get_image()


# While a gust goes by, in pixels: how much the top of the trunk moves, how far from it the leaf that is held goes, and
# how far from that one goes the tip of a branch.
func _moves(blow: Callable, strength: float) -> Dictionary[String, float]:
	blow.call(strength)
	# A wind may take a while to change.
	for i in 90:
		await scene.process_frame
	var trunk_row := _row_of(1.55)
	var leaf_row := _row_of(1.65)
	var top := _row_of(1.85)
	var least := INF
	var most := -INF
	var moves: Dictionary[String, float] = {"lean": 0.0, "apart": 0.0, "own": 0.0}
	for i in 12:
		for j in 24:
			await scene.process_frame
		# In a covered window nothing is drawn, and the clock of the shaders stands still.
		RenderingServer.force_draw(true, 0.4)
		held.show()
		loose.hide()
		var one := await picture()
		var trunk := _middle_of(one, trunk_row, 0)
		least = minf(least, trunk)
		most = maxf(most, trunk)
		moves.apart = maxf(moves.apart, absf(_middle_of(one, leaf_row, 2) - trunk))
		var with_trunk := _middle_of(one, top, 2)
		held.hide()
		loose.show()
		moves.own = maxf(moves.own, absf(_middle_of(await picture(), top, 2) - with_trunk))
	held.show()
	moves.lean = maxf(most - least, absf(most - camera.unproject_position(Vector3.ZERO).x))
	return moves


func _row_of(height: float) -> int:
	return int(camera.unproject_position(Vector3(0.0, height, 0.0)).y)


# The middle of what has more of a colour (0 red, 2 blue) in a row of the picture.
func _middle_of(seen: Image, row: int, channel: int) -> float:
	var sum := 0.0
	var count := 0
	for x in seen.get_width():
		var pixel := seen.get_pixel(x, row)
		if pixel[channel] > 0.05 and pixel[channel] > pixel[2 - channel] * 2.0:
			sum += x
			count += 1
	return sum / count if count > 0 else NAN
