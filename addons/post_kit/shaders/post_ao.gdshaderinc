// Cheap depth-only ambient occlusion: contact darkening where things meet (a crate on the floor, a
// post in the ground). A few taps in a disk of a fixed size in meters around the point, rebuilt from
// depth with a normal from screen derivatives; a per-pixel rotation hides the banding. After the
// "Alchemy" AO estimator (McGuire et al. 2011), cut down to what WebGL 2 can afford. Drawn by the
// shade pass (post_shade.gdshader), it darkens the light other than the sun's (post_sun.gdshaderinc),
// as Godot's SSAO does with its light_affect at 0; Godot's SSAO looks better but needs Forward+ and
// its normal pass, which draws every opaque thing again.

const int POSTKIT_AO_TAPS = 6;

group_uniforms ambient_occlusion;
// Size of the area each point looks at for occluders, in meters.
uniform float ao_radius_m : hint_range(0.05, 3.0, 0.01) = 0.6;
// How dark the occlusion gets (0 = none).
uniform float ao_intensity : hint_range(0.0, 4.0, 0.05) = 1.0;
// Ignores occluders this close to the surface's plane (so flat ground does not darken), per meter of
// depth.
uniform float ao_bias : hint_range(0.0, 0.05, 0.0005) = 0.005;
// Beyond this distance the occlusion fades out, in meters.
uniform float ao_max_distance_m : hint_range(1.0, 200.0, 0.5) = 45.0;
// How much it darkens the sun's light too (0: only the rest of the light, as Godot's SSAO does by
// default; 1: all of it).
uniform float ao_light_affect : hint_range(0.0, 1.0, 0.01) = 0.0;
group_uniforms;

// 0..1: how much light is lost at the point p with normal n (0 = fully open). The normal comes from
// screen derivatives taken by the caller, outside any branch.
float postkit_ao(vec2 uv, vec2 px, vec3 p, vec3 n, float noise, mat4 projection, mat4 inv_projection) {
	float depth_m = -p.z;
	if (!ao_on || depth_m > ao_max_distance_m) {
		return 0.0;
	}
	// abs: the projection's y scale is negative where the renderer flips the picture. An orthogonal
	// camera (projection[3][3] is 1) keeps the same size at every depth.
	float per_m = projection[3][3] == 1.0 ? 1.0 : depth_m;
	float radius_px = ao_radius_m * abs(projection[1][1]) * 0.5 / (per_m * px.y);
	if (radius_px < 1.0) {
		return 0.0;
	}
	float sum = 0.0;
	float r2 = ao_radius_m * ao_radius_m;
	for (int i = 0; i < POSTKIT_AO_TAPS; i++) {
		float r = sqrt((float(i) + 0.5) / float(POSTKIT_AO_TAPS)) * radius_px;
		float a = (float(i) + noise) * 2.39996323;
		vec2 tap = uv + vec2(cos(a), sin(a)) * r * px;
		float raw = postkit_raw_depth(tap);
		if (postkit_is_sky(raw)) {
			continue;
		}
		vec3 v = postkit_view_pos(tap, raw, inv_projection) - p;
		float vv = dot(v, v);
		float occlusion = max(dot(v, n) - ao_bias * depth_m, 0.0) / (vv + 0.01);
		sum += occlusion * max(1.0 - vv / r2, 0.0);
	}
	float fade = smoothstep(ao_max_distance_m, ao_max_distance_m * 0.6, depth_m);
	// Alchemy's 2 sigma / n, with sigma = 1.
	return clamp(sum * ao_intensity * 2.0 / float(POSTKIT_AO_TAPS), 0.0, 0.85) * fade;
}
