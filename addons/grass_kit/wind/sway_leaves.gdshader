shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

// Leaves, petals, maize and tufts that move in GrassKit's wind (grass_sway.gdshaderinc: bend,
// wobble, branches, flutter): cards cut out of a texture's alpha, both sides drawn (Godot lights the
// back of a card with its normal turned), the light wrapping around them. Optional: the texture repainted with two colours by its
// brightness (`recolor`), so a pack's plants sit in one palette. The vertex colour darkens the inner
// parts (`ao_strength`), each model gets its own shade from where it stands, and a passing gust can
// lighten them (`gust_lighten`), so the gusts read as bright bands rolling over the crowns. The
// colours are mixed and shaded in linear (grass_color.gdshaderinc), so they look the same in every
// renderer. No uniform per instance (Compatibility, WebGL 2).

#include "res://addons/grass_kit/field/grass_color.gdshaderinc"
#include "res://addons/grass_kit/wind/grass_sway.gdshaderinc"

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

void vertex() {
	v_shade = grasskit_sway_shade(MODEL_MATRIX);
	v_ao = COLOR.r;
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
	ALBEDO = grasskit_from_linear(color);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = roughness;
}
