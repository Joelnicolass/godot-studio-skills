// SkyKit's mesh clouds: the puffs a SkyCloudPuffs3D draws in one MultiMesh. Each puff knows its
// cloud (INSTANCE_CUSTOM: where it sits in the square, its random number, its rank); here the cloud
// is carried by the wind (skykit_wind), wrapped around the square so it never runs out, and grown as
// much as the cloud deck has cloud over it (sky_deck.gdshaderinc: the same shape as the sky's clouds
// and the shadows). Lit by hand from the sky's globals (the sun, the moon, the day's colours, the
// lightning, the storm), unshaded, so it looks the same in every renderer and costs little; faded
// with a dither near the camera and at the edge of the square, so it stays opaque (no sorting).
//
// Colours: the globals are linear; Compatibility takes source_color uniforms and ALBEDO as sRGB, so
// they are converted there (skykit_puff_linear, skykit_puff_out).
// The dither is Jorge Jimenez's interleaved gradient noise (Next Generation Post Processing in Call
// of Duty: Advanced Warfare, SIGGRAPH 2014,
// https://www.iryoku.com/next-generation-post-processing-in-call-of-duty-advanced-warfare).

shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_back, depth_draw_opaque;

#include "res://addons/sky_kit/shaders/sky_deck.gdshaderinc"

// x, z: the middle of the square of clouds; y: the height of their bases.
uniform vec3 area_middle = vec3(0.0, 350.0, 0.0);
// The side of the square, metres.
uniform float area_size = 3000.0;
// Where the cover comes from: 0 the composer's cloud deck (its shape, cover, height and drift), 1
// this node's cover as the weather moves it, with its shape, 2 all this node's own.
uniform int cover_from = 0;
uniform float cover : hint_range(0.0, 1.0) = 0.5;
uniform float cloud_size = 900.0;
uniform float softness : hint_range(0.0, 1.0) = 0.5;
uniform float drift = 1.0;
uniform float pattern = 0.0;
// How tall and how wide a cloud is (its light goes from the base to the top).
uniform float thickness = 110.0;
uniform float cloud_width = 240.0;
// How much a puff is lit as part of its whole cloud (one round shape) instead of as a ball.
uniform float merge : hint_range(0.0, 1.0) = 0.65;
uniform float lumpiness : hint_range(0.0, 1.0) = 0.35;
uniform float flat_base : hint_range(0.0, 1.0) = 0.8;
// 0 soft, 1 toon, 2 pixel.
uniform int style = 0;
uniform vec4 color : source_color = vec4(1.0);
uniform vec4 shade : source_color = vec4(0.62, 0.68, 0.8, 1.0);
uniform float ambient = 1.0;
uniform float base_light : hint_range(0.0, 1.0) = 0.7;
uniform int bands = 3;
uniform float rim = 0.8;
uniform float storm_darkness : hint_range(0.0, 1.0) = 0.65;
uniform float pixel_size = 3.0;
// Closer than this a cloud fades out (metres), and this part of the square's edge fades it.
uniform float fade_near = 40.0;
uniform float fade_edge : hint_range(0.0, 1.0) = 0.2;

varying vec3 v_world;
varying vec3 v_normal;
varying float v_fade;
varying float v_height;

vec3 skykit_puff_linear(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
#else
	return c;
#endif
}

vec3 skykit_puff_out(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	c = max(c, vec3(0.0));
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308)));
#else
	return c;
#endif
}

float skykit_puff_dither(vec2 pixel) {
	return fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
}

