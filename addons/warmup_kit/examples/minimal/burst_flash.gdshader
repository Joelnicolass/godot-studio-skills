shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(1.0, 0.55, 0.2, 1.0);
uniform float rim_power : hint_range(0.5, 8.0) = 2.0;

void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), rim_power);
	ALBEDO = tint.rgb * (0.4 + rim);
	ALPHA = clamp(0.25 + rim, 0.0, 1.0);
}
