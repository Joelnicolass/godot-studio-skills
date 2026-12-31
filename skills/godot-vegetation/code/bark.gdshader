shader_type spatial;

// The wood of grow_tree.py: any bark that repeats, leaning with the leaves (tree_common.gdshaderinc).

#include "tree_common.gdshaderinc"
#include "tree_light.gdshaderinc"

uniform sampler2D bark_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D bark_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float relief : hint_range(0.0, 2.0) = 1.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
// 0 day, 1 night: the same as in the leaves.
uniform float night : hint_range(0.0, 1.0) = 0.0;

varying flat float away;

void vertex() {
	float now = TIME; // So that Godot knows that it moves, and TAA leaves no trail.
	away = distance(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, MODEL_MATRIX[3].xyz);
	float windy = 0.0;
	VERTEX = tree_lean(VERTEX, COLOR, MODEL_MATRIX, INSTANCE_CUSTOM, windy);
}

void fragment() {
	if (is_far_photo(away, FRAGCOORD.xy)) {
		discard;
	}
	vec3 color = texture(bark_color, UV).rgb * tint;
#ifndef IMPOSTOR_SHOT
	color = tree_by_moon(color, night);
#endif
	ALBEDO = color;
	NORMAL_MAP = texture(bark_normal, UV).xyz;
	NORMAL_MAP_DEPTH = relief;
	ROUGHNESS = roughness;
	SPECULAR = 0.2;
}
