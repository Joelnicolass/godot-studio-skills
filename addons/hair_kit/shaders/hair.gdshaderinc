// HairKit's shared functions, for the kit's hair shaders and for a game's own: include it in a spatial
// shader and call what you need.
//   #include "res://addons/hair_kit/shaders/hair.gdshaderinc"
// - hair_cutoff(): an edge test that needs no sorting (a dither, steady or moving for TAA and FSR 2, or
//   a hard cut), in every renderer and on the web: set ALPHA_SCISSOR_THRESHOLD to it.
// - hair_keep_cover(): keeps thin strands from fading out at a distance (their cover averages away in
//   the texture's smaller mipmaps).
// - hair_along(): which way a strand runs, from a flow texture (HairStrands bakes one) or down the card.
// - hair_sheen(): Kajiya-Kay's sheen along a strand, shifted along the normal (two of them, Scheuermann).
// - hair_marschner(): the three lobes of light off and through a hair (Marschner, as Karis 2016 makes
//   it cheap): R off its surface, TT through it, TRT back out of it.
// - hair_melanin_color(): a hair's colour from its melanin and how red it is, as real hair gets its own.
// - hair_flutter(): a card's own flutter, more toward its tip.

// A random value in [0, 1) for each point p (Dave Hoskins' hash12).
float hair_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// The ALPHA_SCISSOR_THRESHOLD for this pixel. edge 0: a dither that moves every frame, which TAA or
// FSR 2 turns into soft translucency; 1: a dither that stays, for renderers with no TAA (grainy, no
// flicker); 2: a hard cut at `cut`.
float hair_cutoff(int edge, vec2 frag_coord, float time, float cut) {
	if (edge == 2) {
		return cut;
	}
	vec2 at = floor(frag_coord);
	if (edge == 0) {
		at += vec2(floor(fract(time * 7.13) * 61.0), floor(fract(time * 3.71) * 47.0));
	}
	return clamp(hair_hash(at), 0.02, 0.98);
}

// How many mipmap levels down `uv` reads a texture of `size` texels here (0 close up).
float hair_mip_level(vec2 uv, vec2 size) {
	vec2 dx = dFdx(uv * size);
	vec2 dy = dFdy(uv * size);
	return max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
}

// `cover` raised for the smaller mipmaps it was read from, `keep` of itself for each level down (Ben
// Golus' alpha-tested mip scaling): thin strands stay as thick far away.
float hair_keep_cover(float cover, vec2 uv, vec2 size, float keep) {
	return cover * (1.0 + hair_mip_level(uv, size) * keep);
}

// The way along the strand, in the space of `tangent` and `binormal` (Godot's TANGENT runs across a
// card, BINORMAL down it): `flow` is a texel of a flow texture (R across, G down, 0.5 none; B how much
// strand it knows of), black for none.
vec3 hair_along(vec3 flow, vec3 tangent, vec3 binormal) {
	vec2 run = flow.rg * 2.0 - 1.0;
	float known = clamp(flow.b * 4.0, 0.0, 1.0) * step(0.05, length(run));
	vec3 bent = tangent * run.x + binormal * run.y;
	return normalize(mix(binormal, bent, known) + binormal * 1e-4);
}

// Kajiya-Kay's sheen for a strand running `along`, its band moved along the strand by `shift` (toward
// the root when negative), as bright as it is tight (`sharpness`).
float hair_sheen(vec3 along, vec3 normal, vec3 half_way, float shift, float sharpness) {
	vec3 t = normalize(along + normal * shift);
	float cos_th = dot(t, half_way);
	float sin_th = sqrt(max(1.0 - cos_th * cos_th, 0.0));
	return smoothstep(-1.0, 0.0, cos_th) * pow(sin_th, sharpness);
}

// Light that wraps round a hair (0: none, as a flat surface; 1: half round).
float hair_wrap(float n_dot_l, float wrap) {
	return clamp((n_dot_l + wrap) / ((1.0 + wrap) * (1.0 + wrap)), 0.0, 1.0);
}

// The colour a head of hair shows from its melanin, 0 white to 1 black, and how red it is (the share
// of pheomelanin): how much eumelanin and pheomelanin absorb (d'Eon et al. 2011), turned into the
// colour a head of such hair shows as Chiang et al. 2016 measure it (for a roughness near 0.3). The
// melanin is spread so that 0.15 is platinum, 0.3 blonde, 0.45 brown, 0.6 dark brown and 0.8 black.
// Then `dye` tints it.
vec3 hair_melanin_color(float melanin, float redness, vec3 dye) {
	float amount = 0.02 * (exp(6.0 * clamp(melanin, 0.0, 1.0)) - 1.0);
	vec3 eumelanin = vec3(0.419, 0.697, 1.37);
	vec3 pheomelanin = vec3(0.187, 0.4, 1.05);
	vec3 absorption = amount * mix(eumelanin, pheomelanin, clamp(redness, 0.0, 1.0));
	return exp(-5.9 * sqrt(absorption)) * dye;
}

