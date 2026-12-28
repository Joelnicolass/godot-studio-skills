// The light on the leaves, the same one near and far.

// How much of a light shows on leaves that belong to a mass that looks at `mass`, when the leaf itself looks at `blade`.
// `through` is how much goes through it when the light is behind.
float leaf_light(vec3 mass, vec3 blade, vec3 light, vec3 view, float through) {
	// The side of the mass that has the light, with a soft end.
	float facing = clamp((dot(mass, light) + 0.3) / 1.3, 0.0, 1.0);
	// Leaves with the light behind glow, the most when looking at the light.
	float behind = clamp(-dot(blade, light), 0.0, 1.0) * (0.35 + pow(clamp(-dot(view, light), 0.0, 1.0), 3.0));
	return facing * facing + behind * through;
}

// How much of the light of the sky gets to a leaf: all of it to the ones that look up, little to the ones that look down.
// This is what gives the crowns their volume where the moon does not reach.
float sky_light(vec3 mass, vec3 blade, vec3 up) {
	float open = 0.5 + 0.5 * dot(normalize(mass + blade), up);
	return mix(0.3, 1.0, open * open);
}
