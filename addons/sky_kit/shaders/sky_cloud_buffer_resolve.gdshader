// A SkyCloudBuffer's buffer: what its march (one pixel in four) found this frame, laid over what it
// held the frames before. Each pixel finds where its clouds were on the screen a frame ago (from
// how far they are: where the ray enters the decks) and takes what the buffer held there, kept
// within what the march found around it this frame (so a cloud that moved or a turn leaves no
// trail); a pixel marched this frame takes `blend` of its new light. Where it held nothing yet (a
// start, a cut, the edge a turn brings in) it shows the march, smoothed.
shader_type canvas_item;
render_mode blend_disabled;

#define SKYKIT_CLOUD_BUFFER_DRAWS
#include "res://addons/sky_kit/shaders/sky_cloud_buffer.gdshaderinc"

uniform sampler2D march : filter_linear, repeat_disable;
uniform sampler2D history : filter_linear, repeat_disable;
uniform mat4 inv_projection;
uniform mat3 basis;
uniform vec3 camera;
// From the world to the screen a frame ago (projection times view, with the camera's place).
uniform mat4 previous_view_projection;
uniform vec2 size = vec2(1.0);
uniform vec2 march_size = vec2(1.0);
uniform vec2 offset;
// False until the buffer has frames to keep (a start, a cut).
uniform bool history_on = false;
uniform float blend = 0.35;
// The lowest bottom and the highest top of the decks, in metres.
uniform vec2 slab = vec2(1500.0, 4500.0);

vec4 marched_at(ivec2 cell) {
	return skykit_cloud_buffer_decode(texelFetch(march, clamp(cell, ivec2(0), ivec2(march_size) - 1), 0));
}

// How far the clouds a ray shows are: where it enters the decks (flat: close enough over one
// frame's move), 1 km while the camera is inside them, far away where it never meets them.
float cloud_distance(vec3 dir) {
	float d = 60000.0;
	if (camera.y < slab.x) {
		d = dir.y > 0.01 ? (slab.x - camera.y) / dir.y : d;
	} else if (camera.y > slab.y) {
		d = dir.y < -0.01 ? (camera.y - slab.y) / -dir.y : d;
	} else {
		d = 1000.0;
	}
	return clamp(d, 500.0, 60000.0);
}

void fragment() {
	ivec2 pixel = ivec2(floor(UV * size));
	ivec2 cell = pixel / 2;
	vec4 fresh = marched_at(cell);
	bool marched_now = all(equal(pixel - cell * 2, ivec2(offset)));
	vec4 clouds = skykit_cloud_buffer_sample(march, UV);
	if (history_on) {
		vec3 dir = skykit_cloud_buffer_dir((vec2(pixel) + 0.5) / size, inv_projection, basis);
		vec4 then = previous_view_projection * vec4(camera + dir * cloud_distance(dir), 1.0);
		vec2 was = vec2(then.x / then.w * 0.5 + 0.5, 0.5 - then.y / then.w * 0.5);
		if (then.w > 0.0 && all(greaterThanEqual(was, vec2(0.0))) && all(lessThanEqual(was, vec2(1.0)))) {
			// Kept within what the march found around it, and within a standard deviation of its mean:
			// where the clouds change fast, an edge's old place falls out and does not linger (variance
			// clipping, M. Salvi, "An Excursion in Temporal Supersampling", GDC 2016,
			// https://developer.download.nvidia.com/gameworks/events/GDC2016/msalvi_temporal_supersampling.pdf).
			vec4 low = fresh;
			vec4 high = fresh;
			vec4 sum = vec4(0.0);
			vec4 squares = vec4(0.0);
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec4 near = marched_at(cell + ivec2(x, y));
					low = min(low, near);
					high = max(high, near);
					sum += near;
					squares += near * near;
				}
			}
			vec4 mean = sum / 9.0;
			vec4 spread = sqrt(max(squares / 9.0 - mean * mean, vec4(0.0)));
			low = max(low, mean - spread);
			high = min(high, mean + spread);
			vec4 kept = clamp(skykit_cloud_buffer_sample(history, was), low, high);
			clouds = marched_now ? mix(kept, fresh, blend) : kept;
		} else if (marched_now) {
			clouds = fresh;
		}
	}
	COLOR = skykit_cloud_buffer_encode(clouds);
}
