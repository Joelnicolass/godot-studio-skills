// Leaf cards in the sun, for the firs' twigs and the wild grass patches: lit as a real plant (normal
// and roughness maps, a soft highlight, light through the needles from behind), moved by GrassKit's
// wind (grass_sway.gdshaderinc) and, with a crown fitted (Fit crown on top of the inspector), shaded
// as one volume (grass_crown.gdshaderinc). The kit's sway_leaves.gdshader is lit for a painted look
// (no normal map, no highlight), so the lab has its own; the wind and the crown are the kit's.
// Smaller mipmaps of a card's alpha lose its thin needles, so far crowns would thin out: the alpha is
// raised with the mipmap level read (`keep_far_needles`). Forward+ (the lab's renderer): colours are
// linear as they come.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://addons/grass_kit/wind/grass_sway.gdshaderinc"
#include "res://addons/grass_kit/wind/grass_crown.gdshaderinc"

group_uniforms surface;
// The cards' colour, cut by its alpha.
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Occlusion, roughness, metallic (the metallic is not read: leaves are not metal).
uniform sampler2D orm_texture : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float alpha_cut : hint_range(0.0, 1.0, 0.01) = 0.4;
// How much the alpha grows per mipmap level, so far crowns keep their needles.
uniform float keep_far_needles : hint_range(0.0, 1.0, 0.01) = 0.35;
uniform float normal_strength : hint_range(0.0, 2.0, 0.01) = 1.0;
// Multiplies the roughness map.
uniform float roughness_scale : hint_range(0.0, 2.0, 0.01) = 1.0;
uniform float specular : hint_range(0.0, 1.0, 0.01) = 0.35;
// How much each model's shade differs from its neighbours' (from where it stands).
uniform float shade_variation : hint_range(0.0, 0.5, 0.01) = 0.08;
// How far each model's tone turns warm (yellower) or cool (bluer) from its neighbours'.
uniform float tone_variation : hint_range(0.0, 0.5, 0.01) = 0.0;
// Passing gusts lighten the cards (the undersides turned to the light).
uniform float gust_lighten : hint_range(0.0, 1.0, 0.01) = 0.0;
group_uniforms light_through;
// Light through the cards from behind (the sun behind a crown).
uniform vec4 backlight_color : source_color = vec4(0.5, 0.6, 0.22, 1.0);
uniform float backlight : hint_range(0.0, 1.0, 0.01) = 0.5;
group_uniforms;

varying float v_shade;
varying float v_gust;
varying vec3 v_crown_ball;
varying vec3 v_crown_spot;

void vertex() {
	float now = TIME; // So that Godot knows that it moves (grass_wind.gdshaderinc).
	v_shade = grasskit_sway_shade(MODEL_MATRIX);
	// Where the card rests, before the wind: a crown that swayed would flicker.
	v_crown_ball = grasskit_crown_ball(VERTEX, MODEL_MATRIX);
	v_crown_spot = grasskit_crown_spot(VERTEX);
	float gust = 0.0;
	VERTEX = grasskit_sway(VERTEX, COLOR, MODEL_MATRIX, INSTANCE_CUSTOM, gust);
	v_gust = gust;
}

void fragment() {
	vec4 tex = texture(albedo_texture, UV);
	vec3 color = tex.rgb * tint.rgb;
	color *= 1.0 + (v_shade - 0.5) * 2.0 * shade_variation;
	float tone = fract(v_shade * 7.31) * 2.0 - 1.0;
	color *= 1.0 + vec3(0.6, 0.15, -0.8) * tone * tone_variation;
	color *= 1.0 + v_gust * gust_lighten;
	color *= grasskit_crown_tint(v_crown_spot);
	vec3 orm = texture(orm_texture, UV).rgb;
	ALBEDO = color;
	AO = orm.r;
	ROUGHNESS = clamp(orm.g * roughness_scale, 0.0, 1.0);
	SPECULAR = specular;
	NORMAL = grasskit_crown_normal(NORMAL, v_crown_ball, VIEW_MATRIX);
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	BACKLIGHT = backlight_color.rgb * backlight;
	float level = max(textureQueryLod(albedo_texture, UV).x, 0.0);
	ALPHA = clamp(tex.a * (1.0 + level * keep_far_needles), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
}
