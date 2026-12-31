shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// Behind the whole body, so it is left cut out in black: a star of thin strands, a column going up, and two pools of
// light at the sides. HitBurst says how much there is of each. Everything is in metres.

uniform float size_m = 6.0;
uniform float star = 0.0;
uniform float column = 0.0;
uniform float seed = 0.0;
uniform float star_m = 1.6;
uniform float column_m = 2.1;
uniform float apart_m = 0.55;
uniform float pool_m = 0.36;
uniform float haze_m = 1.3;
uniform float splits = 0.045;
uniform vec3 cools : source_color = vec3(1.0, 0.22, 0.06);
uniform float cold = 0.0;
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
	float r = length(p);
	vec2 way = p / max(r, 0.001);
	float sum = 0.0;
	if (star > 0.0) {
		float longest = star_m * mix(0.1, 1.5, pow(noise(way * 3.1 + seed), 2.0)) * mix(0.55, 1.0, way.y * 0.5 + 0.5);
		float thin = pow(noise(way * 36.0 + seed * 3.0), 3.0) * 2.6;
		sum += star * 2.2 * thin * pow(max(1.0 - r / longest, 0.0), 0.8);
		vec2 left = p + vec2(apart_m * mix(0.8, 1.2, noise(vec2(seed, 1.0))), 0.15);
		vec2 right = p - vec2(apart_m * mix(0.8, 1.2, noise(vec2(seed, 7.0))), -0.1);
		float pools = exp(-dot(left, left) / (pool_m * pool_m)) + exp(-dot(right, right) / (pool_m * pool_m)) * 0.8;
		float rays = mix(0.3, 1.0, smoothstep(0.25, 0.8, noise(way * 6.0 + seed)));
		sum += star * (pools * 0.75 + exp(-r / haze_m * 2.4) * rays * 0.35);
	}
	if (column > 0.0 && p.y > -0.3) {
		float up = p.y / (column_m * mix(0.4, 1.0, noise(vec2(p.x * 13.0, seed))));
		float strand = pow(noise(vec2(p.x * 60.0 + seed, p.y * 0.7)), 2.5) * 2.4;
		float wide = mix(0.13, 0.24, clamp(up, 0.0, 1.0));
		sum += column * 2.0 * strand * exp(-p.x * p.x / (wide * wide)) * smoothstep(-0.3, 0.0, p.y) * pow(max(1.0 - up, 0.0), 0.8);
	}
	return sum;
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.0, -1.0) * size_m;
	vec2 off = p * splits + vec2(0.012, 0.0);
	vec3 light = vec3(shape(p - off), shape(p), shape(p + off));
	light *= smoothstep(0.5, 0.35, length(UV - 0.5));
	ALBEDO = light * mix(vec3(1.0), cools, cold) * energy;
}
