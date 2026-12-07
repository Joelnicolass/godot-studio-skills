// Rain for GrassKit's wind particles: wind_drift.gdshader stretches each drop along its fall (and
// the wind's slant) and turns its width to the camera; this draws it as a thin soft streak, faded at
// both ends, in the colour of the light around (`tint`, set from the sky's brightness).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.72, 0.76, 0.82, 1.0);
uniform float brightness : hint_range(0.0, 4.0, 0.01) = 1.0;

void fragment() {
	float across = 1.0 - abs(UV.y * 2.0 - 1.0);
	float along = smoothstep(0.0, 0.3, UV.x) * smoothstep(1.0, 0.55, UV.x);
	ALBEDO = tint.rgb * COLOR.rgb * brightness;
	ALPHA = COLOR.a * across * across * along;
}
