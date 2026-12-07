// SkyKit: what every composed sky shares. The SkyKit state that sky() passes from layer to layer,
// colour (layers work in linear light, the same in every renderer) and small helpers (rotations;
// hashes and noise come from sky_noise.gdshaderinc). A SkyRecipe includes it first.

#ifndef SKYKIT_COMMON
#define SKYKIT_COMMON

#include "res://addons/sky_kit/shaders/sky_globals.gdshaderinc"
#include "res://addons/sky_kit/shaders/sky_noise.gdshaderinc"

// A SkyComposer bumps it to re-render the reflections (any uniform of the material does it; the
// globals do not).
uniform float skykit_refresh = 0.0;

struct SkyKit {
	vec3 dir; // where this pixel looks, unit length
	vec2 uv; // the same as a panorama coordinate (SKY_COORDS)
	vec2 pixel; // the pixel on the screen (FRAGCOORD.xy), in the pass's own pixels
	float pixel_angle; // how wide that pixel is, in radians (bigger in a lower-resolution pass)
	vec3 color; // the sky so far, linear
	vec3 horizon; // the colour at the horizon below this pixel: hills and haze fade to it
	vec3 sun; // toward the sun, unit length
	vec3 sun_color; // its light's colour, linear
	float sun_energy; // its light's energy
	float sun_size; // its light's angular size in radians (0: none set)
	vec3 moon; // toward the moon
	vec3 moon_color;
	float moon_energy;
	float moon_size;
	float moon_phase; // 0 new, 0.5 full
	float night; // 0 while the sun is up, 1 once it is well below the horizon
	float hour; // 0 to 24
	vec3 pole; // the axis the stars turn around
	float stars_turn; // how far the stars turned, in radians
	float time; // seconds
	bool cubemap; // the reflections' pass: draw only what is smooth
	bool clouds_laid; // a SkyCloudBuffer's clouds are laid already (once for every deck)
};

vec3 skykit_unit(vec3 v, vec3 otherwise) {
	float l = length(v);
	return l > 1e-6 ? v / l : otherwise;
}

// The sky at one pixel: `fragcoord` FRAGCOORD.xy. Call it first, where every pixel runs it (it measures
// the pixel's width with fwidth).
SkyKit skykit_begin(vec3 eyedir, vec2 coords, vec2 fragcoord, bool cubemap) {
	SkyKit sk;
	sk.dir = skykit_unit(eyedir, vec3(0.0, 0.0, -1.0));
	sk.uv = coords;
	sk.pixel = fragcoord;
	sk.pixel_angle = length(fwidth(sk.dir));
	sk.color = vec3(0.0);
	sk.horizon = vec3(0.0);
	sk.sun = skykit_unit(skykit_sun.xyz, vec3(0.0, -1.0, 0.0));
	sk.sun_color = max(skykit_sun_color.rgb, vec3(0.0));
	sk.sun_energy = max(skykit_sun.w, 0.0);
	sk.sun_size = skykit_sun_color.w;
	sk.moon = skykit_unit(skykit_moon.xyz, -sk.sun);
	sk.moon_color = max(skykit_moon_color.rgb, vec3(0.0));
	sk.moon_energy = max(skykit_moon.w, 0.0);
	sk.moon_size = skykit_moon_color.w;
	sk.moon_phase = fract(skykit_day.y);
	sk.night = smoothstep(-0.02, -0.2, sk.sun.y);
	sk.hour = skykit_day.x;
	sk.pole = skykit_unit(skykit_pole.xyz, vec3(0.0, 1.0, 0.0));
	sk.stars_turn = skykit_pole.w;
	sk.time = skykit_time;
	sk.cubemap = cubemap;
	sk.clouds_laid = false;
	return sk;
}

// A colour read with source_color (a uniform, a texture), as linear light: Forward+ and Mobile have
// decoded it already, Compatibility has not.
vec3 skykit_rgb(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	c = max(c, vec3(0.0));
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
#else
	return c;
#endif
}

// What COLOR gets for linear light. Compatibility takes the sky's colour as sRGB and turns it into
// linear with a cubic before the tonemapper; this undoes that cubic, so every renderer tonemaps the
// same light.
vec3 skykit_out(vec3 light) {
	light = max(light, vec3(0.0));
	light = min(light, vec3(65000.0));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 x = max(vec3(1.055) * pow(light, vec3(1.0 / 2.4)) - vec3(0.055), vec3(0.0));
	for (int i = 0; i < 4; i++) {
		vec3 f = x * (x * (x * 0.305306011 + 0.682171111) + 0.012522878) - light;
		vec3 d = x * (x * 0.915918033 + 1.364342222) + 0.012522878;
		x = max(x - f / d, vec3(0.0));
	}
	return x;
#else
	return light;
#endif
}

vec3 skykit_end(SkyKit sk) {
	return skykit_out(sk.color);
}

// Covers what is drawn with `color`, by `amount` (0 to 1).
void skykit_over(inout SkyKit sk, vec3 color, float amount) {
	sk.color = mix(sk.color, color, clamp(amount, 0.0, 1.0));
}

float skykit_luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

// The angle between two unit directions, in radians, precise for small angles.
float skykit_angle(vec3 a, vec3 b) {
	return 2.0 * asin(clamp(length(a - b) * 0.5, 0.0, 1.0));
}

vec3 skykit_turn_y(vec3 v, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return vec3(c * v.x + s * v.z, v.y, -s * v.x + c * v.z);
}

// Where a direction falls on an equirectangular panorama (as SKY_COORDS): x around from -Z, y down
// from the top.
vec2 skykit_equirect(vec3 d) {
	return vec2(atan(d.x, -d.z) / 6.2831853 + 0.5, acos(clamp(d.y, -1.0, 1.0)) / 3.14159265);
}

// The derivatives of a panorama's coordinates for textureGrad, without the jump where x wraps (a
// seam of blurred pixels with plain texture()): xy along x, zw along y.
vec4 skykit_seam_grad(vec2 uv) {
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec2 other = vec2(fract(uv.x + 0.5), uv.y);
	vec2 dx2 = dFdx(other);
	vec2 dy2 = dFdy(other);
	dx.x = abs(dx2.x) < abs(dx.x) ? dx2.x : dx.x;
	dy.x = abs(dy2.x) < abs(dy.x) ? dy2.x : dy.x;
	return vec4(dx, dy);
}

// Turns v around a unit axis.
vec3 skykit_turn(vec3 v, vec3 axis, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return v * c + cross(axis, v) * s + axis * dot(axis, v) * (1.0 - c);
}

// Where a fixed point of the night sky (stars, nebulae, planets) is seen now: turned around the
// pole as the stars turn. `amount` 0 leaves it still.
vec3 skykit_star_dir(SkyKit sk, float amount) {
	return skykit_turn(sk.dir, sk.pole, -sk.stars_turn * amount);
}

#endif
