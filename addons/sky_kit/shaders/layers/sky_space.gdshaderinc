// SkySpace: what lies behind the stars. Nebulae (two colours over fractal noise), the band of a
// galaxy across the sky with dark dust in it, and a star map (a panorama added on top). They turn
// with the stars and show at night, or always in space.

float skykit_space_band(vec3 d, float tilt_deg, float width) {
	float t = radians(tilt_deg);
	vec3 axis = vec3(sin(t), 0.0, cos(t));
	return exp(-pow(dot(d, axis) / max(width, 0.005), 2.0));
}

void skykit_space_draw(inout SkyKit sk, vec3 nebula_a, vec3 nebula_b, float nebula_amount, float nebula_scale,
		vec3 band_color, float band_amount, float band_tilt_deg, float band_width, vec3 map, float turn,
		float day_visibility, bool below_horizon, int detail, float pattern) {
	float shown = mix(clamp(day_visibility, 0.0, 1.0), 1.0, sk.night);
	if (!below_horizon) {
		shown *= smoothstep(-0.01, 0.06, sk.dir.y);
	}
	if (shown <= 0.0) {
		return;
	}
	vec3 d = skykit_star_dir(sk, turn);
	vec3 light = map;
	if (nebula_amount > 0.0) {
		vec3 q = d * nebula_scale + vec3(pattern, pattern * 0.37, -pattern * 0.71);
		float body = skykit_fbm3(q, detail);
		float hue = skykit_fbm3(q * 1.7 + vec3(40.0), max(detail - 1, 1));
		float cloud = smoothstep(0.42, 0.85, body);
		light += mix(nebula_a, nebula_b, smoothstep(0.3, 0.7, hue)) * cloud * cloud * nebula_amount;
	}
	if (band_amount > 0.0) {
		float band = skykit_space_band(d, band_tilt_deg, band_width);
		if (band > 0.001) {
			float glow = 0.45 + 0.75 * skykit_fbm3(d * 7.0 + vec3(pattern), detail);
			float dust = smoothstep(0.5, 0.72, skykit_fbm3(d * 14.0 + vec3(9.0 + pattern), max(detail - 1, 1)));
			light += band_color * band * glow * (1.0 - 0.75 * dust * band) * band_amount;
		}
	}
	sk.color += light * shown;
}