// A 4 x 4 Bayer threshold, 0 to 1.
float skykit_puff_bayer(vec2 pixel) {
	ivec2 p = ivec2(mod(pixel, 4.0));
	int index = p.x + p.y * 4;
	float table[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (table[index] + 0.5) / 16.0;
}

bool skykit_puff_deck() {
	return cover_from == 0 && skykit_deck.x > 0.0;
}

void vertex() {
	vec2 spot = INSTANCE_CUSTOM.xy;
	float chance = INSTANCE_CUSTOM.z;
	float rank = INSTANCE_CUSTOM.w;
	bool deck = skykit_puff_deck();
	float carried_by = deck ? skykit_deck_shape.x : drift;
	float half_side = area_size * 0.5;
	vec2 moved = spot + skykit_wind.xy * carried_by - area_middle.xz + half_side;
	vec2 cloud_xz = area_middle.xz + mod(moved, area_size) - half_side;
	float base = deck ? skykit_deck.x : area_middle.y;
	float there = deck ? skykit_deck_at(cloud_xz)
			: skykit_cloud_cover(cloud_xz, cloud_size, cover_from == 1 ? -1.0 - cover : cover, softness, carried_by, pattern, 0.0);
	float grow = smoothstep(rank * 0.8, rank * 0.8 + 0.2, there);
	vec2 off_middle = abs(cloud_xz - area_middle.xz) / max(half_side, 1.0);
	v_fade = 1.0 - smoothstep(1.0 - fade_edge, 1.0, max(off_middle.x, off_middle.y));
	// The puff, around its own middle (the instance's origin), with lumps that stay with it.
	vec3 middle = MODEL_MATRIX[3].xyz;
	float radius = length(MODEL_MATRIX[0].xyz);
	vec3 normal = normalize(NORMAL);
	vec3 round = (VERTEX - middle) / max(radius, 0.001);
	// Its lumps roll slowly as the clouds change shape (skykit_evolution, never wrapped: a wrap would
	// jump).
	float rolled = skykit_evolution / 90.0;
	float lump = skykit_noise3(round * 1.7 + vec3(chance * 41.3, rank * 13.7 - rolled, chance * 7.9)) * 2.0 - 1.0;
	vec3 puff = (round + normal * lump * lumpiness * 0.45) * radius;
	vec3 world = vec3(cloud_xz.x, base, cloud_xz.y) + middle * mix(0.75, 1.0, grow) + puff * grow;
	float under = base - world.y;
	if (under > 0.0) {
		world.y = base - under * (1.0 - flat_base);
	}
	// The cloud as one round shape (an ellipsoid over its base): the puffs share its light, so their
	// seams do not show.
	vec3 radii = vec3(cloud_width * 0.5, max(thickness, 1.0), cloud_width * 0.5);
	vec3 from_middle = (world - vec3(cloud_xz.x, base + thickness * 0.3, cloud_xz.y)) / radii;
	vec3 whole = normalize(from_middle / radii + vec3(0.0, 1e-6, 0.0));
	normal = normalize(mix(normal, whole, merge));
	VERTEX = world;
	NORMAL = normal;
	v_world = world;
	v_normal = normal;
	v_height = clamp((world.y - base) / max(thickness, 1.0), 0.0, 1.0);
}

void fragment() {
	float near = smoothstep(fade_near * 0.35, fade_near, distance(v_world, CAMERA_POSITION_WORLD));
	float shown = v_fade * near;
	if (shown < 1.0 && shown <= skykit_puff_dither(FRAGCOORD.xy)) {
		discard;
	}
	vec3 n = normalize(v_normal);
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - v_world);
	float sun_side = clamp(dot(n, skykit_sun.xyz) * 0.5 + 0.5, 0.0, 1.0);
	float moon_side = clamp(dot(n, skykit_moon.xyz) * 0.5 + 0.5, 0.0, 1.0);
	float step_at = 0.5;
	if (style == 2) {
		// A narrow dithered seam between two bands, not a dither over the whole cloud.
		step_at = 0.5 + (skykit_puff_bayer(floor(FRAGCOORD.xy / max(pixel_size, 1.0))) - 0.5) * 0.5;
	}
	if (style != 0) {
		float levels = float(max(bands, 2) - 1);
		sun_side = clamp(floor(sun_side * levels + step_at) / levels, 0.0, 1.0);
		moon_side = clamp(floor(moon_side * levels + step_at) / levels, 0.0, 1.0);
	} else {
		sun_side = sun_side * sun_side * (3.0 - 2.0 * sun_side);
	}
	vec3 sun = skykit_sun_color.rgb * clamp(skykit_sun.w, 0.0, 8.0) * smoothstep(-0.05, 0.05, skykit_sun.y);
	vec3 moon = skykit_moon_color.rgb * clamp(skykit_moon.w, 0.0, 8.0) * smoothstep(-0.05, 0.05, skykit_moon.y);
	// The sky lights the shaded side, half its colour: a cloud's shadow is grey with a little blue.
	vec3 sky = mix(skykit_day_horizon.rgb, skykit_day_top.rgb, n.y * 0.5 + 0.5);
	sky = mix(vec3(dot(sky, vec3(0.2126, 0.7152, 0.0722))), sky, 0.5) * 1.6;
	float lift = mix(base_light, 1.0, v_height);
	vec3 albedo = skykit_puff_linear(color.rgb) * mix(1.0, 1.0 - storm_darkness, clamp(skykit_weather.y, 0.0, 1.0));
	vec3 light = sun * sun_side + moon * moon_side + sky * skykit_puff_linear(shade.rgb) * ambient;
	// A bright edge between the eye and the sun (a silver lining) and a glow toward it.
	float edge = pow(1.0 - clamp(dot(n, to_eye), 0.0, 1.0), 4.0);
	float toward = pow(clamp(dot(-to_eye, skykit_sun.xyz), 0.0, 1.0), 8.0);
	if (style != 0) {
		edge = step(0.7, edge);
	}
	light += sun * rim * edge * (0.05 + 1.95 * toward);
	// The lightning lights it from where it struck (skykit_flash.xyz is 1 + its distance in km long).
	vec3 flash_dir = normalize(skykit_flash.xyz);
	light += vec3(0.75, 0.8, 1.0) * skykit_flash.w * (0.6 + 0.4 * dot(n, flash_dir)) * 2.0;
	ALBEDO = skykit_puff_out(albedo * light * lift);
}
