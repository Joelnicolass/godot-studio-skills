// SkyClouds: a deck of clouds at a height over the world, drawn in the sky. The view ray meets the
// deck (a shell around the planet, so it comes down to the horizon) above the camera; there the
// cloud deck's shape (sky_deck.gdshaderinc) says how much cloud there is, the layer frays its
// edges with detail and lights it in one of four styles. Only the style a layer uses is compiled.
//
// Realistic: the light toward the sun crosses the deck's thickness in a few steps (dark bases under
// thick clouds, bright thin edges), a forward lobe makes the silver lining toward the sun (the
// Henyey-Greenstein phase, 1941), the sky's own colour fills the shade, the moon lights it at night,
// a lightning flash (skykit_flash) and the storm (skykit_weather.y) darken or light it. The steps
// toward the light follow "2D Clouds" by drift (https://www.shadertoy.com/view/4tdSWr) and the
// light of "The Real-time Volumetric Cloudscapes of Horizon Zero Dawn", Andrew Schneider, SIGGRAPH
// 2015 (https://www.guerrilla-games.com/read/the-real-time-volumetric-cloudscapes-of-horizon-zero-dawn).
// Pixel: the ordered dither of Bryce Bayer (1973).

#ifndef SKYKIT_CLOUDS
#define SKYKIT_CLOUDS

#include "res://addons/sky_kit/shaders/sky_deck.gdshaderinc"
#include "res://addons/sky_kit/shaders/sky_air.gdshaderinc"

// The planet's radius, in metres: the deck curves down to the horizon with it.
const float SKYKIT_CLOUDS_PLANET_M = 6360000.0;

// A deck's shape: what every style shares.
struct SkyCloudShape {
	float height; // its base, metres over the world's 0
	float thickness; // metres
	float size; // metres per cloud
	float cover; // 0 to 1; negative, -1 - it: moved by the weather (sky_deck.gdshaderinc)
	float softness;
	float detail;
	float stretch; // along the wind: 1 round
	float drift; // how fast the wind carries it
	float pattern;
	float variation; // how much the cover changes from place to place
	float opacity;
	float reach; // metres: farther clouds melt into the sky behind
};

// Where the view ray meets a deck.
struct SkyCloudHit {
	vec2 xz; // the world point under it
	float distance; // metres
	float fade; // 1 near, 0 gone (far away, under the ground, too fine for a pixel)
	bool below; // the camera is under the deck: it sees its base
};

// How far along a unit ray from a point `eye` metres high the shell `height` metres high is (the
// planet's curve brings it down to the horizon), or -1 if the ray does not meet it ahead. Written
// so that float precision holds with the planet's radius in it.
float skykit_clouds_shell(float eye, float height, float dir_y) {
	float b = (SKYKIT_CLOUDS_PLANET_M + eye) * dir_y;
	float c = (eye - height) * (2.0 * SKYKIT_CLOUDS_PLANET_M + eye + height);
	float disc = b * b - c;
	if (disc < 0.0) {
		return -1.0;
	}
	float s = sqrt(disc);
	if (c < 0.0) {
		// Under the shell: the one root ahead.
		return b > 0.0 ? -c / (b + s) : s - b;
	}
	// Over it: the near root, looking down.
	if (b >= 0.0) {
		return -1.0;
	}
	return c / (s - b);
}

// How far a deck's detail and billows have turned as its clouds change shape (skykit_evolution), in
// their own noise's units: `speed` noise cells a minute. Never wrapped (a wrap would jump): exact for
// days of sky time at cloud_evolution 1, coarser only after very long sessions at a high one.
vec2 skykit_clouds_churn(vec2 toward, float speed) {
	return toward * skykit_evolution * speed / 60.0;
}

