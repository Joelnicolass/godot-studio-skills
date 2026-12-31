shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// On the wound: a white ball in the first frame, never round, and then a grinder's jet. Burnt white, with the colours
// split only at the edges. HitBurst says how much there is of each. Everything is in metres.

uniform float size_m = 3.0;
uniform float ball = 0.0;
uniform float jet = 0.0;
// Where the jet goes, and how long it is.
uniform vec2 aims = vec2(0.0, 1.0);
uniform float jet_m = 0.75;
uniform float seed = 0.0;
// How far apart the colours are, and what colour it cools down to.
uniform float splits_m = 0.012;
uniform vec3 cools : source_color = vec3(1.0, 0.22, 0.06);
uniform float cold = 0.0;
// With glow on, more than this turns the strands into a blob.
uniform float energy = 1.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

float shape(vec2 p) {
	float r2 = dot(p, p);
	float reach = 0.045 * pow(noise(p / max(sqrt(r2), 0.001) * 7.0 + seed), 1.6);
	float sum = ball * 5.0 * exp(-r2 / max(reach, 0.004));
	float along = dot(p, aims);
	if (jet > 0.0 && along > -0.1) {
		float at = dot(p, vec2(aims.y, -aims.x)) / (0.014 + max(along, 0.0) * 0.16);
		float strand = pow(noise(vec2(at * 4.5 + seed * 2.0, along * 1.5 - seed)), 2.5) * 2.4;
		float longest = jet_m * mix(0.2, 1.1, noise(vec2(at * 2.6, seed * 1.3)));
		float body = strand * exp(-at * at * 0.9) * pow(max(1.0 - along / longest, 0.0), 0.8) * step(0.0, along);
		sum += jet * (2.2 * body + 2.4 * exp(-r2 / 0.0008));
	}
	return sum;
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.0, -1.0) * size_m;
	vec2 off = vec2(aims.y, -aims.x) * splits_m + p * splits_m * 1.6;
	vec3 light = vec3(shape(p - off), shape(p), shape(p + off));
	light *= smoothstep(0.5, 0.42, max(abs(UV.x - 0.5), abs(UV.y - 0.5)));
	ALBEDO = light * mix(vec3(1.0), cools, cold) * energy;
}
