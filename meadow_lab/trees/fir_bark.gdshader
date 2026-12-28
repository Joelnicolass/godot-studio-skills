// Bark, trunks and dead branches of the firs: PBR (albedo, normal, ORM) moved by GrassKit's wind
// (grass_sway.gdshaderinc) with the same GrassSway as the tree's twigs, so the whole tree bends as
// one. Branch sway and flutter stay at 0, like the kit's sway_solid.gdshader. Forward+.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://addons/grass_kit/wind/grass_sway.gdshaderinc"

group_uniforms surface;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Occlusion, roughness, metallic (the metallic is not read).
uniform sampler2D orm_texture : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float normal_strength : hint_range(0.0, 2.0, 0.01) = 1.0;
uniform float roughness_scale : hint_range(0.0, 2.0, 0.01) = 1.0;
uniform float specular : hint_range(0.0, 1.0, 0.01) = 0.3;
uniform float shade_variation : hint_range(0.0, 0.5, 0.01) = 0.06;
// How far each model's tone turns warm or cool from its neighbours'.
uniform float tone_variation : hint_range(0.0, 0.5, 0.01) = 0.0;
group_uniforms;

varying float v_shade;

void vertex() {
	float now = TIME; // So that Godot knows that it moves (grass_wind.gdshaderinc).
	v_shade = grasskit_sway_shade(MODEL_MATRIX);
	float gust = 0.0;
	VERTEX = grasskit_sway(VERTEX, COLOR, MODEL_MATRIX, INSTANCE_CUSTOM, gust);
}

void fragment() {
	vec3 orm = texture(orm_texture, UV).rgb;
	float tone = fract(v_shade * 7.31) * 2.0 - 1.0;
	ALBEDO = texture(albedo_texture, UV).rgb * tint.rgb * (1.0 + (v_shade - 0.5) * 2.0 * shade_variation)
			* (1.0 + vec3(0.3, 0.1, -0.4) * tone * tone_variation);
	AO = orm.r;
	ROUGHNESS = clamp(orm.g * roughness_scale, 0.0, 1.0);
	SPECULAR = specular;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
}