// How much cloud a deck has over a world point, 0 to 1: the deck's shape, its edges frayed by
// `octaves` of detail that billows a little faster than the deck drifts and churns as its clouds
// change shape.
float skykit_clouds_density(vec2 xz, SkyCloudShape s, int octaves) {
	vec2 q = skykit_deck_streak(xz, s.stretch);
	// Squeezed along the wind, the deck must drift slower there to keep the wind's speed.
	float drift = s.drift / max(s.stretch, 1.0);
	float d = skykit_cloud_cover(q, s.size, s.cover, s.softness, drift, s.pattern, s.variation);
	if (d <= 0.0 || s.detail <= 0.0 || octaves <= 0) {
		return d;
	}
	vec2 dq = (q - skykit_wind.xy * drift * 1.15) / max(s.size * 0.2, 1.0) + vec2(s.pattern * 3.7, -s.pattern * 2.9) + skykit_clouds_churn(vec2(0.8, -0.6), 1.0);
	float n = skykit_fbm2(dq, octaves);
	float erode = clamp(s.detail, 0.0, 1.0) * (1.0 - d * 0.7);
	return clamp((d - erode * n) / max(1.0 - erode * 0.5, 0.2), 0.0, 1.0);
}

// How thick a deck is over a world point, 0 to 1: its density with billows inside (the clouds are
// not flat), what the light crosses on its way.
float skykit_clouds_thickness(vec2 xz, SkyCloudShape s, float density, int octaves) {
	if (density <= 0.0) {
		return 0.0;
	}
	vec2 q = skykit_deck_streak(xz, s.stretch);
	float drift = s.drift / max(s.stretch, 1.0);
	vec2 bq = (q - skykit_wind.xy * drift * 1.08) / max(s.size * 0.32, 1.0) + vec2(-s.pattern * 1.9, s.pattern * 4.1) + skykit_clouds_churn(vec2(-0.6, 0.8), 0.5);
	float billow = skykit_fbm2(bq, max(octaves, 1));
	billow = smoothstep(0.25, 0.75, billow);
	return density * (0.25 + 0.75 * billow);
}

// Where a view ray meets the deck from the camera at `eye`, and how much of it shows there.
SkyCloudHit skykit_clouds_hit(vec3 dir, vec3 eye, SkyCloudShape s) {
	SkyCloudHit h;
	float base = s.height;
	float top = s.height + max(s.thickness, 1.0);
	h.below = eye.y < base;
	float at = h.below ? base : (eye.y > top ? top : base + (top - base) * 0.5);
	float t = skykit_clouds_shell(eye.y, at, dir.y);
	h.distance = max(t, 0.0);
	h.xz = eye.xz + dir.xz * h.distance;
	// From the ground, the ground hides what is under the horizon (lower the higher the eye).
	float dip = sqrt(2.0 * max(eye.y, 0.0) / SKYKIT_CLOUDS_PLANET_M);
	float ground = h.below ? smoothstep(-dip - 0.002, -dip + 0.008, dir.y) : 1.0;
	h.fade = t > 0.0 ? ground * exp(-h.distance / max(s.reach, 1.0)) : 0.0;
	return h;
}

// Henyey-Greenstein's phase, 1 when it scatters evenly (g 0): toward the light it brightens with g
// over 0.
float skykit_clouds_phase(float cos_angle, float g) {
	float g2 = g * g;
	return (1.0 - g2) / pow(max(1.0 + g2 - 2.0 * g * cos_angle, 1e-4), 1.5);
}

// How much cloud the light from `toward` crosses to reach the face of a deck the eye sees, 0 to 1
// (the mean density on its way, in `steps`). A light from the eye's side of the deck reaches that
// face straight: 0.
float skykit_clouds_in_the_way(vec2 xz, vec3 toward, SkyCloudShape s, bool below, int steps) {
	bool across = below ? toward.y > 0.0 : toward.y < 0.0;
	if (!across || steps <= 0) {
		return 0.0;
	}
	// A low light reaches the bumpy underside from the side, under the clouds: it lights the bases
	// orange at sunset.
	float grazing = below ? smoothstep(0.02, 0.22, toward.y) : 1.0;
	if (grazing <= 0.0) {
		return 0.0;
	}
	vec2 shift = toward.xz / max(abs(toward.y), 0.12) * max(s.thickness, 1.0);
	float sum = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= steps) {
			break;
		}
		float f = (float(i) + 0.5) / float(steps);
		vec2 at = xz + shift * f;
		sum += skykit_clouds_thickness(at, s, skykit_clouds_density(at, s, 0), 2);
	}
	return sum / float(steps) * grazing;
}

