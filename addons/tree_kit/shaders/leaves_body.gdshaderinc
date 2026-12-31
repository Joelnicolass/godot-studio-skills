// Leaves cut out of a sheet of photographed branches, on the cards that the program lays (blender/tree_grow.py).
// The normals of the mesh are those of its clump, not of each card: a crown takes the light as one body, clump by clump.
// Light goes through the leaves. The tree leans, each branch bends by the weight painted in UV2, and every leaf trembles
// on its own (tree_wind.gdshaderinc). What a game may define before it includes this: see bark_body.gdshaderinc.
// COLOR: red, how much sky gets there; blue, a random number of the card. UV2: 0 where the branch grows to 1 at its tip,
// and how far to the sides.

#include "tree_wind.gdshaderinc"
#include "tree_light.gdshaderinc"

#ifndef TREE_IS_GONE
#define TREE_IS_GONE(away_m, pixel) false
#endif

uniform sampler2D leaf_color : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D leaf_normal : hint_normal, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.7;
// How much light goes through a leaf that has it behind, and its colour against the one that bounces.
uniform float see_through : hint_range(0.0, 3.0) = 1.5;
uniform vec3 through_tint : source_color = vec3(0.86, 1.0, 0.7);
// How much each leaf takes the light on its own, apart from its clump.
uniform float bumps : hint_range(0.0, 1.0) = 0.6;
// The light of the sky, on the leaves that look up.
uniform float sky : hint_range(0.0, 3.0) = 1.2;
// 0 day, 1 night: by moonlight the eye hardly sees colour, and leaves let little through.
uniform float night : hint_range(0.0, 1.0) = 0.0;
group_uniforms wind;
// How far the tip of a branch goes in a full gust (m).
uniform float branch_flex : hint_range(0.0, 1.0, 0.01) = 0.16;
// How much each leaf trembles inside its card, and how many leaves fit across the whole sheet, more or less.
uniform float leaf_flutter : hint_range(0.0, 2.0, 0.01) = 0.8;
uniform float leaves_across : hint_range(4.0, 120.0, 1.0) = 46.0;
group_uniforms;

varying vec4 leaf;
varying vec3 blade;
varying float windy;
varying flat float away;

void vertex() {
	float now = TIME; // So that Godot knows that it moves, and TAA leaves no trail.
	leaf = COLOR;
	away = distance(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, MODEL_MATRIX[3].xyz);
	float wind_here = 0.0;
#ifndef TREE_PHOTO
	VERTEX = tree_lean(VERTEX, COLOR, MODEL_MATRIX, INSTANCE_CUSTOM, wind_here);
#endif
	windy = wind_here;
	const vec3 UP_WAY = vec3(0.0, 1.0, 0.0);
	float beat = tree_clock() * TAU * mix(0.55, 0.95, COLOR.b) + COLOR.b * 61.0;
	vec3 whole = tree_wind_way() * (0.55 + 0.45 * sin(beat)) + UP_WAY * (0.35 * sin(beat * 1.37 + 1.1) - 0.2);
	vec3 sides = UP_WAY * sin(beat * 2.9 + COLOR.b * 17.0 + UV2.x * 3.0) * UV2.y * 0.35;
	VERTEX += tree_to_model((whole * UV2.x * UV2.x + sides) * branch_flex * windy, MODEL_MATRIX);
}

void fragment() {
	if (TREE_IS_GONE(away, FRAGCOORD.xy)) {
		discard;
	}
	// Each leaf trembles at its own beat: it slides its bit of the texture, and as it tilts it takes another light.
	vec2 spot = UV * leaves_across * TAU;
	float own = leaf.b * 50.0 + sin(spot.x * 0.61 + leaf.b * 9.0) * 1.7 + cos(spot.y * 0.53 - leaf.b * 7.0) * 1.7;
	vec2 tremble = vec2(sin(tree_clock() * 9.0 + own), sin(tree_clock() * 11.8 + own * 1.7 + 2.0));
	vec2 at = UV + tremble * leaf_flutter * windy * 0.10 / leaves_across;
	// The mipmap by hand: the smallest ones, and the ones of a tilted card, have no holes left and would show its edges.
	vec2 texels = UV * vec2(textureSize(leaf_color, 0));
	float blur = 0.5 * log2(length(dFdx(texels)) * length(dFdy(texels)) + 0.0001) - 0.7;
	vec4 photo = textureLod(leaf_color, at, clamp(blur, 0.0, 3.5));
	vec3 across = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	ALPHA = photo.a;
#ifndef TREE_PHOTO
	// Seen on edge a card is a line: its leaves go away before that.
	float turn = fract(sin(dot(floor(UV * 90.0), vec2(12.9898, 78.233)) + leaf.b * 17.0) * 43758.5453);
	ALPHA *= step(turn, smoothstep(0.06, 0.34, abs(dot(across, VIEW))) * 1.01);
#endif
	ALPHA_SCISSOR_THRESHOLD = 0.5;

	vec3 mass = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	// Compressed as a normal map, a texture keeps only x and y.
	vec3 bump = vec3(texture(leaf_normal, at).xy * 2.0 - 1.0, 0.0);
	bump.z = sqrt(max(1.0 - dot(bump.xy, bump.xy), 0.0));
	bump = normalize(bump + vec3(tremble * leaf_flutter * windy * 0.45, 0.0));
	// Which way the photo lies on its card: the mesh can't tell, its normals are the clump's. A card is seen from both
	// sides, and from behind a leaf leans the other way.
	vec3 step_x = dFdx(VERTEX);
	vec3 step_y = dFdy(VERTEX);
	vec2 uv_x = dFdx(UV);
	vec2 uv_y = dFdy(UV);
	float turned = sign(uv_x.x * uv_y.y - uv_y.x * uv_x.y);
	vec3 to_right = normalize((step_x * uv_y.y - step_y * uv_x.y) * turned);
	vec3 to_top = normalize((step_x * uv_y.x - step_y * uv_x.x) * turned);
	float side = dot(cross(to_right, to_top), VIEW) < 0.0 ? -1.0 : 1.0;
	vec3 aside = (to_right * bump.x + to_top * bump.y) * side;
	NORMAL = normalize(mass + aside * bumps);
	blade = normalize(across * sign(dot(across, VIEW)) * max(bump.z, 0.1) + aside);

	vec3 color = photo.rgb * tint * mix(0.9, 1.1, leaf.b) * mix(0.5, 1.0, leaf.r);
#ifndef TREE_PHOTO
	color = tree_by_moon(color, night);
#endif
	ALBEDO = color;
	ROUGHNESS = roughness;
	SPECULAR = 0.2 * leaf.r;
	float open = 0.5 + 0.5 * dot(normalize(mass + blade), VIEW_MATRIX[1].xyz);
	AO = mix(0.2, 1.0, leaf.r) * mix(0.3, 1.0, open * open);
	AO_LIGHT_AFFECT = 0.0;
#ifdef TREE_PHOTO
	// Pictures have no place for how much sky gets to a leaf. Nothing here is metal: it goes there.
	METALLIC = leaf.r;
#else
	AO *= sky;
#endif
}

void light() {
	float behind = clamp(-dot(blade, LIGHT), 0.0, 1.0);
	vec3 through = tree_through(see_through, through_tint, night);
	vec3 lit = tree_leaf_light(dot(NORMAL, LIGHT), behind, -dot(VIEW, LIGHT), through, leaf.r);
	DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
