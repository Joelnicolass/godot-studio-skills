shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The bark of the trees of the kit. The mesh carries two sets of coordinates that follow the grain: UV, of
// the part of the tree it belongs to (trunk, buttress or root), and UV2, of the part next to it. Where they meet, the
// higher of the two barks wins. Moss, lichen, wet streaks and splashed mud go on top.
// COLOR: red is how much light gets there, green how much moss likes it, blue a random patch, alpha the weight of UV.
// CUSTOM0: its levels.

#include "tree_fade.gdshaderinc"

// The side of a tile of bark, in meters: the one of the models.
const float TILE_M = 1.2;
const int STEPS = 12;

group_uniforms Bark;
uniform sampler2D bark_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Red is the height, green the roughness and blue how much light gets down the cracks.
uniform sampler2D bark_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
// How grey the bark is: 1 takes all of its color.
uniform float grey : hint_range(0.0, 1.0) = 0.3;
// How deep the cracks are.
uniform float relief_m : hint_range(0.0, 0.06, 0.001) = 0.02;
uniform float relief_reach_m = 18.0;

group_uniforms Moss;
uniform sampler2D moss_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_detail : filter_linear_mipmap, repeat_enable;
uniform vec3 moss_tint : source_color = vec3(1.0);
uniform float moss : hint_range(0.0, 1.0) = 0.5;
uniform float lichen : hint_range(0.0, 1.0) = 0.4;

group_uniforms Water;
uniform float wetness : hint_range(0.0, 1.0) = 0.5;

group_uniforms Mud;
uniform sampler2D mud_color : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 mud_tint : source_color = vec3(1.0);
// How high the rain splashes the earth.
uniform float mud_m : hint_range(0.0, 1.5, 0.01) = 0.35;

varying vec3 at; // in the tree, in meters
varying vec4 patches;
varying float skywards;
varying flat vec2 share;

void vertex() {
	at = VERTEX;
	patches = COLOR;
	skywards = NORMAL.y;
	share = level_share(CUSTOM0.x, CUSTOM0.y, distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz));
	if (share.x <= 0.0 || share.y >= 1.0) {
		VERTEX = vec3(0.0);
	}
}

float chance(ivec3 cell) {
	uvec3 key = uvec3(cell) * uvec3(1597334673u, 3812015801u, 2798796415u);
	return float((key.x ^ key.y ^ key.z) * 1597334673u) / 4294967295.0;
}

float noise(vec3 p) {
	ivec3 i = ivec3(floor(p));
	vec3 f = smoothstep(0.0, 1.0, fract(p));
	vec4 low = vec4(chance(i), chance(i + ivec3(1, 0, 0)), chance(i + ivec3(0, 1, 0)), chance(i + ivec3(1, 1, 0)));
	i.z += 1;
	vec4 high = vec4(chance(i), chance(i + ivec3(1, 0, 0)), chance(i + ivec3(0, 1, 0)), chance(i + ivec3(1, 1, 0)));
	vec4 mixed = mix(low, high, f.z);
	return mix(mix(mixed.x, mixed.y, f.x), mix(mixed.z, mixed.w, f.x), f.y);
}

// Which way u (first column) and v (second) grow over the surface, per meter, and the way out of it.
mat3 grain(vec3 position, vec3 normal, vec2 uv) {
	vec3 dx = dFdx(position);
	vec3 dy = dFdy(position);
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	vec3 across = cross(dy, normal);
	vec3 along = cross(normal, dx);
	float size = dot(dx, across);
	size = abs(size) < 1e-12 ? 1e-12 : size;
	return mat3((across * ux.x + along * uy.x) / size, (across * ux.y + along * uy.y) / size, normal);
}

// Where the line of sight meets the bark, that goes down from the mesh.
vec2 sink(vec2 uv, vec2 slide, vec2 dx, vec2 dy) {
	float part = 1.0 / float(STEPS);
	float depth = 0.0;
	float before = 0.0;
	for (int i = 0; i < STEPS; i++) {
		float under = 1.0 - textureGrad(bark_detail, uv + slide * depth, dx, dy).r;
		if (under <= depth) {
			float over = before / max(before + depth - under, 1e-4);
			return uv + slide * (depth - part * (1.0 - over));
		}
		before = under - depth;
		depth += part;
	}
	return uv + slide;
}

vec3 turned(vec2 uv, vec2 dx, vec2 dy, mat3 ways, vec3 normal) {
	vec3 bump = textureGrad(bark_normal, uv, dx, dy).xyz * 2.0 - 1.0;
	bump.z = sqrt(max(1.0 - dot(bump.xy, bump.xy), 0.0));
	return normalize(normalize(ways[0]) * bump.x - normalize(ways[1]) * bump.y + normal * max(bump.z, 0.2));
}

