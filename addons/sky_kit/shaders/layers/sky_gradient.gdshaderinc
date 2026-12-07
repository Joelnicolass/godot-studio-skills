// SkyGradient: the sky's colour by height. `top` overhead, `horizon` at the horizon, an optional
// `middle` band between them (a dawn without it looks grey), `ground` below, and a glow toward the
// sun that is strongest low. Below the horizon it keeps the horizon's colour unless `ground_amount`
// says otherwise, so a depth fog of the horizon's colour melts the ground into the sky.

// `tint`'s hue with the brightness of the sky halfway between `top` and `horizon`: a middle band
// that follows the day's colours, bright by day and dark at night.
vec3 skykit_gradient_match(vec3 tint, vec3 top, vec3 horizon) {
	vec3 weights = vec3(0.2126, 0.7152, 0.0722);
	float want = dot(mix(top, horizon, 0.5), weights);
	return tint * (want / max(dot(tint, weights), 1e-4));
}

vec3 skykit_gradient_at(vec3 dir, vec3 sun, vec3 top, vec3 middle, float middle_amount, vec3 horizon,
		vec3 ground, float horizon_size, float ground_amount, float ground_size, vec3 glow, float glow_size) {
	float up = pow(clamp(dir.y, 0.0, 1.0), max(horizon_size, 0.01));
	vec3 color = mix(horizon, top, up);
	color = mix(color, middle, clamp(middle_amount, 0.0, 1.0) * 4.0 * up * (1.0 - up));
	float down = 1.0 - exp(-max(-dir.y, 0.0) / max(ground_size, 0.001));
	color = mix(color, ground, clamp(ground_amount, 0.0, 1.0) * down);
	float focus = mix(64.0, 1.5, clamp(glow_size, 0.0, 1.0));
	float toward = max(dot(dir, sun), 0.0);
	color += glow * pow(toward, focus) * (1.0 - 0.75 * up);
	return color;
}

void skykit_gradient_draw(inout SkyKit sk, vec3 top, vec3 middle, float middle_amount, vec3 horizon, vec3 ground,
		float horizon_size, float ground_amount, float ground_size, vec3 glow, float glow_size, float energy) {
	sk.color = energy * skykit_gradient_at(sk.dir, sk.sun, top, middle, middle_amount, horizon, ground,
			horizon_size, ground_amount, ground_size, glow, glow_size);
	vec3 flat_dir = skykit_unit(vec3(sk.dir.x, 0.0, sk.dir.z), vec3(0.0, 0.0, -1.0));
	float focus = mix(64.0, 1.5, clamp(glow_size, 0.0, 1.0));
	sk.horizon = energy * (horizon + glow * pow(max(dot(flat_dir, sk.sun), 0.0), focus));
}
