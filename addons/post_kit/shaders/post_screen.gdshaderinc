// What every effect of PostKit's pass (post.gdshader) reads: the screen and its depth, the raw depth
// of a screen point, a sky test, the view-space position rebuilt from depth, a per-pixel noise, and
// a `source_color` uniform in linear.
//
// Measured in Godot 4.7.2: every renderer uses reverse Z and clears depth to 0 where nothing was
// drawn (the sky); Forward+ and Mobile keep NDC depth in 0..1, Compatibility in -1..1. The screen is
// never passed to a function as a sampler argument: Compatibility binds the wrong texture to it, so
// every effect reads postkit_screen directly. Compatibility's screen has no mipmaps, so blurs are
// taps only. Based on Godot's "Screen-reading shaders" docs.

#ifndef POSTKIT_SCREEN
#define POSTKIT_SCREEN

uniform sampler2D postkit_screen : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D postkit_depth : hint_depth_texture, filter_nearest, repeat_disable;

float postkit_raw_depth(vec2 uv) {
	return texture(postkit_depth, uv).r;
}

// True where nothing was drawn (the sky). With reverse Z a far point's depth is about near / distance,
// so only the clear value, 0, counts (and the 24-bit depth's smallest step, past hundreds of km).
bool postkit_is_sky(float raw) {
	return raw <= 1e-7;
}

// View-space position of the point at uv with depth raw (z is negative, in front of the camera).
vec3 postkit_view_pos(vec2 uv, float raw, mat4 inv_projection) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 ndc = vec4(uv * 2.0 - 1.0, raw * 2.0 - 1.0, 1.0);
#else
	vec4 ndc = vec4(uv * 2.0 - 1.0, raw, 1.0);
#endif
	vec4 view = inv_projection * ndc;
	return view.xyz / view.w;
}

// Interleaved gradient noise (Jimenez 2014): a per-pixel 0..1 value that hides banding.
float postkit_noise(vec2 frag_px) {
	return fract(52.9829189 * fract(dot(frag_px, vec2(0.06711056, 0.00583715))));
}

// A `source_color` uniform to linear: Forward+ and Mobile hand them over in linear, Compatibility
// (the web's) as they were typed. (The screen is post_display.gdshaderinc's.)
vec3 postkit_to_linear(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
#else
	return c;
#endif
}

#endif
