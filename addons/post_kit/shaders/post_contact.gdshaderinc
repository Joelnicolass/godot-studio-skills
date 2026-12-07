// Contact shadows: where something stands within a short reach of a point toward the sun, the point
// loses the sun's light. They are the thin shadows a shadow map misses where things touch the ground
// (feet, posts, stones, grass at its root). A march from the point toward the sun in view space, a
// few steps with a per-pixel jittered start, against the depth buffer: a step that falls behind the
// picture by less than contact_thickness_m is inside something. After Unreal's contact shadows and
// Bend Studio's "Screen Space Shadows" (SIGGRAPH 2023), cut down to one pass.
//
// Drawn by the shade pass (post_shade.gdshader), they darken only the sun's share of the light
// (post_sun.gdshaderinc): lit by the sun, a point the shadow map already shades never darkens twice.

group_uniforms contact_shadows;
// How far toward the sun an occluder still shades a point, in meters.
uniform float contact_length_m : hint_range(0.05, 2.0, 0.01) = 0.4;
// How much of the sun's light they take where they fall (0 = none, 1 = all of it, as a shadow map).
uniform float contact_strength : hint_range(0.0, 1.0, 0.01) = 0.7;
// How thick a thing is taken to be behind what the depth buffer shows, in meters: a step further
// behind it than this passes behind it (a pole in front of a wall does not shade the wall). Thicker
// than the things themselves, their contact shadows widen away from the camera; thin things (grass,
// rods) want it small.
uniform float contact_thickness_m : hint_range(0.005, 1.0, 0.005) = 0.05;
// Beyond this distance they fade out, in meters.
uniform float contact_max_distance_m : hint_range(1.0, 200.0, 0.5) = 40.0;
// How many steps they take toward the sun, a depth tap each: more find thinner things.
uniform int contact_steps : hint_range(4, 16) = 8;
group_uniforms;

// 0..contact_strength: how much of the sun's light an occluder close to p toward the sun takes. p is
// the point, n its normal and to_eye the way to the camera (view space), sun_v toward the sun (view
// space, not zero), px a pixel in UV.
float postkit_contact(vec3 p, vec3 n, vec3 to_eye, vec3 sun_v, vec2 px, float noise, mat4 projection, mat4 inv_projection) {
	float depth_m = -p.z;
	if (depth_m > contact_max_distance_m) {
		return 0.0;
	}
	// A pixel's size in meters at p (an orthogonal camera, projection[3][3] = 1, keeps it), and how much
	// the depth changes from a pixel to the next on this surface: the depth buffer holds one value a
	// pixel, so a step must be more than that behind it to count.
	float per_m = projection[3][3] == 1.0 ? 1.0 : depth_m;
	float pixel_m = per_m * 2.0 * px.y / abs(projection[1][1]);
	float facing = max(abs(dot(n, normalize(to_eye))), 0.1);
	float bias = pixel_m * (1.0 + sqrt(1.0 - facing * facing) / facing);
	// The march starts a pixel off the surface, along its normal.
	vec3 start = p + n * pixel_m;
	int steps = clamp(contact_steps, 1, 32);
	vec3 step_v = sun_v * (contact_length_m / float(steps));
	// A line stays a line in clip space: each step is the start plus a multiple of one step's clip.
	vec4 clip_start = projection * vec4(start, 1.0);
	vec4 clip_step = projection * vec4(step_v, 0.0);
	// Each step behind the picture shades: fully within half the thickness, fading out at it, and less
	// the further it is from the point (a shadow softens away from what casts it).
	float hit = 0.0;
	for (int i = 0; i < steps; i++) {
		float t = float(i) + noise;
		vec4 clip = clip_start + clip_step * t;
		if (clip.w <= 0.0) {
			break;
		}
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
		if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
			break;
		}
		float raw = postkit_raw_depth(uv);
		if (postkit_is_sky(raw)) {
			continue;
		}
		// How far in front of the step the picture is there (positive: the step is behind it).
		float ahead = postkit_view_z(raw, inv_projection) - (start.z + step_v.z * t) - bias;
		if (ahead > 0.0) {
			float along = t / float(steps);
			float inside = 1.0 - smoothstep(contact_thickness_m * 0.5, contact_thickness_m, ahead);
			hit = max(hit, inside * (1.0 - along * along));
			if (inside >= 1.0) {
				break;
			}
		}
	}
	return hit * contact_strength * smoothstep(contact_max_distance_m, contact_max_distance_m * 0.7, depth_m);
}
