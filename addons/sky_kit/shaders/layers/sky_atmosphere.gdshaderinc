// SkyAtmosphere: the sky's colour from the sun's light through the air, as on Earth. Single
// scattering marched along the view (sky_air.gdshaderinc: Rayleigh for the blue, Mie for the haze
// around the sun, ozone for the deep blue of dusk), each sample lit through the air above it, plus a
// soft fill for the light that scatters more than once. The sun's height alone gives day, sunset,
// twilight and night.

#ifndef SKYKIT_ATMOSPHERE
#define SKYKIT_ATMOSPHERE

#include "res://addons/sky_kit/shaders/sky_air.gdshaderinc"

void skykit_atmosphere_draw(inout SkyKit sk, vec3 air_tint, float air_density, vec3 haze_tint, float haze_density,
		float haze_height_km, float forward, float ozone_amount, float multi, float altitude_km, float sun_intensity,
		float moon_intensity, vec3 night, vec3 ground, float ground_amount, float energy, int steps) {
	int view_steps = sk.cubemap ? max(steps / 2, 4) : steps;
	int light_steps = sk.cubemap ? 2 : 4;
	vec3 rayleigh = SKYKIT_RAYLEIGH * air_tint * air_density;
	vec3 mie = SKYKIT_MIE * haze_tint * haze_density;
	vec3 ozone = SKYKIT_OZONE * ozone_amount;
	// Looking down sees the air just over the horizon: the far ground melts into the sky (the air
	// right at the horizon, a ray hundreds of km long, is a line much brighter than both).
	vec3 dir = sk.dir;
	dir.y = max(dir.y, 0.02);
	dir = normalize(dir);
	vec3 light = vec3(0.0);
	// The sun outside the air: its light's colour and energy are what reaches the ground (a day
	// cycle sets them so), and the air below takes its own share here.
	if (sk.sun.y > -0.35) {
		light += sun_intensity
				* skykit_air_scatter(dir, sk.sun, altitude_km, rayleigh, mie, ozone, haze_height_km, forward, multi, view_steps, light_steps);
		// Eyes adapt as the sun goes down: the sky keeps some of its brightness through dusk. A
		// SkyComposer works out how much from this layer's adapt (skykit_sun_space.w), so the clouds
		// brighten with the sky.
		light *= max(skykit_sun_space.w, 1.0);
	}
	if (moon_intensity > 0.0 && sk.moon.y > -0.2 && sk.moon_energy > 0.0) {
		light += sk.moon_color * sk.moon_energy * moon_intensity
				* skykit_air_scatter(dir, sk.moon, altitude_km, rayleigh, mie, ozone, haze_height_km, forward, multi, max(view_steps / 2, 4), 2);
	}
	light = (light + night * sk.night) * energy;
	float down = 1.0 - exp(-max(-sk.dir.y, 0.0) / 0.15);
	sk.color = mix(light, ground * max(skykit_luma(light), 0.0) * 2.0, clamp(ground_amount, 0.0, 1.0) * down);
	sk.horizon = light;
}

#endif
