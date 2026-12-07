// SkyCloudPass's pass: one quad over the whole screen that reads the depth and marches the volumetric
// clouds (sky_volumetric.gdshaderinc) from the camera to what each pixel shows, so they stand in
// front of the world: mountains in the clouds, a plane flying through them. The sky draws them over
// its background; this draws them over the rest, with the same numbers, so the two meet.
//
// A SkyCloudPass writes the shader that includes this: its uniforms are its SkyVolumetric decks' own
// (prefix "cloud_", "cloud_2_" and on), and fragment() lays skykit_cloud_pass() of each deck under
// the ones before it (skykit_volume_under), in the order the ray meets them, until the pixel is
// covered. Where the surface is past every deck a SkyCloudBuffer holds the same clouds: one read
// (sky_cloud_buffer.gdshaderinc) instead of the march.
//
// Depth, as measured in Godot 4.7.2: every renderer uses reverse Z and clears depth to 0 where
// nothing was drawn (the sky); Forward+ and Mobile keep NDC depth in 0..1, Compatibility in -1..1.
// The colour leaves unpremultiplied (blend_mix), as Compatibility tonemaps each material's own.

#ifndef SKYKIT_CLOUD_PASS
#define SKYKIT_CLOUD_PASS

#include "res://addons/sky_kit/shaders/sky_common.gdshaderinc"
#include "res://addons/sky_kit/shaders/layers/sky_volumetric.gdshaderinc"
#include "res://addons/sky_kit/shaders/sky_cloud_buffer.gdshaderinc"

uniform sampler2D skykit_cloud_pass_depth : hint_depth_texture, filter_nearest, repeat_disable;
// Steps along each view ray, and toward the light (the pass's own: it marches every pixel).
uniform int skykit_cloud_pass_steps = 64;
uniform int skykit_cloud_pass_light_steps = 3;
uniform int skykit_cloud_pass_compatibility_steps = 16;
// Each frame starts the steps elsewhere, for TAA or FSR 2 to average (SkyCloudPass.vary_each_frame).
uniform bool skykit_cloud_pass_vary = false;
// A SkyCloudBuffer holds these same decks: read it where the surface is past them.
uniform bool skykit_cloud_pass_buffer = false;

// The ray through uv to what the pixel shows: `camera` where it starts, `dir` its direction (unit
// length), `reach` how far the surface is. False where the pixel shows the sky (the sky draws its
// own clouds).
bool skykit_cloud_pass_ray(vec2 uv, mat4 inv_projection, mat4 inv_view, out vec3 camera, out vec3 dir, out float reach) {
	camera = inv_view[3].xyz;
	dir = vec3(0.0, 0.0, -1.0);
	reach = 0.0;
	float raw = texture(skykit_cloud_pass_depth, uv).r;
	if (raw <= 1e-7) {
		return false;
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 ndc = vec4(uv * 2.0 - 1.0, raw * 2.0 - 1.0, 1.0);
#else
	vec4 ndc = vec4(uv * 2.0 - 1.0, raw, 1.0);
#endif
	vec4 view = inv_projection * ndc;
	vec3 toward = (inv_view * vec4(view.xyz / view.w, 1.0)).xyz - camera;
	reach = length(toward);
	if (reach <= 0.0) {
		return false;
	}
	dir = toward / reach;
	return true;
}

// What ALBEDO gets for linear light. Compatibility takes a spatial shader's ALBEDO as sRGB (and
// tonemaps each material's colour), so the light is encoded there; Forward+ and Mobile take it as it
// is. Without it the clouds over the world would be darker on the web, a thick one almost black.
vec3 skykit_cloud_pass_albedo(vec3 light) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	light = max(light, vec3(0.0));
	return mix(1.055 * pow(light, vec3(1.0 / 2.4)) - 0.055, light * 12.92, lessThan(light, vec3(0.0031308)));
#else
	return light;
#endif
}

// Where the surface is along the ray, for one deck: 0 the ray meets none of the deck (nothing of it
// shows, and a SkyCloudBuffer holds none), 1 the surface is past all of it (the buffer holds just
// what shows), 2 otherwise (it has to be marched up to the surface). Rain is marched: the buffer's
// rain falls on to the ground, past a mountain.
int skykit_cloud_pass_where(vec3 camera, vec3 dir, float reach, SkyVolume v) {
	vec2 span = skykit_volume_span(camera, dir, v, v.far);
	float mid = mix(v.bottom, v.top, 0.3);
	float cross = skykit_volume_cross(camera, dir, mid);
	bool beyond = cross >= v.far * 0.8 && !(camera.y < mid && skykit_volume_meets_ground(camera, dir));
	if (span.y <= span.x && !beyond) {
		return 0;
	}
	if (v.rain > 0.0 || skykit_weather.y > 0.0) {
		return 2;
	}
	float last = beyond ? max(span.y, cross) : span.y;
	return reach > last ? 1 : 2;
}

// One deck between the camera and the surface along the ray (skykit_cloud_pass_ray): rgb the light
// it sends back (linear, premultiplied), a how much it covers. `pixel` FRAGCOORD.xy, `viewport`
// VIEWPORT_SIZE, `time` the shader's TIME (it moves the grain each frame when skykit_cloud_pass_vary
// is on).
vec4 skykit_cloud_pass(vec3 camera, vec3 dir, float reach, vec2 pixel, vec2 viewport, float time, mat4 inv_projection, sampler3D noise, SkyVolume v) {
	// How wide a pixel is, in radians (inv_projection[1][1] is the tangent of half the field of view).
	float pixel_angle = 2.0 * abs(inv_projection[1][1]) / max(viewport.y, 1.0);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	v.steps = skykit_cloud_pass_compatibility_steps;
#else
	v.steps = skykit_cloud_pass_steps;
#endif
	v.light_steps = skykit_cloud_pass_light_steps;
	// Each pixel starts its steps elsewhere (blue noise: a fine, even grain where the steps would show
	// as stripes). Varied, the start moves by the golden ratio about every frame at 60 fps, so frames
	// averaged cover the step evenly (counted in rounds of 1,024 frames, so a long session keeps the
	// sequence exact).
	float jitter = skykit_blue_noise_at(pixel);
	if (skykit_cloud_pass_vary) {
		jitter = fract(jitter + fract(mod(floor(time * 60.0), 1024.0) * 0.618034));
	}
	return skykit_volume_clouds(camera, dir, reach, jitter, pixel_angle, noise, v);
}

#endif
