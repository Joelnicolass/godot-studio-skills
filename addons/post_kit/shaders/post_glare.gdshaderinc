// Anamorphic glare: a long horizontal streak and a short vertical one (a soft four-point star) on
// the brightest pixels only: the sun's disk, a lamp, an emissive thing far over the threshold. Lit
// ground and clouds stay under it. A few taps with growing steps along each arm, moved a little per
// pixel so a small light draws a line and not a row of dots.
//
// Where the screen keeps any light (Forward+, HDR 2D, Compatibility's 10-bit screen with glow) the
// test is on the brightest channel against glare_threshold, linear and before tone mapping. Where it
// caps the light (display_cap, written by PostStack: Compatibility's tonemapped screen, or its
// screen capped at 1 when only SSAO, adjustments or a 3D scale move the tonemapper after the scene,
// and Mobile's capped at 2 without HDR 2D) a sunlit wall also nears the top: there the test is on
// the weakest channel against glare_threshold_display of the cap, so only white light streaks.

const int POSTKIT_GLARE_TAPS = 5;

group_uniforms glare;
// Brightness a pixel needs to streak (linear, before tone mapping).
uniform float glare_threshold : hint_range(0.5, 8.0, 0.05) = 1.9;
// The same where the screen caps the light (display_cap): on the weakest channel, as a share of the
// cap.
uniform float glare_threshold_display : hint_range(0.5, 0.999, 0.001) = 0.96;
// Strength of the streaks.
uniform float glare_strength : hint_range(0.0, 2.0, 0.01) = 0.5;
// Length of the horizontal streak, in pixels at 1080 lines.
uniform float glare_length_px : hint_range(4.0, 200.0, 1.0) = 64.0;
// Length of the vertical arm, as a share of the horizontal one (0 = only horizontal).
uniform float glare_vertical_ratio : hint_range(0.0, 1.0, 0.01) = 0.3;
// Tint of the streaks (warm, so they read as light).
uniform vec3 glare_tint : source_color = vec3(1.0, 0.9, 0.7);
group_uniforms;

// How much of the pixel at uv is over the threshold, as linear light.
vec3 postkit_bright(vec2 uv) {
	vec3 c = texture(postkit_screen, uv).rgb;
	if (display_cap > 0.0) {
		float white = min(c.r, min(c.g, c.b)) / display_cap;
		float over = clamp((white - glare_threshold_display) / max(1.0 - glare_threshold_display, 0.001), 0.0, 1.0);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		// Display colour: its square is close enough to linear for a streak.
		return c * c * over;
#else
		return c * over;
#endif
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Before the tonemapper: the brightest channel decoded exactly, the colour close enough.
	float peak_c = max(c.r, max(c.g, c.b));
	float peak = pow((peak_c + 0.055) / 1.055, 2.4) / display_exposure;
	c *= c / max(peak_c * peak_c, 0.0001);
	return c * max(peak - glare_threshold, 0.0);
#else
	float peak = max(c.r, max(c.g, c.b));
	return c * (max(peak - glare_threshold, 0.0) / max(peak, 0.0001));
#endif
}

// Light added at uv by the streaks of the bright pixels around it, linear. noise moves the taps.
vec3 postkit_glare(vec2 uv, vec2 px, float noise) {
	if (!glare_on) {
		return vec3(0.0);
	}
	// Screen pixels per design pixel (the lengths are given at 1080 lines).
	float scale = 1.0 / (px.y * 1080.0);
	vec3 sum = vec3(0.0);
	for (int i = 1; i <= POSTKIT_GLARE_TAPS; i++) {
		float t = (float(i) - noise) / float(POSTKIT_GLARE_TAPS);
		// Steps grow with the square, so the near taps are dense and the tail is long.
		float d_px = t * t * glare_length_px * scale;
		float falloff = 1.0 - t * 0.8;
		vec2 h = vec2(d_px * px.x, 0.0);
		sum += (postkit_bright(uv + h) + postkit_bright(uv - h)) * falloff;
		if (glare_vertical_ratio > 0.0) {
			vec2 v = vec2(0.0, d_px * glare_vertical_ratio * px.y);
			sum += (postkit_bright(uv + v) + postkit_bright(uv - v)) * falloff * 0.6;
		}
	}
	return sum * postkit_to_linear(glare_tint) * glare_strength / float(POSTKIT_GLARE_TAPS);
}
