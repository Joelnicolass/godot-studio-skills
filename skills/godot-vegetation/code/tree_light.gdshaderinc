// The light of a tree, for what is drawn whole and for its photos of far away: with two different sums, the forest would
// change colour where one takes over from the other.

// A colour by moonlight, when the eye hardly sees any. `how_late`: 0 day, 1 night.
vec3 tree_by_moon(vec3 color, float how_late) {
	vec3 gray = vec3(dot(color, vec3(0.3, 0.55, 0.15))) * vec3(0.72, 0.78, 0.84);
	return mix(color, mix(color * 0.7, gray, 0.8), how_late);
}

// What gets through a leaf, by day and by night.
vec3 tree_through(float amount, vec3 color, float how_late) {
	return amount * mix(1.0, 0.45, how_late) * color;
}

// How much of a light shows on a leaf: multiply it by ATTENUATION * LIGHT_COLOR / PI. `facing`: how much its clump looks
// at the light, -1 to 1. `behind`: how much the light falls on its back, 0 to 1. `toward`: how much one looks at the
// light, -1 to 1. `through`: tree_through(). `open_sky`: how much sky gets there, 0 to 1.
vec3 tree_leaf_light(float facing, float behind, float toward, vec3 through, float open_sky) {
	float lit = clamp((facing + 0.3) / 1.3, 0.0, 1.0);
	float glow = behind * (0.35 + pow(clamp(toward, 0.0, 1.0), 3.0));
	return (lit * lit + glow * through) * mix(0.25, 1.0, open_sky);
}
