class_name TrailFx
extends Trail3D
## A Trail3D that shows whichever way it moves and keeps its colours on the web. Copy it into the game and use it in
## place of Trail3D: the inspector is the same.
##
## Two things Godot 4.8 gets wrong, put right here: in Billboard, a trail that moves along its node's Y has no width
## (at an angle, less than you asked for); in Compatibility its colours come out too dark and saturated.

# The engine's own trail shader, with the colour turned back to sRGB where the renderer writes sRGB.
const _CODE := """shader_type spatial;
render_mode %s, depth_draw_never, unshaded, cull_disabled;

void vertex() {
	if (dot(CUSTOM0.xyz, CUSTOM0.xyz) > 0.0) {
		vec3 eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		VERTEX += CUSTOM0.w * normalize(cross(VERTEX - eye, CUSTOM0.xyz));
	}
}

void fragment() {
	vec3 linear = COLOR.rgb;
	vec3 srgb = 1.055 * pow(linear, vec3(1.0 / 2.4)) - 0.055;
	srgb = mix(srgb, linear * 12.92, lessThan(linear, vec3(0.0031308)));
	ALBEDO = OUTPUT_IS_SRGB ? srgb : linear;
	ALPHA = COLOR.a;
}
"""

# One shader per blend, shared by every trail.
static var _shaders: Dictionary[String, Shader] = {}

var _last := Vector3.INF


func _ready() -> void:
	# After whatever moves it: Godot records the trail once every _process of the frame has run.
	process_priority = 1000
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		_fix_color()


func _process(_delta: float) -> void:
	var motion := global_position - _last
	_last = global_position
	if mesh_alignment != MESH_ALIGNMENT_BILLBOARD or not motion.is_finite() or motion.is_zero_approx():
		return
	# Any Y across the motion gives the full width.
	global_basis = Basis.looking_at(motion, Vector3.RIGHT if absf(motion.normalized().y) > 0.9 else Vector3.UP)


func _fix_color() -> void:
	if material_mode == MATERIAL_MODE_CUSTOM:
		return
	var blend := "blend_add" if material_mode == MATERIAL_MODE_ADD else "blend_mix"
	if not _shaders.has(blend):
		_shaders[blend] = Shader.new()
		_shaders[blend].code = _CODE % blend
	var fixed := ShaderMaterial.new()
	fixed.shader = _shaders[blend]
	# The mode first: Godot ignores a material set in any other.
	material_mode = MATERIAL_MODE_CUSTOM
	material = fixed