void fragment() {
	float away = length(VERTEX);
	float near = 1.0 - smoothstep(relief_reach_m * 0.3, relief_reach_m, away);
	vec3 normal = normalize(NORMAL);
	vec2 own = UV;
	vec2 other = UV2;
	vec2 own_dx = dFdx(own);
	vec2 own_dy = dFdy(own);
	vec2 other_dx = dFdx(other);
	vec2 other_dy = dFdy(other);
	mat3 own_ways = grain(VERTEX, normal, own);
	mat3 other_ways = grain(VERTEX, normal, other);
	bool is_shared = patches.a < 0.98;

	float facing = max(dot(normal, VIEW), 0.0);
	if (near > 0.0 && facing > 0.05) {
		vec3 slide = -(VIEW - normal * facing) / max(facing, 0.3) * relief_m * near;
		// Thin wood has thinner bark, and shallower cracks.
		slide *= min(1.0 / (TILE_M * max(length(own_ways[0]), 0.001)), 1.0);
		own = sink(own, vec2(dot(own_ways[0], slide), dot(own_ways[1], slide)), own_dx, own_dy);
		if (is_shared) {
			other = sink(other, vec2(dot(other_ways[0], slide), dot(other_ways[1], slide)), other_dx, other_dy);
		}
	}

	vec3 matter = textureGrad(bark_detail, own, own_dx, own_dy).rgb;
	vec3 color = textureGrad(bark_color, own, own_dx, own_dy).rgb;
	vec3 bumped = turned(own, own_dx, own_dy, own_ways, normal);
	if (is_shared) {
		vec3 next = textureGrad(bark_detail, other, other_dx, other_dy).rgb;
		float mine = smoothstep(-0.25, 0.25, (matter.r - next.r) * 0.6 + patches.a * 2.0 - 1.0);
		matter = mix(next, matter, mine);
		color = mix(textureGrad(bark_color, other, other_dx, other_dy).rgb, color, mine);
		bumped = normalize(mix(turned(other, other_dx, other_dy, other_ways, normal), bumped, mine));
	}
	float height = matter.r;
	float open = matter.b * mix(0.75, 1.0, height);

	// Big patches, so that no tile looks like the next one.
	float big = noise(at * vec3(2.3, 0.9, 2.3));
	float fine = noise(at * 19.0) * 0.6 + noise(at * 47.0) * 0.4;
	color = mix(color, vec3(dot(color, vec3(0.3, 0.55, 0.15))), grey) * tint;
	color *= mix(0.55, 1.3, big * 0.6 + patches.b * 0.4) * mix(0.45, 1.0, smoothstep(0.0, 0.4, height));

	// Rain runs down in streaks and stays in the cracks.
	float streak = noise(at * vec3(9.0, 0.35, 9.0)) * 0.7 + noise(at * vec3(27.0, 0.9, 27.0)) * 0.3;
	float wet = wetness * smoothstep(0.42, 0.72, streak + 0.12 * (1.0 - height) + 0.15 * exp(-max(at.y, 0.0)));
	color *= mix(1.0, 0.45, wet);
	float rough = mix(max(matter.g, 0.6), 0.32, wet * 0.85);

	// Lichen: pale crusts with a crisp edge, on what sticks out.
	float crust = noise(at * 5.3 + 11.0) * 0.55 + noise(at * 13.0 + 3.0) * 0.27 + fine * 0.18;
	crust = lichen * smoothstep(0.58, 0.68, crust + 0.10 * height - 0.12 * wet) * (0.55 + 0.45 * fine);
	color = mix(color, vec3(0.36, 0.35, 0.28) * (0.35 + 0.5 * fine + 0.45 * height), crust * 0.8);
	rough = mix(rough, 0.95, crust);
	bumped = normalize(mix(bumped, normal, crust * 0.45));

	// Moss: it grows where the mesh says, from the cracks outwards, and hides them.
	vec2 moss_at = own * TILE_M * 0.5;
	float grown = patches.g + (noise(at * 3.1) - 0.5) * 0.55 + (fine - 0.5) * 0.35 + (0.5 - height) * 0.18;
	grown = smoothstep(0.0, 0.16, grown - (1.0 - moss));
	if (grown > 0.0) {
		vec3 cushion = textureGrad(moss_detail, moss_at * 2.0, own_dx * TILE_M, own_dy * TILE_M).rgb;
		vec3 green = textureGrad(moss_color, moss_at * 2.0, own_dx * TILE_M, own_dy * TILE_M).rgb * moss_tint;
		color = mix(color, green * mix(0.5, 1.5, cushion.r * 0.5 + fine * 0.5), grown);
		rough = mix(rough, 0.92, grown);
		bumped = normalize(mix(bumped, normalize(normal + (bumped - normal) * 0.35), grown));
		open = mix(open, 0.75 + 0.25 * cushion.r, grown * 0.8);
	}

	// The earth that the rain splashes, higher in some places.
	float splash = mud_m * (0.25 + 1.1 * big * big + 0.7 * (noise(at * vec3(8.0, 2.0, 8.0)) - 0.35)) - at.y;
	splash = smoothstep(-0.02, 0.16, splash + (fine - 0.5) * 0.14 + (0.5 - height) * 0.06);
	vec3 earth = texture(mud_color, at.xz * 0.45 + vec2(at.y * 0.4)).rgb * mud_tint;
	// What faces the sky gets washed, and so do the ridges.
	splash *= (1.0 - 0.75 * smoothstep(0.2, 0.9, skywards)) * (1.0 - 0.45 * height);
	color = mix(color, earth * (0.5 + 0.5 * fine), splash);
	rough = mix(rough, 0.72, splash);
	open = mix(open, 1.0, splash * 0.6);

	ALBEDO = color;
	NORMAL = bumped;
	ROUGHNESS = rough;
	SPECULAR = mix(0.35, 0.5, wet);
	AO = patches.r * open;
	AO_LIGHT_AFFECT = 0.55;
	if (is_other_level(share, FRAGCOORD.xy, frame_turn(PROJECTION_MATRIX, VIEWPORT_SIZE))) {
		discard;
	}
}
