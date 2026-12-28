class_name ImpostorPhotoMaterial
extends RefCounted

## A material that shows what a photo needs instead of the light: a copy of the original, with its own shader, plus a
## few lines at the end of its fragment(). Each camera chooses what it sees with a render layer: see `Shot`.
## The copy is compiled with IMPOSTOR_SHOT defined, so a shader can leave out what must not be in a photo (wind,
## distance fades, the light of the hour) with `#ifndef IMPOSTOR_SHOT`.

## What a camera sees, when its cull mask is `layer_of(shot)`.
enum Shot { COLOR, NORMAL, MATTER, DEPTH }

const FIRST_LAYER := 16
const TOKENS := '"[^"\\n]*"|//[^\\n]*|/\\*[\\s\\S]*?\\*/'
const INCLUDE := '#include\\s+"([^"]+)"'
const RENDER_MODE := "render_mode\\s+([^;]*);"
const SHADER_TYPE := "shader_type\\s+spatial\\s*;"
const NORMAL_MAP := """
		vec3 shot_map = NORMAL_MAP * 2.0 - 1.0;
		shot_map.z = sqrt(max(0.0, 1.0 - dot(shot_map.xy, shot_map.xy)));
		shot_normal = mix(shot_normal, mat3(TANGENT, BINORMAL, NORMAL) * shot_map, NORMAL_MAP_DEPTH);"""
const DEVELOP := """
	{
		uint shot = CAMERA_VISIBLE_LAYERS >> %du;
		vec3 shot_normal = NORMAL;%s
		vec3 shot_glow = %s;
		float shot_strength = max(shot_glow.r, max(shot_glow.g, shot_glow.b));
		float shot_lit = shot_strength / (1.0 + shot_strength);
		if (shot == 1u) {
			ALBEDO = mix(ALBEDO, shot_glow / max(shot_strength, 0.0001), shot_lit);
		} else if (shot == 2u) {
			// A triangle without a tangent gives a normal that is not a number: then, the one of its face.
			uvec3 shot_bits = floatBitsToUint(shot_normal) & uvec3(0x7f800000u);
			if (any(equal(shot_bits, uvec3(0x7f800000u))) || dot(shot_normal, shot_normal) < 0.0001) {
				shot_normal = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
				shot_normal *= shot_normal.z < 0.0 ? -1.0 : 1.0;
			}
			ALBEDO = normalize((INV_VIEW_MATRIX * vec4(shot_normal, 0.0)).xyz) * 0.5 + 0.5;
		} else if (shot == 4u) {
			ALBEDO = vec3(AO, ROUGHNESS, METALLIC);
		} else {
			ALBEDO = vec3(0.5 + (VERTEX.z + impostor_shot_away) / (2.0 * impostor_shot_deep), 1.0 - shot_lit, 0.0);
		}
	}
"""


## Receives the shader that Godot writes for a StandardMaterial3D: `inspect_native_shader_code()` hands it over to
## whoever is in this group, and that is the only way to ask for it.
class NativeShaderReader:
	extends Node

	const GROUP := &"_native_shader_source_visualizer"

	var code := ""

	func _inspect_shader(shader: RID) -> void:
		code = RenderingServer.shader_get_code(shader)

	## The shader code of a StandardMaterial3D or ORMMaterial3D.
	func read(material: BaseMaterial3D) -> String:
		# The editor has a window that listens too: it must not open.
		var others := get_tree().get_nodes_in_group(GROUP)
		for other in others:
			other.remove_from_group(GROUP)
		add_to_group(GROUP)
		code = ""
		material.inspect_native_shader_code()
		# It comes when the engine gets to its deferred calls.
		for i in 10:
			if code.is_empty():
				await get_tree().process_frame
		remove_from_group(GROUP)
		for other in others:
			other.add_to_group(GROUP)
		return code


static func layer_of(shot: Shot) -> int:
	return 1 << (FIRST_LAYER + shot)


