// Screen-space god rays: from each pixel toward the sun's place on the screen it counts how much sky
// it sees near the sun; where trees, posts or buildings stand in the way, the light breaks into
// shafts. Depth only (no colour taps). After "Volumetric Light Scattering as a Post-Process"
// (Mitchell, GPU Gems 3, ch. 13). PostStack projects its sun to the screen and writes where it is,
// how visible, and the shafts' colour (post_feed.gdshaderinc).

const int POSTKIT_RAY_TAPS = 16;

group_uniforms god_rays;
// Brightness of the shafts.
uniform float rays_strength : hint_range(0.0, 4.0, 0.01) = 0.8;
// Share of the way to the sun the samples cover (longer shafts with more).
uniform float rays_length : hint_range(0.05, 1.0, 0.01) = 0.5;
// How fast each sample loses weight away from the pixel (1 = never).
uniform float rays_decay : hint_range(0.5, 1.0, 0.005) = 0.95;
// How far from the sun the light still counts, as a share of the screen's height.
uniform float rays_reach : hint_range(0.05, 2.0, 0.01) = 0.7;
// How much of the shafts falls on the sky itself (a halo around the sun).
uniform float rays_on_sky : hint_range(0.0, 1.0, 0.01) = 0.35;
// Depth of air that shows as much of the shafts as the sky does, in meters: a near wall shows less
// of them than the far ground (1 - e^(-depth / rays_air_m)).
uniform float rays_air_m : hint_range(1.0, 1000.0, 1.0) = 60.0;
group_uniforms;

// Light added at uv (view depth depth_m) by the shafts, linear.
vec3 postkit_god_rays(vec2 uv, float aspect, float depth_m, bool pixel_is_sky, float noise) {
	if (!rays_on || sun_screen.z <= 0.0 || dot(rays_color, rays_color) <= 0.0) {
		return vec3(0.0);
	}
	vec2 step_uv = (sun_screen.xy - uv) * rays_length / float(POSTKIT_RAY_TAPS);
	vec2 tap = uv + step_uv * noise;
	float weight = 1.0;
	float sum = 0.0;
	for (int i = 0; i < POSTKIT_RAY_TAPS; i++) {
		vec2 from_sun = (tap - sun_screen.xy) * vec2(aspect, 1.0);
		float near_sun = smoothstep(rays_reach, 0.0, length(from_sun));
		if (near_sun > 0.0 && postkit_is_sky(postkit_raw_depth(tap))) {
			sum += near_sun * weight;
		}
		weight *= rays_decay;
		tap += step_uv;
	}
	float self_mask = pixel_is_sky ? rays_on_sky : 1.0 - exp(-depth_m / rays_air_m);
	return rays_color * (sum / float(POSTKIT_RAY_TAPS) * rays_strength * sun_screen.z * self_mask);
}
