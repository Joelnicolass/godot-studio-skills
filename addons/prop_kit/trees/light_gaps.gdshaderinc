// Gaps in the crowns that let the light through: patches of light on the ground, and shafts if the air shows them. They
// are cut only out of the shadow, so the trees look the same, and every crown on the way of a ray opens at the same
// place, so the light gets all the way down. For the leaves of a shadow mesh.

// The part of the crowns that is open. 0: only what the leaves leave.
uniform float gaps : hint_range(0.0, 1.0, 0.01) = 0.0;
// About how far it is from one gap to the next, in meters.
uniform float gap_size_m : hint_range(0.5, 20.0, 0.1) = 5.0;

float gap_chance(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float gap_noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = smoothstep(0.0, 1.0, fract(at));
	float low = mix(gap_chance(cell), gap_chance(cell + vec2(1.0, 0.0)), part.x);
	float high = mix(gap_chance(cell + vec2(0.0, 1.0)), gap_chance(cell + vec2(1.0, 1.0)), part.x);
	return mix(low, high, part.y);
}

// How much the crowns cover here: the light goes through where it is less than `gaps`. Work it out in vertex() and pass it
// on. `at` is a point of the world, `light_view` the INV_VIEW_MATRIX of the shadow pass, which has the axes of the light,
// and `light_lens` its PROJECTION_MATRIX: only the light of a sun or a moon has gaps.
float gap_cover(vec3 at, mat4 light_view, mat4 light_lens) {
	vec3 ray = light_view[2].xyz;
	// A lamp's lens has a perspective, or (an omni light with two paraboloids) is one meter deep: a sun's is far deeper.
	bool is_sun = light_lens[3][3] > 0.5 && abs(light_lens[2][2]) < 0.3;
	if (gaps <= 0.0 || !is_sun || abs(ray.y) < 0.05) {
		return 1.0;
	}
	// By the place where the ray meets height 0: it is the same for every crown on its way, and the patches of light stay
	// where they are as the sun moves, however far from the middle of the world.
	vec2 ground = (at.xz - ray.xz / ray.y * at.y) / gap_size_m;
	float cover = gap_noise(ground) * 0.7 + gap_noise(ground * 2.7 + 17.0) * 0.3;
	// The noise stays around its middle: this spreads it so that `gaps` is about the part that opens.
	cover = smoothstep(0.2, 0.8, cover);
	// They close as the sun gets down to the horizon, where the light goes along the ground.
	return mix(1.0, cover, smoothstep(0.05, 0.15, abs(ray.y)));
}
