shader_type spatial;
render_mode cull_disabled;

// Leaves cut out of a sheet: the branches of the crowns and the leaves of the climbers. The mesh says where the light
// comes from: its normals are not the ones of each card but the ones of the whole mass of leaves, so that it takes the
// light as one body. Farther away the cards shrink one by one while the rest grow, so nothing ever jumps.
// COLOR: red is how much light gets there, blue a random card, green and alpha its levels (see tree_fade.gdshaderinc).
// CUSTOM0: where the card grows from, and its turn to shrink.

#include "tree_fade.gdshaderinc"
#include "tree_light.gdshaderinc"

uniform sampler2D leaf_color : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D leaf_normal : hint_normal, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
// How grey the leaves are: 1 takes all of their color.
uniform float grey : hint_range(0.0, 1.0) = 0.6;
uniform float roughness : hint_range(0.0, 1.0) = 0.7;
// How much light goes through a leaf that has it behind.
uniform float see_through : hint_range(0.0, 2.0) = 0.9;
// How much each leaf catches the light on its own, apart from its mass.
uniform float bumps : hint_range(0.0, 1.0) = 0.6;
// The light of the sky on the leaves that look up.
uniform float sky : hint_range(0.0, 3.0) = 1.6;
// The wet shine of each leaf.
uniform float shine : hint_range(0.0, 1.0) = 0.3;

group_uniforms Thinning;
uniform float thin_from_m = 14.0;
uniform float thin_to_m = 60.0;
// The part of the cards that is left at the end.
uniform float thin_least : hint_range(0.05, 1.0) = 0.3;

varying vec4 leaf;
varying flat vec2 share;
varying flat float tree_luck;
varying vec3 blade; // where the leaf itself looks at

void vertex() {
	leaf = COLOR;
	vec3 tree = MODEL_MATRIX[3].xyz;
	float away = distance(CAMERA_POSITION_WORLD, tree);
	share = level_share(COLOR.g * 4.0, COLOR.a * 4.0, away);
	tree_luck = fract(sin(dot(floor(tree.xz * 10.0), vec2(12.9898, 78.233))) * 43758.5453);
	float gone = 1.0 - clamp((away - thin_from_m) / (thin_to_m - thin_from_m), 0.0, 1.0);
	float left = mix(thin_least, 1.0, gone * gone);
	float size = clamp((left * 1.12 - CUSTOM0.w) / 0.12, 0.0, 1.0) * inversesqrt(left);
	if (share.x <= 0.0 || share.y >= 1.0) {
		size = 0.0;
	}
	VERTEX = CUSTOM0.xyz + (VERTEX - CUSTOM0.xyz) * size;
}

void fragment() {
	// The mipmap is chosen by hand: the smallest ones, or the ones that a slanted card would get, have no holes left and
	// the card would show its straight edges.
	vec2 texels = UV * vec2(textureSize(leaf_color, 0));
	float blur = 0.5 * log2(length(dFdx(texels)) * length(dFdy(texels)) + 0.0001) - 0.7;
	vec4 sheet = textureLod(leaf_color, UV, clamp(blur, 0.0, 3.5));
	// A card seen from its edge is a line: its leaves go away before that.
	vec3 across = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	vec2 patch = floor(UV * 90.0);
	float turn = fract(sin(dot(patch, vec2(12.9898, 78.233)) + leaf.b * 17.0) * 43758.5453);
	ALPHA = sheet.a * step(turn, smoothstep(0.06, 0.34, abs(dot(across, VIEW))) * 1.01);
	if (is_other_level(share, FRAGCOORD.xy, frame_turn(PROJECTION_MATRIX, VIEWPORT_SIZE))) {
		ALPHA = 0.0;
	}
	ALPHA_SCISSOR_THRESHOLD = 0.5;

	// Both faces of a card take the light of the mass.
	vec3 mass = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	vec3 bump = texture(leaf_normal, UV).xyz * 2.0 - 1.0;
	vec3 aside = normalize(TANGENT) * bump.x + normalize(BINORMAL) * bump.y;
	NORMAL = normalize(mass + aside * bumps);
	blade = normalize(across * sign(dot(across, VIEW)) * max(bump.z, 0.1) + aside);

	vec3 color = mix(sheet.rgb, vec3(dot(sheet.rgb, vec3(0.3, 0.55, 0.15))), grey) * tint;
	color *= mix(0.8, 1.2, tree_luck) * mix(0.9, 1.1, leaf.b) * mix(0.5, 1.0, leaf.r);
	ALBEDO = color;
	ROUGHNESS = roughness;
	SPECULAR = 0.2 * leaf.r;
	AO = mix(0.2, 1.0, leaf.r) * sky_light(mass, blade, VIEW_MATRIX[1].xyz) * sky;
	AO_LIGHT_AFFECT = 0.0;
}

void light() {
	vec3 arriving = ATTENUATION * LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += arriving * leaf_light(NORMAL, blade, LIGHT, VIEW, see_through) * mix(0.25, 1.0, leaf.r);
	float glint = pow(clamp(dot(blade, normalize(LIGHT + VIEW)), 0.0, 1.0), 22.0);
	SPECULAR_LIGHT += arriving * glint * shine * leaf.r;
}
