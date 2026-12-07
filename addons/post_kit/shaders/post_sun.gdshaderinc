// The sun's share of a pixel's light, which the shade pass (post_shade.gdshader) needs: contact
// shadows take only the sun's light, and ambient occlusion only the rest of it (as much of the sun's
// as ao_light_affect says). Lit by the sun (post_shade_lit.gdshader, Forward+ and Mobile), the pass
// reads the sun's own shadow and light at the pixel; unlit (Compatibility, vertex shading), a pixel at
// least sunlit_floor bright counts as out of the sun's shadow, and the sun's light (sun_light) tells
// its share there, an estimate.

group_uniforms sunlight;
// How light the scene's surfaces are on average, 0..1 (0.2 dark soil and bark, 0.4 grass and stone,
// 0.8 snow). Lit by the sun, the shade pass judges from it how much of a pixel's light the sun gives,
// so a weak sun (dawn, an overcast sky) takes and leaves little.
uniform float scene_albedo : hint_range(0.05, 1.0, 0.01) = 0.4;
// Unlit only (Compatibility): a pixel this bright or brighter, in linear, counts as out of the sun's
// shadow; half as bright, as in it.
uniform float sunlit_floor : hint_range(0.0, 2.0, 0.01) = 0.25;
group_uniforms;

// Toward the sun in view space, from sun_direction (zero when no sun shines).
vec3 postkit_sun_view(mat4 view_matrix) {
	if (dot(sun_direction, sun_direction) < 0.5) {
		return vec3(0.0);
	}
	return normalize((view_matrix * vec4(sun_direction, 0.0)).xyz);
}

// The unlit guess at the sun's share (0..1) of a pixel from what the screen holds there (screen, as
// read) and its normal n: whether it is bright enough to be out of the sun's shadow, and the light the
// sun gives it there on a surface of scene_albedo (as the lit pass judges it, without the shadow). The
// share is of the linear light, or of the screen's value when the sun has a pass of its own
// (sun_own_pass): there its light is added on the screen.
float postkit_sunlit_guess(vec3 screen, vec3 n, vec3 sun_v) {
	float luma = postkit_luma(postkit_screen_to_linear(screen));
	float bright = smoothstep(sunlit_floor * 0.5, max(sunlit_floor, 0.0001), luma);
	float sun = scene_albedo * sun_light * max(dot(n, sun_v), 0.0);
	if (sun_own_pass) {
		float shown = postkit_luma(postkit_linear_to_screen(vec3(sun)));
		return bright * clamp(shown / max(postkit_luma(screen), 0.0001), 0.0, 1.0);
	}
	return bright * clamp(sun / max(luma, 0.0001), 0.0, 1.0);
}

// The sun's share of a pixel's light (0..1) in the lit pass's light(): the light the sun gives it on a
// surface of scene_albedo (light_color as light() gets it; Godot's diffuse divides it by pi, with or
// without physical light units; shadow, its ATTENUATION; facing, its NdotL), over the light the pixel
// shows (under_luma).
float postkit_sun_share(vec3 light_color, float shadow, float facing, float under_luma) {
	float sun = scene_albedo * postkit_luma(light_color) / PI * max(facing, 0.0) * shadow;
	return clamp(sun / max(under_luma, 0.0001), 0.0, 1.0);
}