// The sky's colour, to fill the shade: what the background left at the horizon under this pixel
// (the atmosphere's own colour here, a gradient's horizon), and how bright the sky is there.
vec3 skykit_clouds_sky(SkyKit sk) {
	return max(sk.horizon, vec3(0.0));
}

// The shade's colour: shade_color as bright as the sky is, tinted by the sky's colour.
vec3 skykit_clouds_shade(SkyKit sk, vec3 shade, float tint) {
	vec3 sky = skykit_clouds_sky(sk);
	float level = clamp(skykit_luma(sky) * 2.5, 0.0, 1.2);
	// The sky's colour, not its saturation: a blue sky gives a blue-grey shade.
	vec3 hue = mix(vec3(skykit_luma(sky)), sky, 0.6) * mix(1.15, 0.8, sk.night);
	return mix(shade * level, hue, clamp(tint, 0.0, 1.0));
}

// The sun's light at the deck's height: it crossed less air than at the ground, so it is golden when
// the ground's is red, and still there a little after it set (a SkyComposer writes skykit_sun_space).
vec3 skykit_clouds_sunlight(SkyKit sk, SkyCloudShape s) {
	return skykit_sun_space.rgb * max(skykit_sun_space.w, 1.0) * skykit_air_sunlight(sk.sun, s.height + max(s.thickness, 1.0) * 0.5);
}

// The light that reaches the deck from the sun (gone once the sun is under the deck's own
// horizon), the moon and a lightning flash, for a face with `blocked` cloud in the way.
vec3 skykit_clouds_lights(SkyKit sk, SkyCloudShape s, float density, float blocked, float translucency) {
	float dip = sqrt(2.0 * max(s.height, 0.0) / SKYKIT_CLOUDS_PLANET_M);
	float sun_up = smoothstep(-dip - 0.01, -dip + 0.01, sk.sun.y);
	float k = mix(9.0, 1.5, clamp(translucency, 0.0, 1.0));
	float depth = blocked + density * 0.3;
	// Light scattered many times inside a cloud goes much farther than light that is not: a second,
	// weaker and longer reach (as Wrenninge's octaves of scattering).
	float through = 0.6 * exp(-k * depth) + 0.4 * exp(-k * 0.18 * depth);
	vec3 light = skykit_clouds_sunlight(sk, s) * sun_up * through;
	float moon_up = smoothstep(-0.05, 0.05, sk.moon.y);
	light += sk.moon_color * sk.moon_energy * moon_up * 1.1 * mix(1.0, through, 0.6);
	return light;
}

// A lightning's flash on a cloud: bright toward it, a glow over the rest of the sky.
vec3 skykit_clouds_flash(SkyKit sk, float density) {
	if (skykit_flash.w <= 0.0) {
		return vec3(0.0);
	}
	vec3 toward = skykit_unit(skykit_flash.xyz, vec3(0.0, 1.0, 0.0));
	float near = pow(max(dot(sk.dir, toward), 0.0), 6.0);
	return vec3(0.85, 0.9, 1.0) * skykit_flash.w * (0.15 + 2.5 * near) * (0.3 + 0.7 * density);
}

// The storm: duller, darker, more opaque where there is cloud.
vec3 skykit_clouds_storm(vec3 color, inout float alpha) {
	float storm = clamp(skykit_weather.y, 0.0, 1.0);
	color = mix(color, vec3(skykit_luma(color)) * 0.45, storm * 0.8);
	alpha = min(alpha * (1.0 + storm * 0.6), 1.0);
	return color;
}

// How opaque a cloud of `density` is, seen at this slant.
float skykit_clouds_alpha(SkyKit sk, float density, SkyCloudShape s) {
	float slant = 1.0 + 1.5 * (1.0 - abs(sk.dir.y));
	return clamp(s.opacity, 0.0, 1.0) * (1.0 - exp(-4.0 * density * slant));
}

