// SkyRays: rays of sunlight in the sky through the gaps of the cloud deck that casts shadows. For
// a pixel near the sun it steps along the view through the air under the deck; at each step it
// asks the deck (skykit_deck_at) whether the sun reaches that point of the air through a gap. The
// lit share of the way lights the pixel: shafts of lit air fan out from the sun between the
// shadows of the clouds, and they move with the clouds. The shadow test is the one of "Volumetric
// Light Scattering as a Post-Process", Kenny Mitchell, GPU Gems 3 ch. 13
// (https://developer.nvidia.com/gpugems/gpugems3/part-ii-light-and-shadows/chapter-13-volumetric-light-scattering-post-process)
// turned around: the deck is known everywhere, so it asks it along the view instead of blurring
// the screen toward the sun. Only the sky: shafts over the ground and the world need a pass over
// the screen.

#ifndef SKYKIT_RAYS
#define SKYKIT_RAYS

#include "res://addons/sky_kit/shaders/sky_deck.gdshaderinc"

// The planet's radius, in metres.
const float SKYKIT_RAYS_PLANET_M = 6360000.0;

// How much of the air a view ray crosses on its way up to the casting deck the sun lights, 0 to 1:
// at each step the sun's light reaches that point of the air through the deck (open) or not, so
// the air under a gap is lit and the air under a cloud is in its shadow. Seen from the camera, the
// lit columns fan out from the sun. 1 with no deck or from over it.
float skykit_rays_open(vec3 dir, vec3 eye, vec3 sun, int count, float jitter) {
	float height = skykit_deck.x;
	if (height <= 0.0 || eye.y >= height || sun.y <= 0.0) {
		return 1.0;
	}
	// Where the view meets the deck on a round planet (the root that stays exact in floats).
	float b = (SKYKIT_RAYS_PLANET_M + eye.y) * dir.y;
	float c = (eye.y - height) * (2.0 * SKYKIT_RAYS_PLANET_M + eye.y + height);
	float s = sqrt(max(b * b - c, 0.0));
	float far = min(b > 0.0 ? -c / (b + s) : s - b, height * 40.0);
	float open = 0.0;
	for (int i = 0; i < 32; i++) {
		if (i >= count) {
			break;
		}
		float t = far * (float(i) + jitter) / float(count);
		vec3 at = eye + dir * t;
		// The planet curves away under a far point: it is higher over the ground than it looks.
		float y = at.y + t * t / (2.0 * SKYKIT_RAYS_PLANET_M);
		open += 1.0 - skykit_deck_at(at.xz + sun.xz * max(height - y, 0.0) / max(sun.y, SKYKIT_DECK_LOW_LIGHT));
	}
	return open / float(count);
}

void skykit_rays_draw(inout SkyKit sk, vec3 eye, vec3 color, float intensity, float reach_deg, float low_sun,
		float contrast, int steps) {
	if (sk.cubemap || skykit_deck.x <= 0.0 || sk.sun_energy <= 0.0 || sk.dir.y < -0.02 || sk.sun.y <= 0.0) {
		return;
	}
	float reach = radians(max(reach_deg, 1.0));
	float angle = skykit_angle(sk.dir, sk.sun);
	if (angle >= reach) {
		return;
	}
	// A different start per pixel turns banding into fine noise.
	float jitter = skykit_hash13(sk.dir * 1731.0);
	float lit = skykit_rays_open(sk.dir, eye, sk.sun, clamp(steps, 4, 32), jitter);
	// Contrast pushes the shafts apart from the shadows between them.
	lit = clamp(mix(lit, smoothstep(0.25, 0.85, lit), clamp(contrast, 0.0, 1.0)), 0.0, 1.0);
	float falloff = 1.0 - angle / reach;
	falloff *= falloff;
	float low = 1.0 + max(low_sun, 0.0) * (1.0 - smoothstep(0.0, 0.5, sk.sun.y));
	float up = smoothstep(0.0, 0.04, sk.sun.y) * smoothstep(-0.02, 0.03, sk.dir.y);
	sk.color += color * sk.sun_energy * intensity * lit * falloff * low * up * (1.0 - sk.night);
}

#endif
