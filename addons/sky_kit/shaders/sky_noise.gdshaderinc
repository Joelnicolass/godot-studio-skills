// SkyKit's hashes and noise: pure functions, the same on every GPU, for any shader (a sky, a cloud,
// a ground that reads the cloud deck).

#ifndef SKYKIT_NOISE
#define SKYKIT_NOISE

// Hashes without sine (Dave Hoskins, https://www.shadertoy.com/view/4djSRW, MIT): the same on every GPU.
float skykit_hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec3 skykit_hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float skykit_hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Smooth value noise, 0 to 1.
float skykit_noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = skykit_hash13(i);
	float b = skykit_hash13(i + vec3(1.0, 0.0, 0.0));
	float c = skykit_hash13(i + vec3(0.0, 1.0, 0.0));
	float d = skykit_hash13(i + vec3(1.0, 1.0, 0.0));
	float e = skykit_hash13(i + vec3(0.0, 0.0, 1.0));
	float g = skykit_hash13(i + vec3(1.0, 0.0, 1.0));
	float h = skykit_hash13(i + vec3(0.0, 1.0, 1.0));
	float k = skykit_hash13(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(a, b, f.x), mix(c, d, f.x), f.y), mix(mix(e, g, f.x), mix(h, k, f.x), f.y), f.z);
}

float skykit_noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = skykit_hash12(i);
	float b = skykit_hash12(i + vec2(1.0, 0.0));
	float c = skykit_hash12(i + vec2(0.0, 1.0));
	float d = skykit_hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Fractal noise of `octaves` (1 to 8), 0 to 1.
float skykit_fbm3(vec3 p, int octaves) {
	float sum = 0.0;
	float amp = 0.5;
	float total = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= octaves) {
			break;
		}
		sum += amp * skykit_noise3(p);
		total += amp;
		p = p * 2.03 + vec3(17.1, 3.7, 9.2);
		amp *= 0.5;
	}
	return sum / max(total, 1e-5);
}

float skykit_fbm2(vec2 p, int octaves) {
	float sum = 0.0;
	float amp = 0.5;
	float total = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= octaves) {
			break;
		}
		sum += amp * skykit_noise2(p);
		total += amp;
		p = p * 2.03 + vec2(17.1, 3.7);
		amp *= 0.5;
	}
	return sum / max(total, 1e-5);
}

#endif
