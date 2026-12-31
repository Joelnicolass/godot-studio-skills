shader_type spatial;
render_mode cull_disabled;

// The photos that ImpostorKit takes of TreeKit's trees, in the light of the trees themselves: put it in the `material` of
// the ImpostorSet, with the same numbers as the leaves. It needs both kits in the game.

uniform vec3 through_tint : source_color = vec3(0.86, 1.0, 0.7);
uniform float see_through : hint_range(0.0, 3.0) = 1.5;
uniform float sky : hint_range(0.0, 3.0) = 1.2;
uniform float night : hint_range(0.0, 1.0) = 0.0;

#include "res://addons/impostor_kit/shaders/impostor.gdshaderinc"
#include "res://addons/tree_kit/shaders/tree_light.gdshaderinc"

// How much sky gets to a leaf; 0 on the wood. The leaves put it in the photos as if it was metal.
varying float leaf_sky;

void vertex() {
	IMPOSTOR_VERTEX
}

void fragment() {
	IMPOSTOR_FRAGMENT
	leaf_sky = seen.metallic;
	ALBEDO = tree_by_moon(seen.albedo, night);
	ROUGHNESS = seen.roughness;
	SPECULAR = 0.2 * (leaf_sky > 0.15 ? leaf_sky : 1.0);
	AO = seen.ao * (leaf_sky > 0.15 ? sky : 1.0);
	AO_LIGHT_AFFECT = 0.0;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	vec3 lit = vec3(max(facing, 0.0));
	if (leaf_sky > 0.15) {
		// In a photo each pixel is many leaves: about half of them have the light behind.
		vec3 through = tree_through(see_through, through_tint, night);
		lit = tree_leaf_light(facing, 0.5 - 0.5 * facing, -dot(VIEW, LIGHT), through, leaf_sky);
	}
	DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
