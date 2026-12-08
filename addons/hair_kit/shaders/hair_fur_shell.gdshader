// HairKit's fur shells: a mesh drawn again many times, each copy (a shell) a little further out along
// its normals, each showing the strands that reach that far, so short hair stands up from it: fur,
// a pelt, a beard's stubble, a buzz cut, moss, a carpet, a tennis ball. HairShells3D makes the copies
// (their UV2.x tells each how far out it is, above 0 off the skin and 1 at the tips) and draws them
// over its parent mesh, skinned as it is: the parent's own material is the skin between the strands
// (give it the fur's root colour). The strands are grown in the shader, one in each cell of a grid over
// the UVs, each its own length, thinner to its tip; `mask` says where the fur grows and how long. Lit
// as Kajiya-Kay along the strands, which comb and wind bend.
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

#include "res://addons/hair_kit/shaders/hair.gdshaderinc"

group_uniforms fur;
// How far the tips stand out from the skin (m).
uniform float length_m : hint_range(0.0, 0.2, 0.0005) = 0.015;
// Strands across one UV unit (more: finer fur; mind the mesh's UV size).
uniform float density : hint_range(4.0, 2048.0, 1.0) = 300.0;
// How thick a strand is at its root, as a share of its cell; and how much of it is left at its tip.
uniform float thickness : hint_range(0.05, 1.0) = 1.0;
uniform float taper : hint_range(0.0, 1.0) = 0.45;
// How much the strands' lengths vary (0 all as long, 1 from nothing to full).
uniform float length_variation : hint_range(0.0, 1.0) = 0.5;
// R: where fur grows (black: bare); G: how long it is there (white: `length_m`). White: everywhere.
uniform sampler2D mask : hint_default_white, filter_linear_mipmap;
// Which way the fur is combed, in the world (m at the tips, as gravity pulls it): it bends toward
// it, more at the tips.
uniform vec3 comb = vec3(0.0, -0.006, 0.0);
// How far the wind moves the tips (m), and how fast.
uniform float sway_m : hint_range(0.0, 0.02, 0.0005) = 0.001;
uniform float sway_hz : hint_range(0.0, 4.0, 0.05) = 0.8;

group_uniforms color;
uniform vec4 root_color : source_color = vec4(0.2, 0.13, 0.08, 1.0);
uniform vec4 tip_color : source_color = vec4(0.58, 0.42, 0.28, 1.0);
// A pattern over the fur (spots, stripes), multiplied in. White: none.
uniform sampler2D pattern : source_color, hint_default_white, filter_linear_mipmap;
// How dark the fur is deep down near the skin (light hardly gets in).
uniform float occlusion : hint_range(0.0, 1.0) = 0.5;
// How much each strand's shade strays from the next.
uniform float strand_shade : hint_range(0.0, 1.0) = 0.3;

group_uniforms sheen;
uniform vec4 sheen_color : source_color = vec4(0.35, 0.33, 0.3, 1.0);
uniform float sheen_shift : hint_range(-0.5, 0.5) = 0.05;
uniform float sheen_sharpness : hint_range(4.0, 256.0) = 40.0;
// How far the light wraps round the fur (0: none).
uniform float wrap : hint_range(0.0, 1.0) = 0.6;
group_uniforms;

varying float shell;
varying vec3 fur_way;
varying float fur_strand;

void vertex() {
	shell = UV2.x;
	vec2 grows = textureLod(mask, UV, 0.0).rg;
	float reach = length_m * grows.g * step(0.01, grows.r);
	vec3 combed = (inverse(MODEL_MATRIX) * vec4(comb, 0.0)).xyz;
	float wave = TIME * sway_hz * 6.2831853 + dot(VERTEX, vec3(3.1, 2.3, 4.7));
	vec3 swayed = (TANGENT * sin(wave) + BINORMAL * 0.6 * sin(wave * 1.7 + 1.3)) * sway_m;
	vec3 bent = (combed + swayed) * shell * shell;
	VERTEX += NORMAL * reach * shell + bent * step(1e-5, reach);
	// The way the strand runs here: out along the normal, bent toward the comb at its tip.
	fur_way = normalize(MODELVIEW_MATRIX * vec4(NORMAL * max(reach, 1e-4) + (combed + swayed) * 2.0 * shell, 0.0)).xyz;
}

void fragment() {
	vec2 cell = UV * density;
	vec2 id = floor(cell);
	float pick = hair_hash(id);
	float pick2 = hair_hash(id + 17.31);
	vec2 inside = fract(cell) - 0.5 - (vec2(pick, pick2) - 0.5) * 0.4;
	float tall = 1.0 - length_variation * pick2;
	float up = shell / max(tall, 1e-3);
	float radius = 0.5 * thickness * mix(1.0, taper, clamp(up, 0.0, 1.0));
	vec2 grows = texture(mask, UV).rg;
	float there = step(0.01, grows.r) * step(up, 1.0);
	ALPHA = there * (1.0 - smoothstep(radius - 0.05, radius, length(inside)));
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float deep = mix(1.0 - occlusion, 1.0, smoothstep(0.0, 1.0, shell));
	vec3 base = mix(root_color.rgb, tip_color.rgb, clamp(up, 0.0, 1.0));
	ALBEDO = base * texture(pattern, UV).rgb * deep * (1.0 - strand_shade * pick);
	fur_strand = pick;
}

void light() {
	vec3 lit = LIGHT_COLOR * ATTENUATION;
	float n_dot_l = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += lit * hair_wrap(n_dot_l, wrap) / PI;
	vec3 half_way = normalize(LIGHT + VIEW);
	float sheen = hair_sheen(normalize(fur_way), NORMAL, half_way, sheen_shift + (fur_strand - 0.5) * 0.2, sheen_sharpness);
	SPECULAR_LIGHT += lit * sheen_color.rgb * sheen * smoothstep(-0.2, 0.3, n_dot_l) * shell;
}
