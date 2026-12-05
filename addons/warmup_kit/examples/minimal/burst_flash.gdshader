shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(1.0, 0.55, 0.2, 1.0);
uniform float rim_power : hint_range(0.5, 8.0) = 2.0;

// Colours between the renderer's space and linear: Forward+ and Mobile take `source_color` colours
// and textures and ALBEDO in linear, Compatibility (the web's) as they are. The math is done in
// linear, so it looks the same in every renderer; outside Compatibility both do nothing.
vec3 to_linear(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
#else
	return c;
#endif
}

vec3 from_linear(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	c = max(c, vec3(0.0));
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308)));
#else
	return c;
#endif
}

void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), rim_power);
	ALBEDO = from_linear(to_linear(tint.rgb) * (0.4 + rim));
	ALPHA = clamp(0.25 + rim, 0.0, 1.0);
}