// The reflections' pass: soft, no detail, one colour lit through the middle. Every style uses it.
void skykit_clouds_reflection(inout SkyKit sk, vec3 eye, SkyCloudShape s, vec3 lit, vec3 shade, float tint) {
	SkyCloudHit h = skykit_clouds_hit(sk.dir, eye, s);
	if (h.fade <= 0.0) {
		return;
	}
	float d = skykit_clouds_density(h.xz, s, 0);
	if (d <= 0.0) {
		return;
	}
	vec3 color = skykit_clouds_shade(sk, shade, tint) + lit * skykit_clouds_lights(sk, s, d, d * 0.5, 0.35) * 0.8;
	float alpha = skykit_clouds_alpha(sk, d, s) * h.fade;
	color = skykit_clouds_storm(color, alpha);
	skykit_over(sk, color, alpha);
}

// How many octaves of detail a pixel can hold where the ray meets the deck, and how much of the
// deck is still bigger than a pixel there (it melts into the sky where it is not).
vec2 skykit_clouds_lod(vec2 footprint, SkyCloudShape s) {
	float pixel = max(length(footprint), 1e-3);
	float octaves = clamp(floor(log2(max(s.size * 0.2, 1.0) / (pixel * 2.0))), 0.0, 4.0);
	float shows = 1.0 - smoothstep(s.size * 0.15, s.size * 0.6, pixel);
	return vec2(octaves, shows);
}

// Realistic: lit through its thickness.
void skykit_clouds_realistic(inout SkyKit sk, vec3 eye, SkyCloudShape s, vec3 lit, vec3 shade, float tint,
		int light_steps, float silver, float translucency) {
	if (sk.cubemap) {
		skykit_clouds_reflection(sk, eye, s, lit, shade, tint);
		return;
	}
	SkyCloudHit h = skykit_clouds_hit(sk.dir, eye, s);
	vec2 lod = skykit_clouds_lod(fwidth(h.xz), s);
	float fade = h.fade * lod.y;
	if (fade <= 0.0) {
		return;
	}
	float d = skykit_clouds_density(h.xz, s, int(lod.x));
	if (d <= 0.0) {
		return;
	}
	float thick = skykit_clouds_thickness(h.xz, s, d, int(lod.x) + 1);
	float blocked = skykit_clouds_in_the_way(h.xz, sk.sun, s, h.below, light_steps);
	vec3 light = skykit_clouds_lights(sk, s, thick, blocked, translucency);
	float toward = dot(sk.dir, sk.sun);
	// Most of the light comes out evenly; thin edges toward the sun glow (the silver lining). The sky's
	// light reaches a thick cloud's base only around the cloud itself: dark bases from below.
	vec3 color = skykit_clouds_shade(sk, shade, tint) * mix(1.0, h.below ? 0.4 : 0.8, thick);
	color += lit * light * (0.8 + 0.2 * skykit_clouds_phase(toward, -0.2));
	float thin = (1.0 - d) * (1.0 - d);
	color += lit * skykit_clouds_sunlight(sk, s) * silver * 0.06 * skykit_clouds_phase(toward, 0.8) * thin * exp(-3.0 * blocked);
	color += skykit_clouds_flash(sk, d);
	float alpha = skykit_clouds_alpha(sk, d, s) * fade;
	color = skykit_clouds_storm(color, alpha);
	skykit_over(sk, color, alpha);
}

// The light of a toon, painted or pixel cloud: rgb what lights its lit side (the sun, the moon once
// the sun is down), a how lit this point is, 0 (shade) to 1. Seen from below, thin parts and the
// edges toward the light are lit and thick middles shaded, as drawn clouds are; seen from above,
// most of it is lit.
vec4 skykit_clouds_flat_light(SkyKit sk, SkyCloudShape s, SkyCloudHit h, float d) {
	vec3 light = skykit_clouds_lights(sk, s, 0.0, 0.0, 1.0);
	float dip = sqrt(2.0 * max(s.height, 0.0) / SKYKIT_CLOUDS_PLANET_M);
	vec3 key = sk.sun.y > -dip ? sk.sun : sk.moon;
	vec2 side = key.xz;
	float l = length(side);
	float rim = 0.0;
	if (l > 0.05) {
		float ahead = skykit_clouds_density(h.xz + side / l * s.size * 0.25, s, 0);
		rim = clamp((d - ahead) * 1.5, 0.0, 1.0);
	}
	float thick = skykit_clouds_thickness(h.xz, s, d, 2);
	float core = h.below ? thick * 1.3 : thick * 0.4;
	float amount = clamp(1.15 - core + rim * 0.7, 0.0, 1.0);
	// A drawn lit side is brighter than the sky behind it whenever a light is up (a dim dawn sun, the
	// moon) and no brighter than white; its colour is the light's, a little paler.
	float key_luma = skykit_luma(light);
	float least = skykit_luma(skykit_clouds_sky(sk)) * 1.25 * smoothstep(0.0, 0.05, key_luma);
	vec3 hue = mix(vec3(1.0), light / max(key_luma, 1e-4), 0.7);
	return vec4(hue * clamp(max(key_luma, least), 0.0, 1.5), amount);
}

