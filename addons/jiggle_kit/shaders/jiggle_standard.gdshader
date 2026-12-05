shader_type spatial;

// JiggleKit's ready material: color, texture, roughness, metallic and a normal map, bent by a
// Jiggle3D. For your own look, include jiggle.gdshaderinc in your shader instead (or convert a
// StandardMaterial3D to a ShaderMaterial in the editor and add the include and the one call).
// For thin cloth seen from both sides, copy this file and add render_mode cull_disabled.

#include "res://addons/jiggle_kit/shaders/jiggle.gdshaderinc"

group_uniforms look;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float roughness : hint_range(0.0, 1.0, 0.01) = 0.8;
uniform float metallic : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_strength : hint_range(0.0, 4.0, 0.01) = 1.0;
uniform vec2 uv_scale = vec2(1.0);
group_uniforms;

void vertex() {
	jiggle_bend(VERTEX, NORMAL, TANGENT, BINORMAL);
	UV *= uv_scale;
}

void fragment() {
	ALBEDO = albedo_color.rgb * texture(albedo_texture, UV).rgb;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
}
