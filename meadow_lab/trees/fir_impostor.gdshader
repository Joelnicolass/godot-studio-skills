// A fir seen from afar (MeadowTrees beyond `impostor_from_m`): one card turned round the trunk to face
// the camera, and in the sun's shadow to face the sun, showing the nearest of the views baked round
// the tree (TreeImpostor, tools/bake_impostors.gd), lit through their normals: it takes the sun, the
// sky and the shadows as the tree does. It bends with GrassKit's wind like the tree's trunk
// (grass_sway.gdshaderinc: the bend, no branch sway or flutter), and MeadowTrees copies the sway, the
// light through the needles and the cut from the tree's own leaves. Forward+.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://addons/grass_kit/wind/grass_sway.gdshaderinc"

group_uniforms card;
uniform sampler2D albedo_atlas : source_color, filter_linear_mipmap, repeat_disable, hint_default_white;
// The views' normals in the view each was baked from (x right, y up, z toward the camera), 0.5 + 0.5 * n.
uniform sampler2D normal_atlas : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform int frames = 8;
group_uniforms surface;
uniform float alpha_cut : hint_range(0.0, 1.0, 0.01) = 0.45;
// How much the alpha grows per mipmap level, so far cards keep their needles.
uniform float keep_far_needles : hint_range(0.0, 1.0, 0.01) = 0.35;
uniform float roughness : hint_range(0.0, 1.0, 0.01) = 0.85;
uniform float specular : hint_range(0.0, 1.0, 0.01) = 0.35;
// How much each tree's shade differs from its neighbours' (from where it stands).
uniform float shade_variation : hint_range(0.0, 0.5, 0.01) = 0.08;
// How much each tree's tone leans yellow or blue (from where it stands).
uniform float tone_variation : hint_range(0.0, 0.5, 0.01) = 0.0;
group_uniforms light_through;
uniform vec4 backlight_color : source_color = vec4(0.5, 0.6, 0.22, 1.0);
uniform float backlight : hint_range(0.0, 1.0, 0.01) = 0.5;
group_uniforms;

// The baked view's right and the way it faced, in the tree's own space.
varying vec3 v_right;
varying vec3 v_facing;
varying float v_shade;

void vertex() {
	// The way to the viewer in the tree's own space: the view's axis, the same for the whole card,
	// so its four corners pick the same view. In the sun's shadow the viewer is the sun.
	vec3 toward = (inverse(MODEL_MATRIX) * vec4(INV_VIEW_MATRIX[2].xyz, 0.0)).xyz;
	float angle = atan(toward.x, toward.z);
	float step = TAU / float(frames);
	float view = mod(round(angle / step), float(frames));
	float baked = view * step;
	v_right = vec3(cos(baked), 0.0, -sin(baked));
	v_facing = vec3(sin(baked), 0.0, cos(baked));
	// The card (a QuadMesh as big as the TreeImpostor's card) turned to face the viewer exactly.
	vec3 card = vec3(cos(angle), 0.0, -sin(angle)) * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	UV = vec2((view + UV.x) / float(frames), UV.y);
	v_shade = grasskit_sway_shade(MODEL_MATRIX);
	float gust = 0.0;
	VERTEX = grasskit_sway(card, COLOR, MODEL_MATRIX, INSTANCE_CUSTOM, gust);
}

void fragment() {
	vec4 tex = texture(albedo_atlas, UV);
	vec3 baked = texture(normal_atlas, UV).rgb * 2.0 - 1.0;
	vec3 normal = v_right * baked.x + vec3(0.0, baked.y, 0.0) + v_facing * baked.z;
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(normal, 0.0))).xyz);
	vec3 color = tex.rgb * (1.0 + (v_shade - 0.5) * 2.0 * shade_variation);
	float tone = fract(v_shade * 7.31) * 2.0 - 1.0;
	ALBEDO = color * (1.0 + vec3(0.6, 0.15, -0.8) * tone * tone_variation);
	ROUGHNESS = roughness;
	SPECULAR = specular;
	BACKLIGHT = backlight_color.rgb * backlight;
	float level = max(textureQueryLod(albedo_atlas, UV).x, 0.0);
	ALPHA = clamp(tex.a * (1.0 + level * keep_far_needles), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
}
