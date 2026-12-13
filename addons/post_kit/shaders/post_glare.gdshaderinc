// Anamorphic glare: a long horizontal streak and a short vertical one (a soft four-point star) on
// the brightest pixels only: the sun's disk, a lamp, an emissive thing far over the threshold. Lit
// ground and clouds stay under it. A few taps with growing steps along each arm, each moved per pixel
// along the arm and across it: a copy of the light grows wider and softer the farther it is from the
// light (glare_blur), so a small light draws a soft streak and not a row of sharp copies, and the
// streak fades to nothing at its end. The vertical arm, shorter, takes fewer taps.
//
// Where the screen keeps any light (Forward+, HDR 2D, Compatibility's 10-bit screen with glow) the
// test is on the brightest channel against glare_threshold, linear and before tone mapping. Where it
// caps the light (display_cap, written by PostStack: Compatibility's tonemapped screen, or its
// screen capped at 1 when only SSAO, adjustments or a 3D scale move the tonemapper after the scene,
// and Mobile's capped at 2 without HDR 2D) a sunlit wall also nears the top: there the test is on
// the weakest channel against glare_threshold_display of the cap, so only white light streaks.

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
// How much a copy of the light spreads across the streak, as a share of its distance from the light
// (0: every copy is as sharp and as tall as the light).
uniform float glare_blur : hint_range(0.0, 0.5, 0.01) = 0.25;
// Taps on each side of the horizontal arm (2 colour taps a pixel each), 3 to 16; the vertical arm
// takes sqrt(glare_vertical_ratio) as many, rounded up: 26 colour taps at 8 with the default ratio.
// More draw a smoother streak; a long one from a small light wants more.
uniform int glare_taps : hint_range(3, 16) = 8;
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

// A 0..1 value spread over its range as a tent (more near 0.5) and mapped to -1..1: what a value
// spread evenly (n) becomes.
float postkit_glare_tent(float n) {
	return n < 0.5 ? sqrt(2.0 * n) - 1.0 : 1.0 - sqrt(2.0 - 2.0 * n);
}

// The light one arm adds at uv: taps on both sides along `along` (one screen pixel, in UV) up to
// length_px, each spread across `across` (one screen pixel) by glare_blur of its distance.
vec3 postkit_glare_arm(vec2 uv, vec2 along, vec2 across, float length_px, int taps, float noise, float spread) {
	vec3 sum = vec3(0.0);
	for (int i = 1; i <= taps; i++) {
		// Each tap in its own share of the arm, at its own place in it (the golden ratio keeps the taps
		// of a pixel apart).
		float t = (float(i) - fract(noise + float(i) * 0.618034)) / float(taps);
		// Steps grow with the square, so the near taps are dense and the tail is long.
		float d_px = t * t * length_px;
		// Across: a tent as wide as glare_blur of the distance each way, in whole pixels. A tap between
		// two rows reads the light's edge blended with what is beside it, and where the screen caps the
		// light that blend misses the threshold: the copies would lose a small light's edges.
		float a = postkit_glare_tent(fract(spread + float(i) * 0.754878));
		vec2 off = along * d_px + across * round(a * glare_blur * d_px);
		// Down to 0 at the end of the arm.
		float falloff = 0.9 * (1.0 - t * t);
		sum += (postkit_bright(uv + off) + postkit_bright(uv - off)) * falloff;
	}
	return sum / float(taps);
}

// Light added at uv by the streaks of the bright pixels around it, linear. noise moves the taps
// along the arms and spread across them: two per-pixel values that do not follow each other.
vec3 postkit_glare(vec2 uv, vec2 px, float noise, float spread) {
	if (!glare_on) {
		return vec3(0.0);
	}
	// Screen pixels per design pixel (the lengths are given at 1080 lines).
	float length_px = glare_length_px / (px.y * 1080.0);
	int taps = clamp(glare_taps, 3, 16);
	vec3 sum = postkit_glare_arm(uv, vec2(px.x, 0.0), vec2(0.0, px.y), length_px, taps, noise, spread);
	if (glare_vertical_ratio > 0.0) {
		// Fewer taps on the shorter arm (the small margin keeps an exact product, 8 at a ratio of 0.25,
		// from rounding up on some GPUs).
		int v_taps = max(2, int(ceil(float(taps) * sqrt(glare_vertical_ratio) - 0.001)));
		float v_length = length_px * glare_vertical_ratio;
		sum += postkit_glare_arm(uv, vec2(0.0, px.y), vec2(px.x, 0.0), v_length, v_taps, noise, spread) * 0.6;
	}
	return sum * postkit_to_linear(glare_tint) * glare_strength;
}
