// Soft far depth of field, with an optional tilt-shift feel: what is far (and, with dof_tilt, higher
// on the screen) blurs a little; what is near stays sharp. A Vogel disk of POSTKIT_DOF_TAPS taps whose
// radius grows with the depth; each tap is weighted by its own blur, so a sharp near thing never
// smears onto the blurred background behind it. It is drawn in the blur pass (post_blur.gdshader),
// before the transparent things, so they stay over it, sharp.

const int POSTKIT_DOF_TAPS = 8;
const float POSTKIT_GOLDEN_ANGLE = 2.39996323;

group_uniforms depth_of_field;
// Distance where the background starts to blur, in meters.
uniform float dof_far_start_m : hint_range(0.0, 500.0, 0.5) = 30.0;
// Distance where the blur reaches its full radius, in meters.
uniform float dof_far_end_m : hint_range(1.0, 1000.0, 0.5) = 120.0;
// Full blur radius, in pixels at 1080 lines (it scales with the screen's height).
uniform float dof_max_radius_px : hint_range(0.0, 12.0, 0.1) = 3.0;
// Extra blur toward the top of the screen (the tilt-shift feel), times the depth blur. 0 = none.
uniform float dof_tilt : hint_range(0.0, 2.0, 0.05) = 0.0;
group_uniforms;

// 0..1: how blurred the point at uv with view depth depth_m is.
float postkit_dof_amount(vec2 uv, float depth_m) {
	float far = smoothstep(dof_far_start_m, max(dof_far_end_m, dof_far_start_m + 0.01), depth_m);
	float tilt = 1.0 + dof_tilt * smoothstep(0.55, 0.0, uv.y);
	return clamp(far * tilt, 0.0, 1.0);
}

// The blur's radius at uv, in this screen's pixels.
float postkit_dof_radius_px(vec2 uv, vec2 px, float depth_m) {
	return postkit_dof_amount(uv, depth_m) * dof_max_radius_px / (px.y * 1080.0);
}

// How much of the sharp colour at uv the blur replaces (the w of postkit_dof()), with no taps.
float postkit_dof_weight(vec2 uv, vec2 px, float depth_m) {
	return dof_on ? smoothstep(0.5, 1.5, postkit_dof_radius_px(uv, px, depth_m)) : 0.0;
}

// The blurred colour at uv, and how much of it replaces the sharp one (w).
vec3 postkit_dof(vec2 uv, vec2 px, float depth_m, float noise, mat4 inv_projection, out float w) {
	w = 0.0;
	if (!dof_on) {
		return vec3(0.0);
	}
	float radius_px = postkit_dof_radius_px(uv, px, depth_m);
	if (radius_px < 0.5) {
		return vec3(0.0);
	}
	vec3 sum = texture(postkit_screen, uv).rgb;
	float total = 1.0;
	for (int i = 0; i < POSTKIT_DOF_TAPS; i++) {
		float r = sqrt((float(i) + 0.5) / float(POSTKIT_DOF_TAPS)) * radius_px;
		float a = (float(i) + noise) * POSTKIT_GOLDEN_ANGLE;
		vec2 tap = uv + vec2(cos(a), sin(a)) * r * px;
		float raw = postkit_raw_depth(tap);
		float tap_depth = postkit_is_sky(raw) ? 1e6 : -postkit_view_pos(tap, raw, inv_projection).z;
		float weight = postkit_dof_amount(tap, tap_depth);
		sum += texture(postkit_screen, tap).rgb * weight;
		total += weight;
	}
	w = smoothstep(0.5, 1.5, radius_px);
	return sum / total;
}
