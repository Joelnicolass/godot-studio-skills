// What every HairKit card shader shares: the strands atlas and its flow, how full the hair is and how
// it keeps its cover far away, the edge of the strands, the shade of each strand and of the layers
// next to the scalp, and each card's own flutter. A card's mesh: UVs over its cell of the atlas, v
// from its root (0) to its tip (1); tangents across it; vertex colours R a random value per card and
// G how far out its layer is (0 next to the scalp, 1 on top; white when the mesh has none).
// Define HAIR_SOFT before including it for a soft edge blended over what is behind (fringes, lashes)
// instead of the dithered or cut edge.
#include "res://addons/hair_kit/shaders/hair.gdshaderinc"

group_uniforms strands;
// R: how much strand covers the pixel; G: which strand (random); B: how far in front it is. A
// HairStrands atlas, or one painted by hand.
uniform sampler2D strands : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
// Which way the strands run (HairStrands bakes it beside its atlas): the sheen follows their waves and
// curls. None: straight down the card.
uniform sampler2D flow : hint_default_black, filter_linear_mipmap, repeat_disable;
// More than 1: fuller hair (the strands' soft edges count as cover).
uniform float density : hint_range(0.5, 3.0) = 1.5;
// How much cover the strands keep for each smaller mipmap they are read from far away: thin hair
// thins out at a distance without it.
uniform float keep_far : hint_range(0.0, 1.0) = 0.25;
// How much darker a strand may be than the next, and the ones behind darker still.
uniform float strand_shade : hint_range(0.0, 1.0) = 0.5;
// How dark the layers next to the scalp and the roots are (light hardly gets in).
uniform float occlusion : hint_range(0.0, 1.0) = 0.6;
// How far down the card the strands start, each its own way (a share of the card): where the roots
// show (a hairline, hair slicked back to a tie), a card's root end looks like strands beginning, not
// a straight edge. 0 for brows and lashes, which start at the card's root.
uniform float root_fade : hint_range(0.0, 0.3) = 0.08;
#ifndef HAIR_SOFT
// The strands' edge, with no sorting, in every renderer. Dither Still: a fine grain that stays put
// (the default; it never flickers). Dither Moving: a grain that moves each frame, which TAA or FSR 2
// blend into soft hair (pick it with either on; it flickers without them). Cut: a clean edge at
// `cut`, for a toon or pixel look.
uniform int edge : hint_enum("Dither Moving", "Dither Still", "Cut") = 1;
uniform float cut : hint_range(0.01, 0.99) = 0.5;
#endif

group_uniforms flutter;
// Each card's own flutter, more toward its tip: how far (m) and how fast.
uniform float flutter_m : hint_range(0.0, 0.02, 0.0005) = 0.004;
uniform float flutter_hz : hint_range(0.0, 4.0, 0.05) = 0.6;
group_uniforms;

void vertex() {
	VERTEX += hair_flutter(NORMAL, TANGENT, TIME, flutter_hz, COLOR.r, UV.y, flutter_m);
}

// The strands at `uv` (R its cover, kept far away and made fuller; G which strand; B how far in
// front), which way they run there (`along`), and how dark the card is there (`dark`: its layer, its
// root).
vec4 hair_card_strands(vec2 uv, vec4 card, vec3 tangent, vec3 binormal, out vec3 along, out float dark) {
	vec4 s = texture(strands, uv);
	along = hair_along(texture(flow, uv).rgb, normalize(tangent), normalize(binormal));
	dark = mix(1.0 - occlusion, 1.0, card.g) * mix(1.0 - 0.5 * occlusion, 1.0, smoothstep(0.0, 0.3, uv.y));
	vec2 size = vec2(textureSize(strands, 0));
	s.r = clamp(hair_keep_cover(s.r, uv, size, keep_far) * density, 0.0, 1.0);
	if (root_fade > 0.0) {
		float start = fract(s.g * 7.31) * root_fade;
		s.r *= smoothstep(start, start + 0.4 * root_fade, uv.y);
	}
	return s;
}

// How much a strand's own shade darkens it: the strand (G) and how far back it is (B), each card a
// little lighter or darker (its random value).
float hair_card_shade(vec4 s, vec4 card) {
	return (1.0 - strand_shade * (0.6 * (1.0 - s.g) + 0.4 * (1.0 - s.b))) * mix(0.85, 1.15, card.r);
}
