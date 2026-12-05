// Radial speed blur: taps toward the vanishing point (where the view is heading on the screen), more
// the farther a pixel is from it, so the middle of the view stays sharp. PostStack writes how strong
// it is now and where the vanishing point is (post_feed.gdshaderinc).

const int POSTKIT_BLUR_TAPS = 8;

group_uniforms speed_blur;
// Length of the streaks at full speed, as a share of the way to the vanishing point.
uniform float speed_blur_length : hint_range(0.0, 0.3, 0.001) = 0.05;
// Distance from the vanishing point (in screen heights) where the blur starts.
uniform float speed_blur_inner : hint_range(0.0, 2.0, 0.01) = 0.35;
// Distance from the vanishing point where the blur is at full strength.
uniform float speed_blur_outer : hint_range(0.0, 3.0, 0.01) = 1.0;
group_uniforms;

// The colour at uv blurred toward the vanishing point (base is the sharp one), and its weight w.
vec3 postkit_speed_blur(vec2 uv, vec2 aspect, vec3 base, float noise, out float w) {
	w = 0.0;
	if (!speed_blur_on || speed_blur <= 0.001) {
		return base;
	}
	vec2 to_vp = vanishing_point - uv;
	float amount = speed_blur * smoothstep(speed_blur_inner, speed_blur_outer, length(to_vp * aspect));
	if (amount <= 0.001) {
		return base;
	}
	vec2 step_uv = to_vp * speed_blur_length * amount / float(POSTKIT_BLUR_TAPS);
	vec2 tap = uv + step_uv * noise;
	vec3 sum = base;
	for (int i = 0; i < POSTKIT_BLUR_TAPS; i++) {
		tap += step_uv;
		sum += texture(postkit_screen, tap).rgb;
	}
	w = 1.0;
	return sum / float(POSTKIT_BLUR_TAPS + 1);
}
