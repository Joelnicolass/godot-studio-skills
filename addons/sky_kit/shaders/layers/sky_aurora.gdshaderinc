// SkyAurora: curtains of light high in the night sky. The view is marched through a slab of air
// (`steps` planes from `height` up by `thickness`); on each plane a wavy line of noise lights a thin
// band, so the bands stack into curtains, green at their foot and `high` at the top, with fine
// vertical rays. They gather toward `azimuth` over `spread` degrees and drift with time.

void skykit_aurora_draw(inout SkyKit sk, vec3 low, vec3 high, float energy, float height, float thickness,
		float scale, float speed, float waviness, float sharpness, float coverage, float azimuth_deg,
		float spread_deg, int steps, float day_visibility) {
	float shown = mix(clamp(day_visibility, 0.0, 1.0), 1.0, sk.night) * smoothstep(0.02, 0.14, sk.dir.y);
	if (shown <= 0.0 || energy <= 0.0) {
		return;
	}
	vec2 flat_dir = normalize(sk.dir.xz + vec2(1e-5));
	float a = radians(azimuth_deg);
	vec2 toward = vec2(sin(a), -cos(a));
	float region = spread_deg >= 180.0 ? 1.0 : smoothstep(cos(radians(spread_deg)), 1.0, dot(flat_dir, toward));
	if (region <= 0.0) {
		return;
	}
	float t = sk.time * speed;
	// The curtains run across `toward`: their coordinates along it and across it.
	mat2 frame = mat2(vec2(toward.y, -toward.x), toward);
	vec2 base = frame * (sk.dir.xz / sk.dir.y) * scale;
	vec2 warp = vec2(skykit_fbm2(base * 0.3 + vec2(t * 0.15, 0.0), 3), skykit_fbm2(base * 0.3 + vec2(5.2, t * 0.12), 3)) - 0.5;
	float patches = smoothstep(1.0 - clamp(coverage, 0.0, 1.0), 1.0, skykit_noise2(base * 0.12 + vec2(t * 0.05, 3.0)) + 0.35);
	float jitter = skykit_hash12(floor(sk.dir.xz * 2048.0));
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 64; i++) {
		if (i >= steps) {
			break;
		}
		float f = (float(i) + jitter) / float(steps);
		vec2 q = base * (height + f * thickness) / max(height, 0.01);
		float field = skykit_noise2(q * vec2(0.35, 1.4) + warp * waviness * 3.0 + vec2(0.0, t * 0.1));
		float band = pow(max(1.0 - abs(field * 2.0 - 1.0), 0.0), sharpness);
		float rays = 0.55 + 0.45 * skykit_noise2(vec2(q.x * 6.0, t * 0.6));
		sum += mix(low, high, f * f) * band * rays * exp(-f * 2.5);
	}
	sum *= energy * patches * region / float(max(steps, 1));
	sk.color += sum * shown;
}
