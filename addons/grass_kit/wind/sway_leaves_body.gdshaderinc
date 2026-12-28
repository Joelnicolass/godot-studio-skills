// The body of GrassKit's leaf shaders: sway_leaves.gdshader, and sway_leaves_backlit.gdshader, which
// defines LEAF_LIGHT to light the leaves with grass_leaf_light.gdshaderinc instead of Godot's own
// diffuse light. See them for what it does.

#include "res://addons/grass_kit/field/grass_color.gdshaderinc"
#include "res://addons/grass_kit/wind/grass_sway.gdshaderinc"
#include "res://addons/grass_kit/wind/grass_crown.gdshaderinc"
#ifdef LEAF_LIGHT
#include "res://addons/grass_kit/wind/grass_leaf_light.gdshaderinc"
#endif

group_uniforms leaves;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
// Multiplies the texture's colour (its alpha does not cut).
uniform vec4 tint : source_color = vec4(1.0);
// Where the texture's alpha cuts the card.
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.5;
// 0 keeps the texture's colours; 1 paints it all with light_color and dark_color by brightness.
uniform float recolor : hint_range(0.0, 1.0) = 0.0;
uniform vec4 light_color : source_color = vec4(0.5, 0.72, 0.36, 1.0);
uniform vec4 dark_color : source_color = vec4(0.14, 0.34, 0.2, 1.0);
group_uniforms surface;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
// How much the vertex colour (a pack's baked occlusion) darkens the model.
uniform float ao_strength : hint_range(0.0, 1.0) = 0.5;
// How much each model's shade varies from the others of its kind (lighter or darker).
uniform float shade_variation : hint_range(0.0, 0.5) = 0.12;
// How much a passing gust lightens the leaves, more at the top.
uniform float gust_lighten : hint_range(0.0, 1.0, 0.01) = 0.0;
group_uniforms;

varying float v_shade;
varying float v_ao;
varying float v_gust;
varying vec3 v_crown_ball;
varying vec3 v_crown_spot;
#ifdef LEAF_LIGHT
varying vec3 v_leaf_face;
#endif

void vertex() {
	float now = TIME; // So that Godot knows that it moves (grass_wind.gdshaderinc).
	v_shade = grasskit_sway_shade(MODEL_MATRIX);
	v_ao = COLOR.r;
	// Where the leaf rests, before the wind: a crown that swayed would flicker.
	v_crown_ball = grasskit_crown_ball(VERTEX, MODEL_MATRIX);
	v_crown_spot = grasskit_crown_spot(VERTEX);
	float gust = 0.0;
	VERTEX = grasskit_sway(VERTEX, COLOR, MODEL_MATRIX, INSTANCE_CUSTOM, gust);
	v_gust = gust;
}

void fragment() {
	vec4 tex = texture(albedo_texture, UV);
	vec3 base = grasskit_to_linear(tex.rgb) * grasskit_to_linear(tint.rgb);
	float brightness = dot(base, vec3(0.3, 0.59, 0.11));
	vec3 dark = grasskit_to_linear(dark_color.rgb);
	vec3 palette = mix(dark, grasskit_to_linear(light_color.rgb), smoothstep(0.1, 0.75, brightness));
	vec3 color = mix(base, palette, recolor);
	color *= 1.0 + (v_shade - 0.5) * 2.0 * shade_variation;
	color *= mix(1.0, v_ao, ao_strength);
	color *= 1.0 + v_gust * gust_lighten;
	color *= grasskit_crown_tint(v_crown_spot) * grasskit_crown_shade(v_ao);
	ALBEDO = grasskit_from_linear(color);
	NORMAL = grasskit_crown_normal(NORMAL, v_crown_ball, VIEW_MATRIX);
	NORMAL = grasskit_crown_sides(NORMAL, FRONT_FACING, VERTEX);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = roughness;
	// Many normals of a baked crown look away from the camera, where the sky's reflection is a haze. In
	// Mobile only LEAF_LIGHT takes it away: there, just writing Godot's own 0.5 moves a few pixels of a
	// crown that is not baked.
#ifdef LEAF_LIGHT
	SPECULAR = 0.0;
#else
#if CURRENT_RENDERER != RENDERER_MOBILE
	SPECULAR = crown_baked ? 0.0 : 0.5;
#endif
#endif
#ifdef LEAF_LIGHT
	v_leaf_face = grasskit_leaf_face(VERTEX, VIEW);
	AO = grasskit_leaf_sky(NORMAL, v_leaf_face, VIEW_MATRIX);
#endif
}

#ifdef LEAF_LIGHT
void light() {
	DIFFUSE_LIGHT += grasskit_leaf_light(NORMAL, v_leaf_face, LIGHT, VIEW) * ATTENUATION * LIGHT_COLOR / PI;
}
#endif
