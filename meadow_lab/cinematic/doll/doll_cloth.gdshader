shader_type spatial;

// The doll's clothes: a worn plaid, laid in each part's own space (the parts have no UVs) from the
// side it faces most, dark checks crossed by thin pale lines, dirtied by noise.

uniform vec3 base_color : source_color = vec3(0.3, 0.09, 0.07);
uniform vec3 band_color : source_color = vec3(0.06, 0.045, 0.04);
uniform vec3 line_color : source_color = vec3(0.6, 0.5, 0.38);
// How wide one check is (m).
uniform float check_m : hint_range(0.005, 0.2) = 0.034;
// How much dirt darkens it, 0 to 1.
uniform float dirt : hint_range(0.0, 1.0) = 0.45;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.95;

varying vec3 local_position;
varying vec3 local_normal;

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
}

vec3 plaid(vec2 p) {
	vec2 f = fract(p / check_m);
	vec2 band = step(0.55, f);
	vec2 line = 1.0 - smoothstep(0.02, 0.07, abs(f - 0.25));
	vec3 color = mix(base_color, band_color, 0.5 * (band.x + band.y));
	return mix(color, line_color, 0.55 * max(line.x, line.y));
}

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

void fragment() {
	vec3 w = abs(normalize(local_normal));
	w /= w.x + w.y + w.z;
	vec3 color = plaid(local_position.zy) * w.x + plaid(local_position.xz) * w.y + plaid(local_position.xy) * w.z;
	float grime = noise(local_position * 40.0) * 0.6 + noise(local_position * 160.0) * 0.4;
	ALBEDO = color * (1.0 - dirt * grime);
	ROUGHNESS = roughness_value;
}
