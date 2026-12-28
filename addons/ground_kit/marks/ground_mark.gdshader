shader_type canvas_item;
render_mode unshaded, blend_mix;

// One mark, drawn from above on the map that `SoftGround3D` reads: red is how far down it goes, green how far up its
// rim rises (both in meters) and blue how pressed the ground is. A new mark covers the ones below, and comes up
// through a noise: some patches of it give way before others.

// The side of the biggest patches of the noise.
const float PATCH_M = 0.045;
// The part of the time that each patch takes to go all the way down. Near 0 they pop, at 1 the whole mark sinks at once.
const float SLOWNESS = 0.4;

uniform sampler2D shape : filter_linear_mipmap, repeat_disable;
uniform vec3 area = vec3(0.0, 0.0, 24.0); // center and side of the map, in meters
uniform float appear_s = 0.0;
uniform float since_s = 0.0; // since the marks were placed on the map

varying flat vec3 size; // depth and rim, in meters, and how far its shape crumbled
varying flat float grown; // from 0, just pressed, to 1

void vertex() {
	size = INSTANCE_CUSTOM.xyz;
	grown = appear_s > 0.0 ? clamp((INSTANCE_CUSTOM.w + since_s) / appear_s, 0.0, 1.0) : 1.0;
}

float chance(ivec2 cell) {
	uvec2 key = uvec2(cell) * uvec2(1597334673u, 3812015801u);
	return float((key.x ^ key.y) * 1597334673u) / 4294967295.0;
}

float noise(vec2 at) {
	ivec2 cell = ivec2(floor(at));
	vec2 part = smoothstep(0.0, 1.0, fract(at));
	return mix(
		mix(chance(cell), chance(cell + ivec2(1, 0)), part.x),
		mix(chance(cell + ivec2(0, 1)), chance(cell + ivec2(1, 1)), part.x),
		part.y);
}

// How much of the mark there is already at a point of the map, in meters.
float shown(vec2 at) {
	float turn = noise(at / PATCH_M) * 0.55 + noise(at / PATCH_M * 2.7) * 0.3 + noise(at / PATCH_M * 7.1) * 0.15;
	// The noise seldom gets to its ends: stretched, the first patch comes at once and the last one on time.
	turn = clamp((turn - 0.25) / 0.5, 0.0, 1.0);
	return smoothstep(0.0, 1.0, (grown - turn * (1.0 - SLOWNESS)) / SLOWNESS);
}

void fragment() {
	float level = textureLod(shape, UV, size.z).r - 128.0 / 255.0;
	float down = max(-level, 0.0) * 2.0;
	float up = max(level, 0.0) * 2.0;
	float pressed = smoothstep(0.05, 0.4, down);
	float there = smoothstep(0.02, 0.25, max(down, up));
	if (grown < 1.0) {
		// In meters of the ground, so that the patches stay put when the map moves on.
		there *= shown((FRAGCOORD.xy * SCREEN_PIXEL_SIZE - 0.5) * area.z + area.xy);
	}
	COLOR = vec4(down * size.x, up * size.y, pressed, there);
}
