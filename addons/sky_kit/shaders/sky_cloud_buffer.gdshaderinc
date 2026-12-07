// SkyCloudBuffer's clouds: the volumetric clouds (sky_volumetric.gdshaderinc) of the whole view, as
// a SkyCloudBuffer keeps them in a buffer, read back by direction. The sky lays them instead of
// marching its decks, and a SkyCloudPass reads them where the world is past every deck. Without a
// SkyCloudBuffer (skykit_cloud_buffer_at.w 0) every reader marches as before.
//
// The buffer is drawn in three 2D viewports: one marches a pixel in four of it each frame (a 2 x 2
// block takes 4 frames, each frame's steps starting elsewhere), one lays those over the frames
// before (reprojected to where the camera looks now, held within what the new pixels around allow),
// one keeps a copy for the next frame. A. Schneider, "The Real-time Volumetric Cloudscapes of
// Horizon Zero Dawn", SIGGRAPH 2015 (temporal reprojection, https://advances.realtimerendering.com/s2015/);
// B. Karis, "High Quality Temporal Supersampling", SIGGRAPH 2014 (the neighbourhood clamp,
// https://advances.realtimerendering.com/s2014/).

#ifndef SKYKIT_CLOUD_BUFFER
#define SKYKIT_CLOUD_BUFFER

// The shaders that draw the buffer define SKYKIT_CLOUD_BUFFER_DRAWS before including this: they get
// the helpers without the buffer (a declared sampler is bound even unused, and a viewport cannot
// read the texture it draws).
#ifndef SKYKIT_CLOUD_BUFFER_DRAWS
// The buffer (a SkyCloudBuffer points it at its texture): rgb the clouds' light, premultiplied, a
// how much they cover, as skykit_cloud_buffer_encode() keeps them.
global uniform sampler2D skykit_cloud_buffer : filter_linear, repeat_disable;
// The view it holds: its camera's projection times the camera's rotation (no translation), so a
// direction finds its pixel.
global uniform mat4 skykit_cloud_buffer_view;
// xyz: where its camera was, in metres. w: 1 while it holds clouds.
global uniform vec4 skykit_cloud_buffer_at;
#endif

// The light, up to 8, as the buffer keeps it: as it is in Forward+ and Mobile (16-bit floats); in
// Compatibility its square root over 8, so an 8-bit target (the web's, without float targets)
// keeps the dark bases and the bright tops.
vec4 skykit_cloud_buffer_encode(vec4 clouds) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return vec4(sqrt(clamp(clouds.rgb / 8.0, 0.0, 1.0)), clamp(clouds.a, 0.0, 1.0));
#else
	return clouds;
#endif
}

vec4 skykit_cloud_buffer_decode(vec4 kept) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return vec4(kept.rgb * kept.rgb * 8.0, kept.a);
#else
	return kept;
#endif
}

// The light at `uv` of a texture kept as skykit_cloud_buffer_encode() keeps it, between its four
// nearest texels. In Compatibility they are decoded before they are mixed: mixing the kept square
// roots would darken every edge a little.
vec4 skykit_cloud_buffer_sample(sampler2D kept, vec2 uv) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ivec2 last = textureSize(kept, 0) - 1;
	vec2 at = uv * vec2(last + 1) - 0.5;
	ivec2 base = ivec2(floor(at));
	vec2 f = at - floor(at);
	vec4 a = skykit_cloud_buffer_decode(texelFetch(kept, clamp(base, ivec2(0), last), 0));
	vec4 b = skykit_cloud_buffer_decode(texelFetch(kept, clamp(base + ivec2(1, 0), ivec2(0), last), 0));
	vec4 c = skykit_cloud_buffer_decode(texelFetch(kept, clamp(base + ivec2(0, 1), ivec2(0), last), 0));
	vec4 d = skykit_cloud_buffer_decode(texelFetch(kept, clamp(base + ivec2(1, 1), ivec2(0), last), 0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
#else
	return textureLod(kept, uv, 0.0);
#endif
}

#ifndef SKYKIT_CLOUD_BUFFER_DRAWS
// Whether the buffer holds the clouds seen from `camera` (a reader's own camera: within 50 m of the
// buffer's, so a second camera elsewhere marches its own).
bool skykit_cloud_buffer_on(vec3 camera) {
	return skykit_cloud_buffer_at.w > 0.5 && distance(camera, skykit_cloud_buffer_at.xyz) < 50.0;
}

// The clouds along `dir` (unit length, world) as the buffer holds them, seen from `camera`; false
// where it does not hold them (no buffer, another camera, `dir` out of its view).
bool skykit_cloud_buffer_read(vec3 dir, vec3 camera, out vec4 clouds) {
	clouds = vec4(0.0);
	if (!skykit_cloud_buffer_on(camera)) {
		return false;
	}
	vec4 clip = skykit_cloud_buffer_view * vec4(dir, 0.0);
	if (clip.w <= 1e-6) {
		return false;
	}
	vec2 uv = vec2(clip.x / clip.w * 0.5 + 0.5, 0.5 - clip.y / clip.w * 0.5);
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return false;
	}
	clouds = skykit_cloud_buffer_sample(skykit_cloud_buffer, uv);
	return true;
}
#endif

// The direction (unit length, world) through `uv` (0 to 1 from the top left) of a view:
// `inv_projection` its projection's inverse, `basis` its camera's rotation.
vec3 skykit_cloud_buffer_dir(vec2 uv, mat4 inv_projection, mat3 basis) {
	vec4 view = inv_projection * vec4(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0, 0.5, 1.0);
	return normalize(basis * (view.xyz / view.w));
}

#endif
