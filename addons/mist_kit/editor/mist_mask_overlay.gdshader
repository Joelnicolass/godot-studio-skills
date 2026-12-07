// Editor only: a MistField3D's mask drawn over the ground while the brush is up: pale where the mist
// can lie, red where it cannot.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform sampler2D mask : filter_linear, repeat_disable;

void fragment() {
	float m = texture(mask, UV).r;
	ALBEDO = mix(vec3(0.9, 0.2, 0.12), vec3(0.85, 0.92, 1.0), m);
	ALPHA = mix(0.5, 0.18, m);
}
