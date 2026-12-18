// FilterKit's colour helpers: lightness, sRGB to linear and back, OKLab (Björn Ottosson's perceptual space, where a
// distance is a difference the eye sees), the dithering thresholds and a hash for the grain. `FilterStyle` mirrors
// the OKLab conversion in GDScript to prepare a palette.

const vec3 FILTER_LUMA = vec3(0.299, 0.587, 0.114);

const int FILTER_BAYER4[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
const int FILTER_BAYER8[64] = int[](
	0, 32, 8, 40, 2, 34, 10, 42, 48, 16, 56, 24, 50, 18, 58, 26,
	12, 44, 4, 36, 14, 46, 6, 38, 60, 28, 52, 20, 62, 30, 54, 22,
	3, 35, 11, 43, 1, 33, 9, 41, 51, 19, 59, 27, 49, 17, 57, 25,
	15, 47, 7, 39, 13, 45, 5, 37, 63, 31, 55, 23, 61, 29, 53, 21
);

// Lightness of a screen colour (sRGB), 0 to 1.
float filter_luma(vec3 c) {
	return dot(c, FILTER_LUMA);
}

// Linear light to sRGB values, and back. Values over 1 (HDR) go through the same curve.
vec3 filter_encode(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

vec3 filter_decode(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

// An sRGB colour (0 to 1) in OKLab: x lightness (0 to 1), y and z the green-red and blue-yellow axes.
vec3 filter_oklab(vec3 srgb) {
	vec3 c = filter_decode(srgb);
	float l = 0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b;
	float m = 0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b;
	float s = 0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b;
	vec3 lms = pow(max(vec3(l, m, s), vec3(0.0)), vec3(1.0 / 3.0));
	return vec3(
		0.2104542553 * lms.x + 0.7936177850 * lms.y - 0.0040720468 * lms.z,
		1.9779984951 * lms.x - 2.4285922050 * lms.y + 0.4505937099 * lms.z,
		0.0259040371 * lms.x + 0.7827717662 * lms.y - 0.8086757660 * lms.z
	);
}

// An OKLab colour back to sRGB values.
vec3 filter_from_oklab(vec3 lab) {
	vec3 lms = vec3(
		lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z,
		lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z,
		lab.x - 0.0894841775 * lab.y - 1.2914855480 * lab.z
	);
	lms = lms * lms * lms;
	vec3 c = vec3(
		4.0767416621 * lms.x - 3.3077115913 * lms.y + 0.2309699292 * lms.z,
		-1.2684380046 * lms.x + 2.6097574011 * lms.y - 0.3413193965 * lms.z,
		-0.0041960863 * lms.x - 0.7034186147 * lms.y + 1.7076147010 * lms.z
	);
	return filter_encode(clamp(c, 0.0, 1.0));
}

// The dithering threshold of a cell, -0.5 to 0.5: 0 Bayer 4 × 4, 1 Bayer 8 × 8, 2 noise with no pattern
// (interleaved gradient noise, Jimenez).
float filter_threshold(vec2 cell, int pattern) {
	ivec2 i = ivec2(mod(cell, 8.0));
	if (pattern == 0) {
		return (float(FILTER_BAYER4[(i.y & 3) * 4 + (i.x & 3)]) + 0.5) / 16.0 - 0.5;
	}
	if (pattern == 1) {
		return (float(FILTER_BAYER8[i.y * 8 + i.x]) + 0.5) / 64.0 - 0.5;
	}
	return fract(52.9829189 * fract(dot(cell, vec2(0.06711056, 0.00583715)))) - 0.5;
}

// White noise per cell, -0.5 to 0.5.
float filter_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z) - 0.5;
}
