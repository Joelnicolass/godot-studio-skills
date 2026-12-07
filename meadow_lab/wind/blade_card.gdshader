// Blown grass blades for GrassKit's wind particles: each card shows one of the photographed blades
// of blades_albedo.webp, picked by the particle's random phase (its CUSTOM.x from wind_drift), lit
// by the sun from both sides. The particle's alpha (its fade in and out, and how much a gust shows
// it) dithers it away, which the renderer's TAA smooths.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// The blades, side by side across the texture, each one upright.
uniform sampler2D blades : source_color, filter_linear_mipmap, hint_default_white;
uniform int blade_count = 7;
uniform float alpha_cut : hint_range(0.0, 1.0, 0.01) = 0.5;
uniform vec4 backlight_color : source_color = vec4(0.55, 0.6, 0.25, 1.0);
uniform float roughness : hint_range(0.0, 1.0, 0.01) = 0.6;

varying float v_pick;

void vertex() {
	v_pick = floor(INSTANCE_CUSTOM.x * float(blade_count) * 0.999);
}

void fragment() {
	// The card's length (its x) runs along the blade, its width across it.
	vec2 uv = vec2((v_pick + UV.y) / float(blade_count), UV.x);
	vec4 tex = texture(blades, uv);
	float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (tex.a < alpha_cut || COLOR.a < dither) {
		discard;
	}
	ALBEDO = tex.rgb * COLOR.rgb;
	ROUGHNESS = roughness;
	BACKLIGHT = backlight_color.rgb * 0.6;
}