## The copy of `material` for the photos. Null if its shader cannot be read, and then it says why.
static func make(material: Material, reader: NativeShaderReader) -> ShaderMaterial:
	var code := ""
	var from: Material = material if material != null else StandardMaterial3D.new()
	if from is BaseMaterial3D:
		from = from.duplicate()
		from.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_DISABLED
		from.proximity_fade_enabled = false
		code = await reader.read(from)
	elif from is ShaderMaterial and from.shader != null:
		code = with_includes(from.shader.code, from.shader.resource_path.get_base_dir())
	code = photo_code(code)
	if code.is_empty():
		push_error("ImpostorKit: %s has no fragment() to photograph." % from)
		return null
	var copy := ShaderMaterial.new()
	copy.shader = Shader.new()
	copy.shader.code = code
	for uniform in copy.shader.get_shader_uniform_list():
		var value: Variant = RenderingServer.material_get_param(from.get_rid(), uniform["name"])
		if value != null:
			RenderingServer.material_set_param(copy.get_rid(), uniform["name"], value)
		if from is ShaderMaterial and uniform["type"] == TYPE_OBJECT:
			var texture: Texture = from.shader.get_default_texture_parameter(uniform["name"])
			if texture != null:
				copy.shader.set_default_texture_parameter(uniform["name"], texture)
	# The copy borrows the textures of the original, so it has to outlive it.
	copy.set_meta(&"from", from)
	return copy


## Tells the material how far the camera is and how deep the photo, in meters.
static func set_distances(material: ShaderMaterial, away_m: float, deep_m: float) -> void:
	material.set_shader_parameter(&"impostor_shot_away", away_m)
	material.set_shader_parameter(&"impostor_shot_deep", deep_m)


## The code of a shader with its includes written in place, and without comments.
static func with_includes(code: String, folder: String) -> String:
	code = _without_comments(code)
	var found := RegEx.create_from_string(INCLUDE).search(code)
	while found != null:
		var path := found.get_string(1)
		if not path.contains("://"):
			path = folder.path_join(path).simplify_path()
		var file := load(path) as ShaderInclude
		var text := "" if file == null else with_includes(file.code, path.get_base_dir())
		code = code.substr(0, found.get_start()) + text + code.substr(found.get_end())
		found = RegEx.create_from_string(INCLUDE).search(code, found.get_start() + text.length())
	return code


## The code of a spatial shader that shows what each `Shot` needs. Empty if it has no fragment().
static func photo_code(code: String) -> String:
	code = _without_comments(code)
	var modes := RegEx.create_from_string(RENDER_MODE).search(code)
	var is_unshaded := modes != null and modes.get_string(1).contains("unshaded")
	var head := "\nuniform float impostor_shot_away;\nuniform float impostor_shot_deep = 1.0;\n"
	if modes == null:
		head = "\nrender_mode unshaded;" + head
	elif not is_unshaded:
		code = code.replace(modes.get_string(), "render_mode unshaded, %s;" % modes.get_string(1))
	var type := RegEx.create_from_string(SHADER_TYPE).search(code)
	if type == null:
		return ""
	var after := type.get_end() if modes == null else code.find(";", code.find("render_mode")) + 1
	code = code.insert(after, head)

	var develop := (
		DEVELOP
		% [
			FIRST_LAYER,
			NORMAL_MAP if code.contains("NORMAL_MAP") else "",
			"ALBEDO" if is_unshaded else "EMISSION",
		]
	)
	var body := _body_of(code, "light", 0)
	while body != Vector2i.ZERO:
		code = code.substr(0, code.rfind("void", body.x)) + code.substr(body.y)
		body = _body_of(code, "light", 0)
	body = _body_of(code, "fragment", 0)
	if body == Vector2i.ZERO:
		return ""
	while body != Vector2i.ZERO:
		var inside := code.substr(body.x + 1, body.y - body.x - 2)
		inside = RegEx.create_from_string("\\breturn\\s*;").sub(inside, "{%s\treturn; }" % develop, true) + develop
		code = code.substr(0, body.x + 1) + inside + code.substr(body.y - 1)
		body = _body_of(code, "fragment", body.x + inside.length())
	return "#define IMPOSTOR_SHOT\n" + code


static func _without_comments(code: String) -> String:
	var clean := ""
	var from := 0
	for found in RegEx.create_from_string(TOKENS).search_all(code):
		if not found.get_string().begins_with('"'):
			clean += code.substr(from, found.get_start() - from) + " "
			from = found.get_end()
	return clean + code.substr(from)


# From the `{` of a function to just after its `}`; zero if there is none after `from`.
static func _body_of(code: String, function: String, from: int) -> Vector2i:
	var found := RegEx.create_from_string("\\bvoid\\s+%s\\s*\\(\\s*\\)\\s*\\{" % function).search(code, from)
	if found == null:
		return Vector2i.ZERO
	var open := 1
	for i in range(found.get_end(), code.length()):
		if code[i] == "{":
			open += 1
		elif code[i] == "}":
			open -= 1
		if open == 0:
			return Vector2i(found.get_end() - 1, i + 1)
	return Vector2i.ZERO
