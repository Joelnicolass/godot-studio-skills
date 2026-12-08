shader_type spatial;
// The doll's hair, drawn as games draw hair cards (Resident Evil 7 and on): each card's texture
// paints many strands, its alpha dithered (alpha hash: solid to the depth buffer and the shadows,
// no sorting) and smoothed by the frames that follow (FSR 2 or TAA). The light is Kajiya-Kay's, the
// usual one for hair: two sheens along the strands instead of round highlights, a white one and a
// tinted one shifted down the strand, each jittered per strand so the bands break up; a soft
// diffuse that wraps round; and light through the hair from behind it, so a backlit head of hair
// glows at its edges. The cards' "Col": R a random value per card, G how far out its layer is.
// The locks swing on their bones (HairSprings); on top, each card flutters a little on its own.
render_mode cull_disabled, depth_draw_opaque;

group_uniforms strands;
// R: how much strand covers the pixel; G: which strand (random); B: how far in front it is.
uniform sampler2D strands : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 root_color : source_color = vec4(0.012, 0.01, 0.009, 1.0);
uniform vec4 tip_color : source_color = vec4(0.05, 0.042, 0.035, 1.0);
// How much darker a strand may be than the next, and the ones behind darker still.
uniform float strand_shade : hint_range(0.0, 1.0) = 0.5;
// How dark the layers next to the scalp and the roots are (light hardly gets in).
uniform float occlusion : hint_range(0.0, 1.0) = 0.6;
// More than 1: fuller hair (the far, blurred strands keep their cover).
uniform float density : hint_range(0.5, 3.0) = 1.5;
// Higher: the dither keeps finer strands, and grains more.
uniform float hash_scale : hint_range(0.5, 4.0) = 1.0;

// Each card's own flutter, more toward its tip: how far (m) and how fast.
uniform float flutter_m : hint_range(0.0, 0.02, 0.0005) = 0.004;
uniform float flutter_hz : hint_range(0.0, 4.0, 0.05) = 0.6;

group_uniforms sheen;
// The white sheen: its colour, how far up the strand it slides, how tight it is.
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
// Light through the hair from behind it, toward the eye: how bright, its colour, and how close to
// straight behind the hair the light must be.
uniform float backlight_glow : hint_range(0.0, 16.0) = 1.5;
uniform vec4 backlight_color : source_color = vec4(0.75, 0.6, 0.45, 1.0);
uniform float backlight_tightness : hint_range(1.0, 32.0) = 8.0;
group_uniforms;

varying vec3 hair_along;
varying float hair_strand;
varying float hair_dark;

void vertex() {
	float wave = TIME * flutter_hz * TAU + COLOR.r * TAU - UV.y * 4.0;
	VERTEX += (NORMAL * sin(wave) + TANGENT * 0.5 * sin(wave * 1.3 + 1.7)) * flutter_m * UV.y * UV.y;
}

void fragment() {
	vec4 s = texture(strands, UV);
	float along = UV.y;
	hair_dark = mix(1.0 - occlusion, 1.0, COLOR.g) * mix(1.0 - 0.5 * occlusion, 1.0, smoothstep(0.0, 0.3, along));
	vec3 base = mix(root_color.rgb, tip_color.rgb, smoothstep(0.0, 1.0, along));
	base *= 1.0 - strand_shade * (0.6 * (1.0 - s.g) + 0.4 * (1.0 - s.b));
	ALBEDO = base * mix(0.85, 1.15, COLOR.r) * hair_dark;
	ALPHA = clamp(s.r * density, 0.0, 1.0);
	ALPHA_HASH_SCALE = hash_scale;
	// Both faces of a card are lit from outside the head: Godot turns a back face's normal round.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	hair_along = normalize(BINORMAL);
	hair_strand = s.g;
}

float strand_sheen(vec3 along, vec3 half_way, float sharpness) {
	float cos_th = dot(along, half_way);
	float sin_th = sqrt(max(1.0 - cos_th * cos_th, 0.0));
	return smoothstep(-1.0, 0.0, cos_th) * pow(sin_th, sharpness);
}

void light() {
	vec3 lit = LIGHT_COLOR * ATTENUATION;
	float n_dot_l = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += lit * clamp((n_dot_l + wrap) / ((1.0 + wrap) * (1.0 + wrap)), 0.0, 1.0) / PI;
	vec3 half_way = normalize(LIGHT + VIEW);
	float jitter = (hair_strand - 0.5) * shift_jitter;
	vec3 t1 = normalize(hair_along + NORMAL * (primary_shift + jitter));
	vec3 t2 = normalize(hair_along + NORMAL * (secondary_shift + jitter));
	float facing = smoothstep(-0.2, 0.3, n_dot_l);
	float sparkle = smoothstep(0.2, 0.8, hair_strand);
	vec3 sheen = primary_sheen.rgb * strand_sheen(t1, half_way, primary_sharpness);
	sheen += secondary_sheen.rgb * sparkle * strand_sheen(t2, half_way, secondary_sharpness);
	SPECULAR_LIGHT += lit * sheen * facing * hair_dark;
	float behind = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), backlight_tightness);
	SPECULAR_LIGHT += lit * backlight_color.rgb * backlight_glow * behind * hair_dark / PI;
}
