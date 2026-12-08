// The body of hair_physical and hair_physical_soft: hair cards lit as real hair is, from what real hair
// is. Its colour comes from its melanin, as it does in real hair: how much (0 white, 1 black) and how
// red (the share of pheomelanin), with a dye on top and grey strands among the rest. Its light is
// Marschner's three lobes, as Karis 2016 (Physically Based Hair Shading in Unreal) makes them cheap: a
// white sheen off the surface moved toward the root by the cuticle's tilt (R), a coloured glow
// through the hair toward a light behind it (TT), and a second, coloured sheen from inside it (TRT);
// and a soft diffuse scattered through many hairs. Fewer numbers to tune than hair_cards: any colour
// of real hair is a melanin and a redness, and it looks right under any light.
#include "res://addons/hair_kit/shaders/hair_card_surface.gdshaderinc"

group_uniforms color;
// How much melanin: 0 white, 0.15 platinum, 0.3 blonde, 0.45 brown, 0.6 dark brown, 0.8 black.
uniform float melanin : hint_range(0.0, 1.0) = 0.45;
// How red: the share of pheomelanin (0 ash, 0.5 golden or chestnut, 1 ginger or auburn).
uniform float redness : hint_range(0.0, 1.0) = 0.15;
// A dye over the natural colour (white: none).
uniform vec4 dye : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// How much lighter the tips are than the roots (sun-bleached, or a fade): melanin taken off at the tip.
uniform float tip_lighten : hint_range(-0.5, 0.5) = 0.05;
// The share of strands with no melanin left (grey and white hairs among the rest).
uniform float grey : hint_range(0.0, 1.0) = 0.0;

group_uniforms shine;
// How rough a hair's surface is: low, tight bright sheens (wet, oiled, healthy); high, broad dull ones.
uniform float roughness : hint_range(0.15, 1.0) = 0.4;
// How far the cuticle's scales tilt (degrees): moves the sheens apart along the strand.
uniform float cuticle_tilt_deg : hint_range(-10.0, 0.0) = -2.0;
// How bright the sheens are, and the glow through the hair from a light behind it.
uniform float shine : hint_range(0.0, 4.0) = 1.0;
uniform float backlit : hint_range(0.0, 2.0) = 0.8;
group_uniforms;

varying vec3 hair_run;
varying vec3 hair_color;
varying float hair_dark;

void fragment() {
	vec3 along;
	float dark;
	vec4 s = hair_card_strands(UV, COLOR, TANGENT, BINORMAL, along, dark);
	float pigment = clamp(melanin - tip_lighten * smoothstep(0.0, 1.0, UV.y), 0.0, 1.0);
	pigment *= step(grey, s.g * 0.999 + 0.0005);
	vec3 color = hair_melanin_color(pigment, redness, dye.rgb);
	ALBEDO = color * hair_card_shade(s, COLOR) * dark;
	ALPHA = s.r;
#ifndef HAIR_SOFT
	ALPHA_SCISSOR_THRESHOLD = hair_cutoff(edge, FRAGCOORD.xy, TIME, cut);
#endif
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	hair_run = along;
	hair_color = color;
	hair_dark = dark;
}

void light() {
	vec3 lit = LIGHT_COLOR * ATTENUATION / PI;
	vec3 spec;
	float diffuse;
	hair_marschner(hair_run, LIGHT, VIEW, hair_color, roughness, radians(cuticle_tilt_deg), backlit, spec, diffuse);
	DIFFUSE_LIGHT += lit * diffuse;
	SPECULAR_LIGHT += lit * spec * shine * hair_dark;
}
