class_name GrassMotion
extends RefCounted

## The two ways to draw what the wind moves. Sharp: Godot works out where each vertex is and where it was a frame
## ago (its shader names TIME), so TAA, FSR 2 and MetalFX leave no trail behind it. Plain: only where it is, which
## costs less. `GrassQuality.sharp_in_wind` and `GrassSway.sharp_in_wind` use it; a game does not need to.
## The editor always draws sharp, so that a scene saved there keeps its own shaders. Outside Forward+ there is no
## smoothing that looks at the frame before and nothing is worked out twice, so every shader stays as it is.

# While the wind blows this is TIME too, but Godot does not take it for something that moves. With the wind still
# (`GrassWind.time_override`) it is 0.
const _SAME_CLOCK := "#define TIME grasskit_wind_flow.z\n"
# A shader with one of these uniforms reads the wind: the sway's, and the blades'.
const _MOVED_BY_WIND: Array[StringName] = [&"sway_bend_m", &"wind_response"]

# The plain shader of each shader (itself, if the wind does not move it), and the other way around.
static var _plain: Dictionary[Shader, Shader] = {}
static var _sharp: Dictionary[Shader, Shader] = {}


## Gives `material` the sharp or the plain way of its shader. Its uniforms stay. A shader that the wind of the kit
## does not move stays as it is.
static func apply(material: ShaderMaterial, is_sharp: bool) -> void:
	if material == null or material.shader == null or Engine.is_editor_hint():
		return
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		return
	var shader := material.shader
	if is_sharp and shader in _sharp:
		material.shader = _sharp[shader]
	elif not is_sharp and shader not in _sharp:
		material.shader = _plain_of(shader)


static func _plain_of(shader: Shader) -> Shader:
	if shader not in _plain and not _is_moved_by_wind(shader):
		_plain[shader] = shader
	if shader not in _plain:
		var plain := Shader.new()
		# The files it includes are looked for from its path. A shader may be saved inside of a scene, or nowhere: the
		# number keeps the path from being the one of another.
		if not shader.resource_path.is_empty():
			var name := "plain_%d.gdshader" % shader.get_instance_id()
			plain.resource_path = shader.resource_path.get_base_dir().path_join(name)
		plain.code = _SAME_CLOCK + shader.code
		_plain[shader] = plain
		_sharp[plain] = shader
	return _plain[shader]


static func _is_moved_by_wind(shader: Shader) -> bool:
	return shader.get_shader_uniform_list().any(
		func(uniform: Dictionary) -> bool: return StringName(uniform.name) in _MOVED_BY_WIND
	)
