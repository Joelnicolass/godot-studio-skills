// HairKit's toon hair, as anime and cel-shaded games draw it: a lit colour and a shade colour with a
// hard line between them, the "angel ring" (a bright band along the strands that rides round the head
// with the light, broken into strands), and a rim of light at the edge. For a solid hair mesh (leave
// `strands` empty) or for cards, their strands cut clean. hair_toon_outline is its outline, as the
// material's Next Pass.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

#include "res://addons/hair_kit/shaders/hair.gdshaderinc"

group_uniforms strands;
// The strands of a card (R cover, G strand): empty for a solid mesh.
uniform sampler2D strands : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
// Which way the strands run (a HairStrands flow): the ring follows them. None: down the card or mesh.
uniform sampler2D flow : hint_default_black, filter_linear_mipmap, repeat_disable;
// Where a card's strands are cut.
uniform float cut : hint_range(0.01, 0.99) = 0.5;

group_uniforms color;
// The lit side and the shaded side.
uniform vec4 lit_color : source_color = vec4(0.36, 0.22, 0.42, 1.0);
uniform vec4 shade_color : source_color = vec4(0.16, 0.09, 0.24, 1.0);
// Where the light turns to shade (-1 to 1, as the light's angle), and how soft the line is.
uniform float shade_at : hint_range(-1.0, 1.0) = 0.0;
uniform float softness : hint_range(0.0, 0.5) = 0.02;
// A darker tone down each strand (G of `strands`): 0 flat.
uniform float strand_shade : hint_range(0.0, 1.0) = 0.15;

group_uniforms ring;
// The angel ring: its colour, where it sits along the strands (toward the root when negative), how
// wide it is, and how much it breaks into strands.
uniform vec4 ring_color : source_color = vec4(0.85, 0.8, 0.95, 1.0);
uniform float ring_shift : hint_range(-0.5, 0.5) = 0.0;
uniform float ring_width : hint_range(0.0, 1.0) = 0.12;
uniform float ring_breakup : hint_range(0.0, 1.0) = 0.5;

group_uniforms rim;
// A rim of light at the edge, on the side the light comes from.
uniform vec4 rim_color : source_color = vec4(0.9, 0.85, 1.0, 1.0);
uniform float rim_width : hint_range(0.0, 1.0) = 0.25;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.5;
group_uniforms;

varying vec3 hair_run;
varying float hair_strand;

void fragment() {
	vec4 s = texture(strands, UV);
	ALBEDO = lit_color.rgb * (1.0 - strand_shade * (1.0 - s.g));
	ALPHA = s.r;
	ALPHA_SCISSOR_THRESHOLD = cut;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 across = TANGENT;
	vec3 down = BINORMAL;
	if (dot(down, down) < 1e-6) {
		// No tangents on the mesh: the strands run down the world, over the surface.
		vec3 world_down = (VIEW_MATRIX * vec4(0.0, -1.0, 0.0, 0.0)).xyz;
		down = world_down - NORMAL * dot(world_down, NORMAL);
		if (dot(down, down) < 1e-6) {
			down = cross(NORMAL, (VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
		}
		across = cross(down, NORMAL);
	}
	hair_run = hair_along(texture(flow, UV).rgb, normalize(across), normalize(down));
	// No strands (a solid mesh, all white): the middle strand, so the ring sits where ring_shift puts it.
	hair_strand = all(greaterThan(s.rgb, vec3(0.999))) ? 0.5 : s.g;
}

void light() {
	// A sun's shadow is a hard line too; an omni or spot light fades with its distance (its attenuation
	// is both, so its shadows stay soft).
	vec3 lit = LIGHT_COLOR / PI * (LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION);
	float n_dot_l = dot(NORMAL, LIGHT);
	float lighted = smoothstep(shade_at - softness - 1e-4, shade_at + softness + 1e-4, n_dot_l);
	lighted *= LIGHT_IS_DIRECTIONAL ? smoothstep(0.3, 0.7, ATTENUATION) : 1.0;
	vec3 shade_tint = shade_color.rgb / max(lit_color.rgb, vec3(1e-3));
	DIFFUSE_LIGHT += lit * mix(shade_tint, vec3(1.0), lighted);
	// The ring: a tight sheen along the strands, cut clean, a little off for each strand.
	vec3 half_way = normalize(LIGHT + VIEW);
	float shift = ring_shift + (hair_strand - 0.5) * ring_breakup * 0.4;
	float sheen = hair_sheen(hair_run, NORMAL, half_way, shift, 48.0);
	float ring = smoothstep(1.0 - ring_width - 0.02, 1.0 - ring_width + 0.02, sheen);
	SPECULAR_LIGHT += lit * ring_color.rgb * ring * lighted;
	float edge_on = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = smoothstep(1.0 - rim_width, 1.0 - rim_width + 0.05, edge_on) * clamp(n_dot_l + 0.5, 0.0, 1.0);
	SPECULAR_LIGHT += lit * rim_color.rgb * rim * rim_strength * lighted;
}
