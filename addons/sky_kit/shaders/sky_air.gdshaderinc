// SkyKit's air: the light of the sun (or the moon) through the air and scattered by it, as on Earth
// (Rayleigh for the blue, Mie for the haze, ozone for the deep blue of dusk). SkyAtmosphere draws the
// sky with it; the volumetric clouds take the sun's light at their own height from it. After Nishita
// et al. 1993 and Hillaire, "A Scalable and Production Ready Sky and Atmosphere Rendering Technique"
// (EGSR 2020); constants from Bruneton's "Precomputed Atmospheric Scattering" (2008). The same
// functions, on the CPU, are in core/sky_air.gd.

#ifndef SKYKIT_AIR
#define SKYKIT_AIR

const float SKYKIT_PLANET_KM = 6360.0;
const float SKYKIT_AIR_KM = 60.0;
const vec3 SKYKIT_RAYLEIGH = vec3(5.802e-3, 13.558e-3, 33.1e-3); // scattering per km at the ground
const float SKYKIT_MIE = 3.996e-3;
const float SKYKIT_MIE_EXTINCTION = 4.44e-3;
const vec3 SKYKIT_OZONE = vec3(0.650e-3, 1.881e-3, 0.085e-3); // absorption per km at its peak
const float SKYKIT_RAYLEIGH_KM = 8.0; // scale heights
const float SKYKIT_MIE_KM = 1.2;

// Where a ray from `origin` along `dir` enters and leaves a sphere of `radius` around the planet's
// centre (x > y: it misses).
vec2 skykit_air_sphere(vec3 origin, vec3 dir, float radius) {
	float b = dot(origin, dir);
	float c = dot(origin, origin) - radius * radius;
	float d = b * b - c;
	if (d < 0.0) {
		return vec2(1e9, -1e9);
	}
	d = sqrt(d);
	return vec2(-b - d, -b + d);
}

// The air's density at a height (km): Rayleigh, Mie, ozone.
vec3 skykit_air_density(float height_km, float haze_km) {
	float ozone = max(0.0, 1.0 - abs(height_km - 25.0) / 15.0);
	return vec3(exp(-height_km / SKYKIT_RAYLEIGH_KM), exp(-height_km / max(haze_km, 0.05)), ozone);
}

// How much of a light gets through the air from a point to space along `dir` (the planet's shadow
// is 0).
vec3 skykit_air_through(vec3 point, vec3 dir, vec3 rayleigh, vec3 mie, vec3 ozone, float haze_km, int steps) {
	// The planet's shadow, soft over a few km where the ray grazes the ground (the air bends and
	// scatters the light there): a hard one shows as a line across the sky at dusk.
	float along = dot(point, dir);
	float closest = along < 0.0 ? sqrt(max(dot(point, point) - along * along, 0.0)) : length(point);
	float lit = smoothstep(-2.0, 6.0, closest - SKYKIT_PLANET_KM);
	if (lit <= 0.0) {
		return vec3(0.0);
	}
	float far = skykit_air_sphere(point, dir, SKYKIT_PLANET_KM + SKYKIT_AIR_KM).y;
	vec3 depth = vec3(0.0);
	float t = 0.0;
	for (int i = 0; i < steps; i++) {
		// Closer together near the point, where the air is densest.
		float a = float(i + 1) / float(steps);
		float next = far * a * a;
		vec3 p = point + dir * (0.5 * (t + next));
		depth += skykit_air_density(length(p) - SKYKIT_PLANET_KM, haze_km) * (next - t);
		t = next;
	}
	return lit * exp(-(rayleigh * depth.x + mie * (SKYKIT_MIE_EXTINCTION / SKYKIT_MIE) * depth.y + ozone * depth.z));
}

// The light the air sends toward `dir` from a light coming from `light_dir`, per unit of the light.
vec3 skykit_air_scatter(vec3 dir, vec3 light_dir, float altitude_km, vec3 rayleigh, vec3 mie, vec3 ozone,
		float haze_km, float forward, float multi, int steps, int light_steps) {
	vec3 origin = vec3(0.0, SKYKIT_PLANET_KM + max(altitude_km, 0.001), 0.0);
	vec2 air = skykit_air_sphere(origin, dir, SKYKIT_PLANET_KM + SKYKIT_AIR_KM);
	if (air.y <= 0.0) {
		return vec3(0.0);
	}
	float start = max(air.x, 0.0);
	float end = air.y;
	vec2 ground = skykit_air_sphere(origin, dir, SKYKIT_PLANET_KM);
	if (ground.x > 0.0) {
		end = min(end, ground.x);
	}
	float length_km = end - start;
	vec3 to_eye = vec3(1.0);
	vec3 sum_r = vec3(0.0);
	vec3 sum_m = vec3(0.0);
	float t = start;
	for (int i = 0; i < steps; i++) {
		// Samples closer together near the eye, where the light changes most along a long ray.
		float a = float(i + 1) / float(steps);
		float next = start + length_km * a * a;
		float ds = next - t;
		vec3 p = origin + dir * (t + 0.5 * ds);
		t = next;
		vec3 density = skykit_air_density(length(p) - SKYKIT_PLANET_KM, haze_km);
		vec3 extinction = rayleigh * density.x + mie * (SKYKIT_MIE_EXTINCTION / SKYKIT_MIE) * density.y + ozone * density.z;
		vec3 through = exp(-extinction * ds);
		// The light scattered along the whole step, each part dimmed by the air between it and the
		// eye (Hillaire 2020): a long step near the horizon keeps its blue.
		vec3 kept = to_eye * (1.0 - through) / max(extinction, vec3(1e-7));
		vec3 light = skykit_air_through(p, light_dir, rayleigh, mie, ozone, haze_km, light_steps) * kept;
		sum_r += light * density.x;
		sum_m += light * density.y;
		to_eye *= through;
	}
	float mu = dot(dir, light_dir);
	float phase_r = 3.0 / (16.0 * 3.14159265) * (1.0 + mu * mu);
	float g = clamp(forward, 0.0, 0.98);
	float phase_m = 3.0 / (8.0 * 3.14159265) * ((1.0 - g * g) * (1.0 + mu * mu))
			/ ((2.0 + g * g) * pow(max(1.0 + g * g - 2.0 * g * mu, 1e-4), 1.5));
	vec3 single = sum_r * rayleigh * phase_r + sum_m * mie * phase_m;
	vec3 filled = (sum_r * rayleigh + sum_m * mie) * (0.25 / 3.14159265) * multi;
	return single + filled;
}

// The sun's light at a height over the ground (m), per unit of its light before the air: clouds 3 km
// up still take a golden sun when the ground's is red and almost gone, and catch it after it set.
// Earth's air, 8 steps.
vec3 skykit_air_sunlight(vec3 toward, float height_m) {
	vec3 point = vec3(0.0, SKYKIT_PLANET_KM + max(height_m, 2.0) * 0.001, 0.0);
	return skykit_air_through(point, toward, SKYKIT_RAYLEIGH, vec3(SKYKIT_MIE), SKYKIT_OZONE, SKYKIT_MIE_KM, 8);
}

#endif
