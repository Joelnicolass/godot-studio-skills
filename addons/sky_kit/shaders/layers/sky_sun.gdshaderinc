// SkySun: the sun's disc where its light comes from, darker toward its rim, and a halo around it.
// The halo is smooth, so the reflections get it too; the disc only the visible sky.

void skykit_sun_draw(inout SkyKit sk, vec3 color, float size_deg, float energy, float edge, float rim,
		float halo, float halo_size_deg, bool below_horizon) {
	float shown = below_horizon ? 1.0 : smoothstep(-0.006, 0.002, sk.dir.y);
	if (sk.sun_energy <= 0.0 || shown <= 0.0) {
		return;
	}
	float angle = skykit_angle(sk.dir, sk.sun);
	float radius = radians(max(size_deg, 0.01)) * 0.5;
	sk.color += color * halo * exp(-angle / max(radians(halo_size_deg), 1e-4)) * shown;
	if (sk.cubemap) {
		return;
	}
	float soft = max(radius * clamp(edge, 0.0, 1.0), 1e-5);
	float disc = 1.0 - smoothstep(radius - soft, radius + soft * 0.25, angle);
	if (disc <= 0.0) {
		return;
	}
	float r = clamp(angle / radius, 0.0, 1.0);
	float darken = 1.0 - clamp(rim, 0.0, 1.0) * (1.0 - sqrt(max(1.0 - r * r, 0.0)));
	skykit_over(sk, color * energy * darken, disc * shown);
}
