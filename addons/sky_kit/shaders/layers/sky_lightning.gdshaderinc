// SkyLightning: the bolt of the last strike (skykit_flash: xyz toward its flash, its length 1 + its
// distance in km; w how bright it is now) and the flash it throws on the sky, and a storm's dark
// (skykit_weather.y). The bolt is a walk of straight steps down from the cloud deck to the ground,
// like a lightning leader, with a few branches that leave it sideways and fade; the same strike
// keeps the same shape through its flickers. Drawn in angles around the strike's azimuth, so it is
// as thin in pixels anywhere on the screen (fwidth). SkyKit's own; the stepped look follows photos of
// cloud-to-ground lightning.

#ifndef SKYKIT_LIGHTNING
#define SKYKIT_LIGHTNING

#include "res://addons/sky_kit/shaders/sky_noise.gdshaderinc"

const int SKYKIT_BOLT_STEPS = 12;

// How far to the side the bolt `pattern` is at `t` (1 its top, 0 its foot), in units of its height:
// a walk of SKYKIT_BOLT_STEPS straight steps from the top, `jag` as crooked.
float skykit_bolt_side(float t, float pattern, float jag) {
	float at = clamp(1.0 - t, 0.0, 1.0) * float(SKYKIT_BOLT_STEPS);
	int index = int(min(floor(at), float(SKYKIT_BOLT_STEPS - 1)));
	float x = 0.0;
	float next = 0.0;
	for (int i = 0; i < SKYKIT_BOLT_STEPS; i++) {
		next = x + (skykit_hash12(vec2(pattern, float(i) + 0.5)) - 0.5) * 2.0 * jag;
		if (i >= index) {
			break;
		}
		x = next;
	}
	float wiggle = (skykit_noise2(vec2(t * 90.0, pattern)) - 0.5) * 0.25 * jag;
	return (mix(x, next, at - float(index)) + wiggle) / float(SKYKIT_BOLT_STEPS);
}

// The core (0 to 1) and the glow of one line `d` radians away, `core` radians wide.
vec2 skykit_bolt_line(float d, float core, float pixel, float glow_rad) {
	return vec2(1.0 - smoothstep(core, core + pixel, d), exp(-d / max(glow_rad, 1e-5)));
}

void skykit_lightning_draw(inout SkyKit sk, vec3 color, float energy, float width_px, float glow, float glow_size_deg,
		float jag, int branches, float flash_amount, float flash_size_deg, float darken, float height_m) {
	// The size of a pixel, taken before any branch.
	float pixel = max(length(fwidth(sk.dir)), 1e-6);
	sk.color *= 1.0 - clamp(darken, 0.0, 1.0) * clamp(skykit_weather.y, 0.0, 1.0);
	float bright = skykit_flash.w;
	if (bright <= 0.0) {
		return;
	}
	float reach = length(skykit_flash.xyz);
	vec3 toward = skykit_flash.xyz / max(reach, 1e-5);
	float distance_m = max(reach - 1.0, 0.05) * 1000.0;
	float angle = skykit_angle(sk.dir, toward);
	sk.color += color * bright * flash_amount * (0.12 + exp(-angle / radians(max(flash_size_deg, 0.1))));
	if (sk.cubemap) {
		return;
	}
	float top_m = skykit_deck.x > 0.0 ? skykit_deck.x : height_m;
	float top = atan(max(top_m, 1.0), distance_m);
	float elevation = asin(clamp(sk.dir.y, -1.0, 1.0));
	float t = elevation / top;
	if (t < -0.1 || t > 1.1) {
		return;
	}
	float azimuth = atan(sk.dir.x, -sk.dir.z);
	float bolt_azimuth = atan(toward.x, -toward.z);
	float across = (mod(azimuth - bolt_azimuth + 3.14159265, 6.2831853) - 3.14159265) * cos(elevation);
	if (abs(across) > top * 1.5 + radians(glow_size_deg) * 6.0) {
		return;
	}
	float pattern = floor(fract(bolt_azimuth * 0.159) * 997.0) + floor(distance_m * 0.01);
	float u = clamp(t, 0.0, 1.0);
	float core = pixel * width_px * 0.5;
	float glow_rad = radians(glow_size_deg);
	vec2 lit = skykit_bolt_line(abs(across - skykit_bolt_side(u, pattern, jag) * top), core, pixel, glow_rad);
	for (int b = 0; b < 6; b++) {
		if (b >= branches) {
			break;
		}
		float fork = 0.35 + 0.55 * skykit_hash12(vec2(pattern, 50.5 + float(b)));
		float length_t = 0.15 + 0.3 * skykit_hash12(vec2(pattern, 60.5 + float(b)));
		if (u > fork || u < fork - length_t) {
			continue;
		}
		float along = (fork - u) / length_t;
		float side = skykit_hash12(vec2(pattern, 70.5 + float(b))) < 0.5 ? -1.0 : 1.0;
		float lean = 0.5 + 0.8 * skykit_hash12(vec2(pattern, 80.5 + float(b)));
		float x = skykit_bolt_side(fork, pattern, jag) + side * along * length_t * lean
				+ skykit_bolt_side(1.0 - along, pattern + 17.0 * float(b + 1), jag) * length_t;
		vec2 branch = skykit_bolt_line(abs(across - x * top), core * 0.6, pixel, glow_rad * 0.7) * (1.0 - along) * 0.55;
		lit = max(lit, branch);
	}
	// It comes out of the cloud at the top and meets the ground at the bottom.
	float ends = smoothstep(-0.04, 0.02, t) * smoothstep(1.08, 0.85, t);
	sk.color += color * bright * ends * (energy * lit.x + glow * energy * 0.25 * lit.y);
}

#endif
