// SkyKit's cloud deck: how much cloud there is over each point of the world, the same function for
// the sky's clouds, the volumetric clouds, mesh clouds and the shadows on the ground, so a shadow
// falls under its cloud. A deck is a layer of clouds at a height; the wind carries it
// (skykit_wind, written by a SkyComposer), its clouds change shape as it goes (skykit_evolution)
// and the weather moves its cover (skykit_weather).
//
// skykit_cloud_cover() takes a layer's own values (a sky layer's uniforms); skykit_deck_at() takes the
// deck that casts shadows (the globals a SkyComposer writes from its recipe).

#ifndef SKYKIT_DECK
#define SKYKIT_DECK

#include "res://addons/sky_kit/shaders/sky_globals.gdshaderinc"
#include "res://addons/sky_kit/shaders/sky_noise.gdshaderinc"

// A deck's cover is `cover` 0 to 1, its own, or negative (-1 - its own): its own as the weather
// moves it (skykit_weather.x: 0.5 leaves it as it is, 0 clears it, 1 covers the sky).

// The deck's own cover, 0 to 1, before the weather.
float skykit_cover_own(float cover) {
	return cover < 0.0 ? clamp(-1.0 - cover, 0.0, 1.0) : cover;
}

// A cover `c` (0 to 1) as the weather moves it.
float skykit_cover_weathered(float c) {
	float weather = clamp(skykit_weather.x, 0.0, 1.0);
	return weather < 0.5 ? c * weather * 2.0 : mix(c, 1.0, weather * 2.0 - 1.0);
}

// The cover a deck shows: its own, moved by the weather when negative.
float skykit_cover_of(float cover) {
	return cover < 0.0 ? skykit_cover_weathered(skykit_cover_own(cover)) : cover;
}

// The same kind of cover as `cover` (its own, or moved by the weather) with `own` in its place.
float skykit_cover_like(float cover, float own) {
	return cover < 0.0 ? -1.0 - own : own;
}

// One tile of the cover map is this many clouds across.
const float SKYKIT_COVER_TILE = 64.0;
// How fast the clouds change shape: the cover map's two reads (skykit_cloud_shape) slide apart by
// this many clouds a second of skykit_evolution, so a cloud becomes another in about two minutes.
const float SKYKIT_EVOLVE_CLOUDS = 1.0 / 240.0;

// The cover map at `uv` (tiles), smooth between its texels: the texel's own coordinate bent by a
// quintic curve, so the bilinear filter leaves no creases or diamonds between texels (I. Quilez,
// "Improved texture interpolation", https://iquilezles.org/articles/texture/). One fetch.
float skykit_cover_map_at(vec2 uv) {
	vec2 size = vec2(textureSize(skykit_cover_map, 0));
	vec2 x = uv * size + 0.5;
	vec2 i = floor(x);
	vec2 f = x - i;
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return textureLod(skykit_cover_map, (i + f - 0.5) / size, 0.0).r;
}

// Two values spread evenly from 0 to 1, as one: their mean, spread evenly again (the mean of two is
// spread as a triangle; this is its cumulative share).
float skykit_cover_blend(float a, float b) {
	float m = 0.5 * (a + b);
	return m < 0.5 ? 2.0 * m * m : 1.0 - 2.0 * (1.0 - m) * (1.0 - m);
}

// How far the cover map's two reads have slid apart, in the map's own units (a tile is 1).
vec2 skykit_cloud_slide() {
	return fract(vec2(0.5, -0.5) * skykit_evolution * SKYKIT_EVOLVE_CLOUDS / SKYKIT_COVER_TILE);
}