// The light a hair running `along` sends to the eye from a light: specular `spec` (R off its surface,
// TT through it toward the light behind it, TRT back out of it) and its scattered diffuse `diffuse`.
// `color` from hair_melanin_color(); `roughness` how wide its lobes are along the strand; `tilt` its
// cuticle's tilt (radians, about -0.035); `backlit` how much light gets through it from behind (TT,
// and R toward a light behind it). As Karis 2016 (Physically Based Hair Shading in Unreal), with its
// constants.
float hair_lobe(float width, float angle) {
	return exp(-0.5 * angle * angle / (width * width)) / (2.5066283 * width);
}

float hair_fresnel(float cos_theta) {
	float f0 = 0.04652;
	return f0 + (1.0 - f0) * pow(1.0 - clamp(cos_theta, 0.0, 1.0), 5.0);
}

void hair_marschner(vec3 along, vec3 light, vec3 view, vec3 color, float roughness, float tilt, float backlit,
		out vec3 spec, out float diffuse) {
	float sin_l = clamp(dot(along, light), -1.0, 1.0);
	float sin_v = clamp(dot(along, view), -1.0, 1.0);
	float cos_d = cos(0.5 * abs(asin(sin_v) - asin(sin_l)));
	vec3 lp = light - sin_l * along;
	vec3 vp = view - sin_v * along;
	float cos_phi = dot(lp, vp) * inversesqrt(dot(lp, lp) * dot(vp, vp) + 1e-4);
	float cos_half_phi = sqrt(clamp(0.5 + 0.5 * cos_phi, 0.0, 1.0));
	float v_dot_l = dot(view, light);
	float beta = roughness * roughness;
	// R: off the surface, a white sheen moved toward the root by the cuticle's tilt.
	float sa = sin(2.0 * tilt);
	float ca = cos(2.0 * tilt);
	float shift_r = 2.0 * sa * (ca * cos_half_phi * sqrt(1.0 - sin_v * sin_v) + sa * sin_v);
	float m = hair_lobe(beta * 1.4142 * max(cos_half_phi, 0.05), sin_l + sin_v - shift_r);
	float r = m * 0.25 * cos_half_phi * hair_fresnel(sqrt(clamp(0.5 + 0.5 * v_dot_l, 0.0, 1.0)));
	spec = vec3(r * mix(1.0, backlit, clamp(-v_dot_l, 0.0, 1.0)));
	// TT: through the hair, toward a light behind it, coloured by the hair.
	float n_prime = 1.19 / cos_d + 0.36 * cos_d;
	float a = 1.0 / n_prime;
	float h = cos_half_phi * (1.0 + a * (0.6 - 0.8 * cos_phi));
	float f = hair_fresnel(cos_d * sqrt(clamp(1.0 - h * h, 0.0, 1.0)));
	vec3 through = pow(max(color, vec3(1e-4)), vec3(0.5 * sqrt(max(1.0 - h * h * a * a, 0.0)) / cos_d));
	m = hair_lobe(beta * 0.5, sin_l + sin_v + tilt);
	spec += m * exp(-3.65 * cos_phi - 3.98) * (1.0 - f) * (1.0 - f) * through * backlit;
	// TRT: in, back off its far side and out again: a second, coloured sheen.
	f = hair_fresnel(cos_d * 0.5);
	m = hair_lobe(beta * 2.0, sin_l + sin_v + 4.0 * tilt);
	spec += m * exp(17.0 * cos_phi - 16.78) * (1.0 - f) * (1.0 - f) * f * pow(max(color, vec3(1e-4)), vec3(0.8 / cos_d));
	// Light scattered through many hairs: soft, wrapped round the strand toward the eye.
	vec3 round_normal = normalize(view - along * sin_v + vec3(0.0, 1e-4, 0.0));
	float wrapped = clamp((dot(round_normal, light) + 1.0) / 4.0, 0.0, 1.0);
	diffuse = mix(wrapped, 1.0 - abs(sin_l), 0.33);
}

// A card's own flutter: how far its vertex moves (along its normal and across it), more toward its tip
// (`v` 0 at the root, 1 at the tip), each card at its own phase (`card` a random value per card).
vec3 hair_flutter(vec3 normal, vec3 tangent, float time, float hz, float card, float v, float meters) {
	float wave = time * hz * 6.2831853 + card * 6.2831853 - v * 4.0;
	return (normal * sin(wave) + tangent * 0.5 * sin(wave * 1.3 + 1.7)) * meters * v * v;
}
