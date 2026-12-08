// The body of hair_cards and hair_cards_soft: hair as games draw hair cards, lit as Kajiya-Kay, the
// usual light for hair. Two sheens along the strands instead of round highlights, a white one and a
// tinted one shifted down the strand, each strand's a little off the next so the bands break up; a
// soft diffuse that wraps round; light through the hair from behind it, so a backlit head of hair
// glows at its edges. Colour from the root to the tip, each strand and the layers next to the scalp
// darker.
#include "res://addons/hair_kit/shaders/hair_card_surface.gdshaderinc"

group_uniforms color;
uniform vec4 root_color : source_color = vec4(0.012, 0.01, 0.009, 1.0);
uniform vec4 tip_color : source_color = vec4(0.05, 0.042, 0.035, 1.0);

group_uniforms sheen;
// The white sheen: its colour, how far along the strand it slides (toward the root when negative),
// how tight it is.
uniform vec4 primary_sheen : source_color = vec4(0.45, 0.44, 0.42, 1.0);
uniform float primary_shift : hint_range(-0.5, 0.5) = -0.05;
uniform float primary_sharpness : hint_range(8.0, 512.0) = 200.0;
// The tinted one, broader and broken up strand by strand.
uniform vec4 secondary_sheen : source_color = vec4(0.3, 0.24, 0.19, 1.0);
uniform float secondary_shift : hint_range(-0.5, 0.5) = 0.12;
uniform float secondary_sharpness : hint_range(8.0, 512.0) = 40.0;
// How far each strand's sheen strays from the next.
uniform float shift_jitter : hint_range(0.0, 0.5) = 0.15;

group_uniforms through;
// How far the light wraps round the hair (0: none).
uniform float wrap : hint_range(0.0, 1.0) = 0.5;
// Light through the hair from behind it, toward the eye: how bright, its colour (the hair's own,
// lighter: dark and dim for black hair, which lets little through), and how close to straight behind
// the hair the light must be.
uniform float backlight_glow : hint_range(0.0, 16.0) = 1.5;
uniform vec4 backlight_color : source_color = vec4(0.75, 0.6, 0.45, 1.0);
uniform float backlight_tightness : hint_range(1.0, 32.0) = 8.0;
group_uniforms;

varying vec3 hair_run;
varying float hair_strand;
varying float hair_dark;

void fragment() {
	vec3 along;
	float dark;
	vec4 s = hair_card_strands(UV, COLOR, TANGENT, BINORMAL, along, dark);
	vec3 base = mix(root_color.rgb, tip_color.rgb, smoothstep(0.0, 1.0, UV.y));
	ALBEDO = base * hair_card_shade(s, COLOR) * dark;
	ALPHA = s.r;
#ifndef HAIR_SOFT
	ALPHA_SCISSOR_THRESHOLD = hair_cutoff(edge, FRAGCOORD.xy, TIME, cut);
#endif
	// Both faces of a card are lit from outside the head: Godot turns a back face's normal round.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	hair_run = along;
	hair_strand = s.g;
	hair_dark = dark;
}

void light() {
	vec3 lit = LIGHT_COLOR * ATTENUATION;
	float n_dot_l = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += lit * hair_wrap(n_dot_l, wrap) / PI;
	vec3 half_way = normalize(LIGHT + VIEW);
	float jitter = (hair_strand - 0.5) * shift_jitter;
	float facing = smoothstep(-0.2, 0.3, n_dot_l);
	float sparkle = smoothstep(0.2, 0.8, hair_strand);
	vec3 sheen = primary_sheen.rgb * hair_sheen(hair_run, NORMAL, half_way, primary_shift + jitter, primary_sharpness);
	sheen += secondary_sheen.rgb * sparkle
			* hair_sheen(hair_run, NORMAL, half_way, secondary_shift + jitter, secondary_sharpness);
	SPECULAR_LIGHT += lit * sheen * facing * hair_dark;
	float behind = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), backlight_tightness);
	SPECULAR_LIGHT += lit * backlight_color.rgb * backlight_glow * behind * hair_dark / PI;
}