// The clouds' shape at a place in the map (in clouds), its values spread evenly from 0 to 1: the map
// read twice, the two reads sliding apart along a diagonal as the clouds change shape (a cloud grows
// where the two meet high and melts where they part). The diagonal keeps them at least 22 clouds
// apart in the map that tiles, never over each other. `lod`: the map's mipmap level (negative: the
// finest, smoothed).
float skykit_cloud_shape(vec2 place, float lod) {
	vec2 uv = place / SKYKIT_COVER_TILE;
	vec2 slide = skykit_cloud_slide();
	if (lod < 0.0) {
		return skykit_cover_blend(skykit_cover_map_at(uv + slide), skykit_cover_map_at(uv - slide + vec2(0.5, 0.0)));
	}
	return skykit_cover_blend(textureLod(skykit_cover_map, uv + slide, lod).r, textureLod(skykit_cover_map, uv - slide + vec2(0.5, 0.0), lod).r);
}

// Where a point (world x and z) is in a deck's cover map, in clouds (the map is SKYKIT_COVER_TILE
// clouds across): `size` metres per cloud, `drift` how fast the wind carries it, `pattern` another
// layout.
vec2 skykit_cloud_place(vec2 world_xz, float size, float drift, float pattern) {
	return (world_xz - skykit_wind.xy * drift) / max(size, 1.0) + vec2(pattern * 37.1, pattern * 11.3);
}

// The cover at a place in the map: `cover` (negative: moved by the weather), changed by `variation`
// 0 to 1 (banks of clouds and clear spells, each about 4 clouds across, from the same map 4 times
// bigger: more cover over its high parts, less over its low ones; they pass slowly over the deck as
// its clouds change shape). `lod` reads the banks at a coarser level (0: the finest, smoothed).
float skykit_cloud_cover_here(vec2 place, float cover, float variation, float lod) {
	float c = skykit_cover_own(cover);
	if (variation > 0.0) {
		vec2 moved = fract(vec2(-0.7, 1.0) * skykit_evolution * SKYKIT_EVOLVE_CLOUDS / (SKYKIT_COVER_TILE * 4.0));
		vec2 uv = place / (SKYKIT_COVER_TILE * 4.0) + vec2(0.31, 0.67) + moved;
		float banks = lod > 0.0 ? textureLod(skykit_cover_map, uv, lod).r : skykit_cover_map_at(uv);
		c = clamp(c + clamp(variation, 0.0, 1.0) * (smoothstep(0.2, 0.8, banks) * 2.0 - 1.0), 0.0, 1.0);
	}
	// The weather moves the banks too: a clear weather clears them, an overcast one fills the spells.
	return cover < 0.0 ? skykit_cover_weathered(c) : c;
}

// How wide the soft edge of a cloud is in the map's values, from `softness` 0 to 1.
float skykit_cloud_soft(float softness) {
	return 0.02 + clamp(softness, 0.0, 1.0) * 0.18;
}

// A deck's cover under a point, and how deep inside its cloud the point is: x 0 to 1 (as
// skykit_cloud_cover), y 0 at the cloud's edge and 1 at its heart (a cloud's top rises toward it: a
// dome, not a plateau). `size` metres per cloud, `cover` 0 to 1 (negative: moved by the weather) is
// the share of the sky it covers, `softness` 0 (hard edges) to 1, `drift` how fast the wind carries it,
// `pattern` another layout, `variation` 0 to 1 how much the cover changes from place to place (banks
// of clouds and clear spells, each about 4 clouds across; 0: the same cover everywhere). Three
// fetches of the cover map: the shape of the clouds, not their detail (a layer adds its own).
vec2 skykit_cloud_field(vec2 world_xz, float size, float cover, float softness, float drift, float pattern, float variation) {
	vec2 place = skykit_cloud_place(world_xz, size, drift, pattern);
	float n = skykit_cloud_shape(place, -1.0);
	float c = skykit_cloud_cover_here(place, cover, variation, 0.0);
	float soft = skykit_cloud_soft(softness);
	// The map's values are spread evenly: what is over 1 - cover covers that share of the sky.
	float edge = mix(1.0 + soft, -soft, c);
	// How deep inside: from the cloud's edge to the map's highest value, so each cloud is a dome.
	float low = edge - soft;
	return vec2(smoothstep(low, edge + soft, n), clamp((n - low) / max(1.0 - low, 0.05), 0.0, 1.0));
}

