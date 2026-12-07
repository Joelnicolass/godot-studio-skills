// What every effect of PostKit's pass (post_pass.gdshaderinc) reads: the screen and its depth, the
// raw depth of a screen point, a sky test, the view-space position (and z) rebuilt from depth, a
// surface's normal from depth, a per-pixel noise, a colour's brightness, and a `source_color` uniform
// in linear.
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

// The view-space z of a depth value, as postkit_view_pos() gives it without x and y (the projection's
// z and w never depend on them, TAA's jitter included).
float postkit_view_z(float raw, mat4 inv_projection) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	float z = raw * 2.0 - 1.0;
#else
	float z = raw;
#endif
	return (inv_projection[2][2] * z + inv_projection[3][2]) / (inv_projection[2][3] * z + inv_projection[3][3]);
}

// The surface's normal at uv (view space, toward the camera) from the depth at uv and its four
// neighbours: on each axis the neighbour nearer in depth, so an edge does not bend it toward the
// surface behind (Turánszki 2019, "Improved normal reconstruction from depth"). p is the point at uv;
// to_eye points from it toward the camera.
vec3 postkit_normal(vec2 uv, vec2 px, vec3 p, vec3 to_eye, mat4 inv_projection) {
	vec2 dx = vec2(px.x, 0.0);
	vec2 dy = vec2(0.0, px.y);
	vec3 left = postkit_view_pos(uv - dx, postkit_raw_depth(uv - dx), inv_projection);
	vec3 right = postkit_view_pos(uv + dx, postkit_raw_depth(uv + dx), inv_projection);
	vec3 down = postkit_view_pos(uv - dy, postkit_raw_depth(uv - dy), inv_projection);
	vec3 up = postkit_view_pos(uv + dy, postkit_raw_depth(uv + dy), inv_projection);
	vec3 across = abs(left.z - p.z) < abs(right.z - p.z) ? p - left : right - p;
	vec3 along = abs(down.z - p.z) < abs(up.z - p.z) ? p - down : up - p;
	vec3 n = cross(across, along);
	// At the screen's edge a neighbour is the pixel itself: the normal faces the camera there.
	n = dot(n, n) > 1e-24 ? normalize(n) : normalize(to_eye);
	return dot(n, to_eye) < 0.0 ? -n : n;
}

// How bright a linear colour looks (Rec. 709).
float postkit_luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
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