// Toon: flat bands of light, an anti-aliased hard edge and an outline `outline` pixels wide.
void skykit_clouds_toon(inout SkyKit sk, vec3 eye, SkyCloudShape s, vec3 lit, vec3 shade, float tint, int bands,
		float outline, vec3 outline_color) {
	if (sk.cubemap) {
		skykit_clouds_reflection(sk, eye, s, lit, shade, tint);
		return;
	}
	SkyCloudHit h = skykit_clouds_hit(sk.dir, eye, s);
	vec2 lod = skykit_clouds_lod(fwidth(h.xz), s);
	float d = skykit_clouds_density(h.xz, s, min(int(lod.x), 2));
	float aa = max(fwidth(d), 1e-4);
	float fade = h.fade * lod.y;
	if (fade <= 0.0 || d <= 0.0) {
		return;
	}
	vec4 light = skykit_clouds_flat_light(sk, s, h, d);
	float n = float(max(bands, 2));
	float band = clamp(floor(light.a * n) / (n - 1.0), 0.0, 1.0);
	vec3 color = mix(skykit_clouds_shade(sk, shade, tint), lit * max(light.rgb, skykit_clouds_shade(sk, shade, tint)), band);
	color += skykit_clouds_flash(sk, 1.0);
	float alpha = smoothstep(0.5 - aa, 0.5 + aa, d);
	float line = outline > 0.0 ? 1.0 - smoothstep(outline - 0.5, outline + 0.5, abs(d - 0.5) / aa) : 0.0;
	vec3 ink = outline_color * max(skykit_luma(skykit_clouds_sky(sk)) * 2.5, 0.05);
	color = mix(color, min(ink, color), line);
	alpha = max(alpha, line) * clamp(s.opacity, 0.0, 1.0) * fade;
	color = skykit_clouds_storm(color, alpha);
	skykit_over(sk, color, alpha);
}

// Painted: brushy streaks along the wind, wide soft bands, a warm glow toward the sun.
void skykit_clouds_painted(inout SkyKit sk, vec3 eye, SkyCloudShape s, vec3 lit, vec3 shade, float tint, int bands,
		float brush) {
	if (sk.cubemap) {
		skykit_clouds_reflection(sk, eye, s, lit, shade, tint);
		return;
	}
	SkyCloudHit h = skykit_clouds_hit(sk.dir, eye, s);
	vec2 lod = skykit_clouds_lod(fwidth(h.xz), s);
	float fade = h.fade * lod.y;
	if (fade <= 0.0) {
		return;
	}
	vec2 along = skykit_wind.zw;
	along = length(along) > 1e-4 ? normalize(along) : vec2(1.0, 0.0);
	vec2 across = vec2(-along.y, along.x);
	vec2 wq = h.xz / max(s.size, 1.0);
	float sway = skykit_fbm2(vec2(dot(wq, along) * 0.6, dot(wq, across) * 2.5) + s.pattern, 3) - 0.5;
	vec2 xz = h.xz + across * sway * s.size * 0.5 * brush;
	float d = skykit_clouds_density(xz, s, min(int(lod.x), 2));
	if (d <= 0.0) {
		return;
	}
	vec4 light = skykit_clouds_flat_light(sk, s, h, d);
	float n = float(max(bands, 2)) - 1.0;
	float x = light.a * n;
	float band = (floor(x) + smoothstep(0.3, 0.7, fract(x))) / n;
	vec3 dark = skykit_clouds_shade(sk, shade, tint);
	vec3 bright = lit * max(light.rgb, dark);
	vec3 color = mix(dark, bright, band);
	float glow = pow(max(dot(sk.dir, sk.sun), 0.0), 4.0) * (1.0 - sk.night);
	color += skykit_clouds_sunlight(sk, s) * glow * 0.35 * (1.0 - d * 0.5);
	color += skykit_clouds_flash(sk, d);
	float strokes = skykit_noise2(vec2(dot(h.xz, along) / max(s.size, 1.0) * 3.0, dot(h.xz, across) / max(s.size, 1.0) * 40.0));
	float alpha = smoothstep(0.15, 0.6, d) * (1.0 - brush * 0.25 + brush * 0.25 * strokes);
	alpha *= clamp(s.opacity, 0.0, 1.0) * fade;
	color = skykit_clouds_storm(color, alpha);
	skykit_over(sk, color, alpha);
}