// skykit_cloud_cover seen from far, where a pixel `footprint` metres wide may hold several clouds:
// the map read at that size, turning into the share of the sky the deck covers as its clouds shrink
// under the pixel, so the deck does not shimmer toward the horizon.
float skykit_cloud_cover_far(vec2 world_xz, float footprint, float size, float cover, float softness, float drift, float pattern, float variation) {
	vec2 place = skykit_cloud_place(world_xz, size, drift, pattern);
	// The map has 8 texels per cloud.
	float lod = log2(max(footprint / max(size, 1.0) * 8.0, 1.0));
	float c = skykit_cloud_cover_here(place, cover, variation, max(lod - 2.0, 0.001));
	float n = skykit_cloud_shape(place, lod);
	float soft = skykit_cloud_soft(softness);
	float edge = mix(1.0 + soft, -soft, c);
	return mix(smoothstep(edge - soft, edge + soft, n), c, smoothstep(1.0, 4.0, lod));
}

// How much of a deck's cloud is over a point (world x and z), 0 to 1: skykit_cloud_field's x.
float skykit_cloud_cover(vec2 world_xz, float size, float cover, float softness, float drift, float pattern, float variation) {
	return skykit_cloud_field(world_xz, size, cover, softness, drift, pattern, variation).x;
}

// Squeezes world x and z along the wind by `stretch` (1: round): the clouds become streaks along it.
// Squeezed, a deck must drift `stretch` times slower to keep the wind's speed.
vec2 skykit_deck_streak(vec2 xz, float stretch) {
	if (stretch <= 1.0) {
		return xz;
	}
	vec2 along = skykit_wind.zw;
	float l = length(along);
	along = l > 1e-4 ? along / l : vec2(1.0, 0.0);
	vec2 across = vec2(-along.y, along.x);
	return along * (dot(xz, along) / stretch) + across * dot(xz, across);
}

// The deck that casts shadows: how much cloud is over a point (0 with no deck).
float skykit_deck_at(vec2 world_xz) {
	if (skykit_deck.x <= 0.0) {
		return 0.0;
	}
	float stretch = max(skykit_deck_shape.z, 1.0);
	vec2 q = skykit_deck_streak(world_xz, stretch);
	return skykit_cloud_cover(q, skykit_deck.y, skykit_deck.z, skykit_deck.w, skykit_deck_shape.x / stretch, skykit_deck_shape.y, skykit_deck_shape.w);
}

// How much of a light from `toward` (unit, up is +Y) the deck lets reach a point of the world: 1 in
// the open, less under a cloud (`darkness` 1: none). The deck is crossed where the ray toward the
// light meets its height; a point over that height (a peak, a plane over the clouds) is in the open,
// fading in over SKYKIT_DECK_OVER_M. A low light is taken as SKYKIT_DECK_LOW_LIGHT high (the rays
// project the same way).
const float SKYKIT_DECK_OVER_M = 50.0;
const float SKYKIT_DECK_LOW_LIGHT = 0.1;

float skykit_deck_light(vec3 world, vec3 toward, float darkness) {
	if (skykit_deck.x <= 0.0 || toward.y <= 0.0 || world.y >= skykit_deck.x + SKYKIT_DECK_OVER_M) {
		return 1.0;
	}
	float rise = max(skykit_deck.x - world.y, 0.0);
	vec2 at = world.xz + toward.xz / max(toward.y, SKYKIT_DECK_LOW_LIGHT) * rise;
	float under = 1.0 - smoothstep(skykit_deck.x, skykit_deck.x + SKYKIT_DECK_OVER_M, world.y);
	return 1.0 - clamp(darkness, 0.0, 1.0) * under * skykit_deck_at(at);
}

#endif
