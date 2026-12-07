// A SkyCloudBuffer's march: its first 2D viewport, half its buffer's size each way. Each pixel marches
// the ray through one pixel of its 2 x 2 block of the buffer (skykit_buffer_offset, a different one
// each frame), with every deck. A SkyCloudBuffer writes the shader that includes this, with its
// decks' uniforms (prefix "cloud_", "cloud_2_" and on), and sets these each frame.

#ifndef SKYKIT_CLOUD_BUFFER_MARCH
#define SKYKIT_CLOUD_BUFFER_MARCH

#include "res://addons/sky_kit/shaders/layers/sky_volumetric.gdshaderinc"
#define SKYKIT_CLOUD_BUFFER_DRAWS
#include "res://addons/sky_kit/shaders/sky_cloud_buffer.gdshaderinc"

// The camera: its projection's inverse, its rotation, where it is.
uniform mat4 skykit_buffer_inv_projection;
uniform mat3 skykit_buffer_basis;
uniform vec3 skykit_buffer_camera;
// The buffer's pixels and the march's.
uniform vec2 skykit_buffer_size = vec2(1.0);
uniform vec2 skykit_buffer_march_size = vec2(1.0);
// Which pixel of each 2 x 2 block of the buffer is marched this frame.
uniform vec2 skykit_buffer_offset;
// The frame's number: each frame's steps start elsewhere.
uniform float skykit_buffer_frame;

// The ray this pixel of the march takes (`uv` its own, 0 to 1): `dir` unit length, `jitter` where its
// steps start, `pixel_angle` how wide a pixel of the buffer is, in radians.
void skykit_cloud_buffer_ray(vec2 uv, out vec3 dir, out float jitter, out float pixel_angle) {
	vec2 cell = floor(uv * skykit_buffer_march_size);
	vec2 pixel = cell * 2.0 + skykit_buffer_offset + 0.5;
	dir = skykit_cloud_buffer_dir(pixel / skykit_buffer_size, skykit_buffer_inv_projection, skykit_buffer_basis);
	// Blue noise moved by the golden ratio each frame: the frames the buffer keeps cover the step
	// evenly.
	jitter = fract(skykit_blue_noise_at(cell + 0.5) + skykit_buffer_frame * 0.618034);
	pixel_angle = 2.0 * abs(skykit_buffer_inv_projection[1][1]) / max(skykit_buffer_size.y, 1.0);
}

#endif
