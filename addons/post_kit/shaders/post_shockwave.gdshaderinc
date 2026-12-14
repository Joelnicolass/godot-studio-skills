// Shockwaves: up to POSTKIT_RINGS refraction rings that push the picture outward on their inner half
// and inward on their outer half, with a slight colour split; plus a lens pulse (a barrel bend of
// the whole picture). PostStack writes the live rings and the pulse from its PostWaves
// (post_feed.gdshaderinc). The bend is drawn in the blur pass (post_blur.gdshader), before the
// transparent things; the kicks' fringes in the main pass, over them. After the classic screen-space
// shockwave (e.g. the "Shockwave" shaders on godotshaders.com).

group_uniforms shockwaves;
// Width of a ring, as a share of its radius.
uniform float ring_width_ratio : hint_range(0.05, 1.0, 0.01) = 0.35;
// Narrowest a ring gets, in screen heights.
uniform float ring_min_width : hint_range(0.0, 0.3, 0.001) = 0.03;
// How far apart the colour channels split inside a ring, as a share of its bend.
uniform float ring_chroma : hint_range(0.0, 2.0, 0.01) = 0.45;
group_uniforms;

// The bent UV (lens pulse and rings) of uv; bend gets the rings' offset alone.
vec2 postkit_shockwave_uv(vec2 uv, vec2 aspect, out vec2 bend) {
	bend = vec2(0.0);
	if (!shockwaves_on) {
		return uv;
	}
	vec2 from_center = (uv - 0.5) * aspect;
	vec2 out_uv = 0.5 + (uv - 0.5) * (1.0 - lens_pulse * dot(from_center, from_center));
	for (int i = 0; i < POSTKIT_RINGS; i++) {
		vec4 ring = rings[i];
		if (ring.w <= 0.0) {
			continue;
		}
		vec2 d = (out_uv - ring.xy) * aspect;
		float dist = length(d);
		float width = max(ring.z * ring_width_ratio, ring_min_width);
		float x = (dist - ring.z) / width;
		if (abs(x) < 1.0 && dist > 0.0001) {
			float shape = sin(x * PI) * (1.0 - x * x);
			bend -= d / dist / aspect * shape * ring.w;
		}
	}
	return out_uv + bend;
}
