// GrassKit's stains, as the blades and the game's ground read them: one map over an area of the ground
// that a GrassStainMap3D draws when a stain falls or changes. The blade shader includes it, and
// grass_ground.gdshaderinc for the game's ground (grasskit_ground_stain()), so both wear the same stain.
//
// The map is one texture with two halves (a shader can only read so many textures in WebGL 2):
// - upper: the colour (sRGB) times how much it covers, and how much it covers (0..1).
// - lower: how wet, how far up a blade, how much darker where thick, each times how thick it lies, and
//   how thick it lies (0..1).
// Later stains lie over earlier ones, so where they overlap their colours mix by how much each covers.

#ifndef GRASSKIT_STAIN
#define GRASSKIT_STAIN

#include "res://addons/grass_kit/field/grass_color.gdshaderinc"

global uniform sampler2D grasskit_stain_map;
// The area the map covers (x, z, width, depth). Width 0: no stains, and the map is never read.
global uniform vec4 grasskit_stain_area;

// The roughness and the shine of a wet stain.
#if CURRENT_RENDERER == RENDERER_MOBILE
// It lights in half precision: a smoother blade with its back to the sun comes out black.
const float GRASSKIT_WET_ROUGHNESS = 0.5;
#else
const float GRASSKIT_WET_ROUGHNESS = 0.22;
#endif
const float GRASSKIT_WET_SPECULAR = 0.5;

// The stain at a ground point (x, z). `stain`: its colour as ALBEDO takes it, and how much it covers.
// `look`: how wet it is, and how far up a blade it goes. False where there is none.
bool grasskit_stain_at(vec2 xz, out vec4 stain, out vec2 look) {
	stain = vec4(0.0);
	look = vec2(0.0);
	if (grasskit_stain_area.z <= 0.0) {
		return false;
	}
	vec2 uv = (xz - grasskit_stain_area.xy) / grasskit_stain_area.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return false;
	}
	// Half a texel inside its half, so the filter never mixes one half with the other.
	float half_texel = 0.5 / float(textureSize(grasskit_stain_map, 0).y);
	float v = clamp(uv.y * 0.5, half_texel, 0.5 - half_texel);
	vec4 colour = textureLod(grasskit_stain_map, vec2(uv.x, v), 0.0);
	if (colour.a < 0.004) {
		return false;
	}
	vec4 more = textureLod(grasskit_stain_map, vec2(uv.x, v + 0.5), 0.0);
	vec3 traits = clamp(more.rgb / max(more.a, 0.004), 0.0, 1.0);
	vec3 rgb = grasskit_srgb_to_linear(clamp(colour.rgb / colour.a, 0.0, 1.0));
	rgb *= 1.0 - traits.z * smoothstep(0.15, 0.85, more.a);
	stain = vec4(grasskit_from_linear(rgb), colour.a);
	look = traits.xy;
	return true;
}

float grasskit_stain_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Grain of the ground (0..1), specks of some 5 cm: where a stain is thin some of them wear it and
// others do not, as some blades do.
float grasskit_stain_grain(vec2 xz) {
	vec2 p = xz * 22.0;
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float low = mix(grasskit_stain_hash(cell), grasskit_stain_hash(cell + vec2(1.0, 0.0)), f.x);
	float high = mix(grasskit_stain_hash(cell + vec2(0.0, 1.0)), grasskit_stain_hash(cell + vec2(1.0, 1.0)), f.x);
	return mix(low, high, f.y);
}

#endif
