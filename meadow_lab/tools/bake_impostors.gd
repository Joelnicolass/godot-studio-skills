extends SceneTree

# Bakes the cards the far firs are drawn with (TreeImpostor): for each model, FRAMES views round its
# trunk, its colour and its normals, side by side in trees/impostors/<model>_albedo.png and
# _normal.png, and trees/impostors/<model>.tres. Each of its materials is drawn unshaded through a
# copy of its own shader that writes its colour, or its normal in view space (with its normal map),
# so the cards keep the trees' crown shading and needles. The wind is held calm. Only the first
# MeshInstance3D is baked, the one MeadowTrees draws.
# It needs a GPU, so a window:
#   godot --path meadow_lab -s res://tools/bake_impostors.gd
# then import the new pictures: godot --headless --path meadow_lab --import

const MODELS: PackedStringArray = ["fir_tree_b", "fir_tree_c", "fir_sapling_a", "fir_sapling_b", "fir_sapling_c"]
const FRAMES := 8
const HEIGHT_PX := 512
const OUT := "res://trees/impostors/"
# Appended to fragment() in the normal pass: the normal as the lit shader would end with it.
const NORMAL_OUT := """
	vec2 bake_xy = NORMAL_MAP.xy * 2.0 - 1.0;
	vec3 bake_map = vec3(bake_xy, sqrt(max(0.0, 1.0 - dot(bake_xy, bake_xy))));
	vec3 bake_normal = normalize(mix(NORMAL, TANGENT * bake_map.x + BINORMAL * bake_map.y + NORMAL * bake_map.z, NORMAL_MAP_DEPTH));
	ALBEDO = bake_normal * 0.5 + 0.5;
"""
# Appended to fragment() in a shader that cuts its cards: it cuts them itself and draws what it keeps
# opaque, so the edges are not blended into the background.
const CUT_OUT := """
	if (ALPHA < ALPHA_SCISSOR_THRESHOLD) {
		discard;
	}
	ALPHA = 1.0;
"""

var _viewport: SubViewport
var _camera: Camera3D


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	GrassWind.write_calm()
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	# Linear and unclamped: the colours and the normals come out as the shaders wrote them.
	_viewport.use_hdr_2d = true
	# A viewport takes the project's 3D scaling, smoothing and level of detail: here every pixel is
	# drawn, sharp, from the whole model.
	_viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	_viewport.scaling_3d_scale = 1.0
	_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_viewport.use_taa = false
	_viewport.mesh_lod_threshold = 0.0
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	# A black background, opaque (the viewport keeps no alpha here): the cut is taken from the normal
	# pass, where nothing the tree draws is black.
	var black := Environment.new()
	black.background_mode = Environment.BG_COLOR
	black.background_color = Color.BLACK
	_camera.environment = black
	_viewport.add_child(_camera)
	for model in MODELS:
		await _bake(model)
	quit(0)