// Bayer's 4 x 4 threshold of a pixel, 0 to 1.
float skykit_clouds_bayer(vec2 pixel) {
	vec2 a = mod(floor(pixel), 4.0);
	vec2 fine = mod(a, 2.0);
	vec2 coarse = floor(a * 0.5);
	float f = 2.0 * abs(fine.x - fine.y) + fine.y;
	float c = 2.0 * abs(coarse.x - coarse.y) + coarse.y;
	return (4.0 * f + c + 0.5) / 16.0;
}

// Pixel: the cloud as seen at the middle of `pixel_size` screen pixels, a few bands of light and an
// ordered dither between them and at the edges.
void skykit_clouds_pixel(inout SkyKit sk, vec3 eye, vec2 screen_uv, SkyCloudShape s, vec3 lit, vec3 shade, float tint,
		int bands, float pixel_size, float dither) {
	if (sk.cubemap) {
		skykit_clouds_reflection(sk, eye, s, lit, shade, tint);
		return;
	}
	// Screen pixels from the derivatives of SCREEN_UV, and the view at the middle of this block of them.
	vec2 step_uv = vec2(dFdx(screen_uv.x), dFdy(screen_uv.y));
	vec2 pixel = screen_uv / vec2(abs(step_uv.x) > 1e-7 ? step_uv.x : 1e-7, abs(step_uv.y) > 1e-7 ? step_uv.y : 1e-7);
	float block = max(pixel_size, 1.0);
	vec2 cell = floor(pixel / block);
	vec2 offset = (cell + 0.5) * block - pixel;
	vec3 dir = normalize(sk.dir + dFdx(sk.dir) * offset.x + dFdy(sk.dir) * offset.y);
	SkyCloudHit h = skykit_clouds_hit(dir, eye, s);
	vec2 lod = skykit_clouds_lod(fwidth(h.xz) * block, s);
	float fade = h.fade * lod.y;
	if (fade <= 0.0) {
		return;
	}
	float d = skykit_clouds_density(h.xz, s, min(int(lod.x), 2));
	if (d <= 0.0) {
		return;
	}
	float threshold = mix(0.5, skykit_clouds_bayer(cell), clamp(dither, 0.0, 1.0));
	SkyKit at = sk;
	at.dir = dir;
	vec4 light = skykit_clouds_flat_light(at, s, h, d);
	float n = float(max(bands, 2)) - 1.0;
	float band = clamp(floor(light.a * n + threshold), 0.0, n) / n;
	vec3 dark = skykit_clouds_shade(sk, shade, tint);
	vec3 color = mix(dark, lit * max(light.rgb, dark), band);
	color += step(0.5, skykit_luma(skykit_clouds_flash(at, d))) * vec3(0.85, 0.9, 1.0) * skykit_flash.w;
	float soft = smoothstep(0.2, 0.6, d) * clamp(s.opacity, 0.0, 1.0) * fade;
	color = skykit_clouds_storm(color, soft);
	skykit_over(sk, color, step(threshold, soft));
}

#endif
