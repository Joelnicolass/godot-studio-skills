shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_disabled;

// Bark, stems, fences and rocks that move (or stand still) in GrassKit's wind with the leaves
// (grass_sway.gdshaderinc: bend and wobble): opaque, the texture tinted, the light wrapping around
// the shape, the vertex colour as baked occlusion (`ao_strength`), each model its own shade, and
// optional moss on the faces that look up. A tree's bark and its leaves get the same bend and
// wobble from its GrassSway, so they never come apart. The colours are shaded and mixed in linear
// (grass_color.gdshaderinc), so they look the same in every renderer. No uniform per instance
// (Compatibility, WebGL 2).

#include "res://addons/grass_kit/field/grass_color.gdshaderinc"
#include "res://addons/grass_kit/wind/grass_sway.gdshaderinc"

group_uniforms surface;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
// Multiplies the texture.
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.95;
// How much the vertex colour (a pack's baked occlusion) darkens the model.
uniform float ao_strength : hint_range(0.0, 1.0) = 0.5;
// How much each model's shade varies from the others of its kind (lighter or darker).
uniform float shade_variation : hint_range(0.0, 0.5) = 0.08;
group_uniforms moss;
// Moss on the faces that look up.
uniform vec4 moss_color : source_color = vec4(0.5, 0.64, 0.3, 1.0);
uniform float moss_amount : hint_range(0.0, 1.0) = 0.0;
group_uniforms;

varying float v_shade;
varying float v_ao;
varying vec3 v_up;

void vertex() {
	float now = TIME; // So that Godot knows that it moves (grass_wind.gdshaderinc).
	v_shade = grasskit_sway_shade(MODEL_MATRIX);
	v_ao = COLOR.r;
	float gust = 0.0;
	VERTEX = grasskit_sway(VERTEX, COLOR, MODEL_MATRIX, INSTANCE_CUSTOM, gust);
	v_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 color = grasskit_to_linear(texture(albedo_texture, UV).rgb) * grasskit_to_linear(tint.rgb);
	color *= 1.0 + (v_shade - 0.5) * 2.0 * shade_variation;
	color *= mix(1.0, v_ao, ao_strength);
	color = mix(color, grasskit_to_linear(moss_color.rgb), smoothstep(0.55, 0.95, v_up.y) * moss_amount);
	ALBEDO = grasskit_from_linear(color);
	ROUGHNESS = roughness;
}