func _bake(model: String) -> void:
	var scene := (load("res://trees/%s.glb" % model) as PackedScene).instantiate() as Node3D
	var shapes := scene.find_children("*", "MeshInstance3D", true, false)
	for extra in shapes.slice(1):
		(extra as MeshInstance3D).visible = false
	var shape := shapes[0] as MeshInstance3D
	var holder := Node3D.new()
	holder.add_child(scene)
	_viewport.add_child(holder)

	# The card: the widest reach round the trunk, from the lowest point to the highest.
	var to_root := Transform3D.IDENTITY
	var node: Node = shape
	while node != scene:
		to_root = (node as Node3D).transform * to_root
		node = node.get_parent()
	var reach := 0.0
	var low := INF
	var high := -INF
	for surface in shape.mesh.get_surface_count():
		for vertex in shape.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			var at := to_root * vertex
			reach = maxf(reach, Vector2(at.x, at.z).length())
			low = minf(low, at.y)
			high = maxf(high, at.y)
	reach *= 1.02
	high += (high - low) * 0.01
	var size := Vector2(reach * 2.0, high - low)
	var width_px := int(round(HEIGHT_PX * size.x / size.y / 2.0)) * 2
	_viewport.size = Vector2i(width_px, HEIGHT_PX)
	_camera.size = size.y
	_camera.position = Vector3(0.0, (low + high) * 0.5, reach + 20.0)
	_camera.near = 1.0
	_camera.far = reach * 2.0 + 40.0

	var colour_pass: Array[Material] = []
	var normal_pass: Array[Material] = []
	for surface in shape.mesh.get_surface_count():
		var material := shape.get_active_material(surface) as ShaderMaterial
		colour_pass.append(_copy(material, false))
		normal_pass.append(_copy(material, true))

	var colour := Image.create(width_px * FRAMES, HEIGHT_PX, false, Image.FORMAT_RGBAF)
	var normals := Image.create(width_px * FRAMES, HEIGHT_PX, false, Image.FORMAT_RGBAF)
	for frame in FRAMES:
		# The model turned the other way: the camera looks from TAU * frame / FRAMES round it.
		holder.rotation.y = -TAU * frame / FRAMES
		for pass_index in 2:
			var materials := colour_pass if pass_index == 0 else normal_pass
			for surface in materials.size():
				shape.set_surface_override_material(surface, materials[surface])
			for i in 4:
				await RenderingServer.frame_post_draw
			var picture := _viewport.get_texture().get_image()
			picture.convert(Image.FORMAT_RGBAF)
			(colour if pass_index == 0 else normals).blit_rect(picture, Rect2i(Vector2i.ZERO, picture.get_size()), Vector2i(width_px * frame, 0))
	holder.queue_free()

	# The cut: an encoded normal (0.5 + 0.5 * n) is never black, the background is. The colour to
	# sRGB, as a picture keeps it. Both spread their colours into the cut-away pixels, so their
	# smaller mipmaps do not darken the edges.
	for y in HEIGHT_PX:
		for x in width_px * FRAMES:
			var n := normals.get_pixel(x, y)
			n.a = 1.0 if n.r + n.g + n.b > 0.1 else 0.0
			normals.set_pixel(x, y, n)
			var c := colour.get_pixel(x, y).linear_to_srgb()
			c.a = n.a
			colour.set_pixel(x, y, c)
	colour.convert(Image.FORMAT_RGBA8)
	normals.convert(Image.FORMAT_RGBA8)
	colour.fix_alpha_edges()
	normals.fix_alpha_edges()
	for kind: String in ["albedo", "normal"]:
		var picture: String = OUT + model + "_" + kind + ".png"
		(colour if kind == "albedo" else normals).save_png(picture)
		# Compressed for the GPU, with mipmaps; the normals as they are (not as a normal map).
		if not FileAccess.file_exists(picture + ".import"):
			var settings := FileAccess.open(picture + ".import", FileAccess.WRITE)
			settings.store_string("[remap]\n\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\n\n[params]\n\n"
				+ "compress/mode=2\nmipmaps/generate=true\n" + ("compress/normal_map=2\n" if kind == "normal" else ""))

	# Written as text: the pictures are not imported yet, so they cannot be loaded and saved.
	var text := FileAccess.open(OUT + model + ".tres", FileAccess.WRITE)
	text.store_string(("[gd_resource type=\"Resource\" script_class=\"TreeImpostor\" format=3]\n\n"
		+ "[ext_resource type=\"Script\" path=\"res://trees/tree_impostor.gd\" id=\"1_script\"]\n"
		+ "[ext_resource type=\"Texture2D\" path=\"%s_albedo.png\" id=\"2_albedo\"]\n"
		+ "[ext_resource type=\"Texture2D\" path=\"%s_normal.png\" id=\"3_normal\"]\n\n"
		+ "[resource]\nscript = ExtResource(\"1_script\")\nresource_name = \"%s\"\n"
		+ "albedo = ExtResource(\"2_albedo\")\nnormal = ExtResource(\"3_normal\")\n"
		+ "frames = %d\nsize = Vector2(%.4f, %.4f)\nbottom = %.4f\n")
		% [OUT + model, OUT + model, model, FRAMES, size.x, size.y, low])
	print("baked %s: card %.2f x %.2f m from %.2f m, %d x %d px a view" % [model, size.x, size.y, low, width_px, HEIGHT_PX])


# A copy of `material` drawn unshaded, writing its colour, or its normal (`write_normal`); no shade
# varied by place, so each card takes its own where it stands.
func _copy(material: ShaderMaterial, write_normal: bool) -> ShaderMaterial:
	var code := material.shader.code
	var mode := code.find("render_mode ")
	code = code.insert(mode + "render_mode ".length(), "unshaded, ")
	var added := NORMAL_OUT if write_normal else ""
	if code.contains("ALPHA_SCISSOR_THRESHOLD"):
		added += CUT_OUT
	# Before the brace that closes fragment().
	var depth := 0
	var at := code.find("{", code.find("void fragment()"))
	while at < code.length():
		if code[at] == "{":
			depth += 1
		elif code[at] == "}":
			depth -= 1
			if depth == 0:
				break
		at += 1
	code = code.insert(at, added)
	var shader := Shader.new()
	shader.code = code
	var copy := material.duplicate() as ShaderMaterial
	copy.shader = shader
	copy.set_shader_parameter(&"shade_variation", 0.0)
	copy.set_shader_parameter(&"tone_variation", 0.0)
	return copy
