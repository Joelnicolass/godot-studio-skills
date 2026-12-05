// PostKit's pass: ONE full-screen quad that reads the opaque scene (the screen texture) and its
// depth and draws every effect in one go, in Forward+, Mobile and Compatibility (the web's): the
// shockwaves (rings, lens pulse) and the lens (vignette, colour fringes), a soft far depth of field,
// a radial speed blur, ambient occlusion, god rays and glare. Full-screen passes do not chain in
// Godot (they all read the same copy of the screen), so it is one pass with a switch per effect;
// each effect is a file of its own (post_*.gdshaderinc). A look (looks/*.tres) holds the numbers;
// PostStack draws a copy of it and writes post_feed.gdshaderinc's uniforms.
//
// It blends with premultiplied alpha, so what it does not bend or blur stays as it was underneath,
// transparent things drawn before it included.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled,
		shadows_disabled, blend_premul_alpha;

#include "res://addons/post_kit/shaders/post_screen.gdshaderinc"
#include "res://addons/post_kit/shaders/post_feed.gdshaderinc"
#include "res://addons/post_kit/shaders/post_display.gdshaderinc"
#include "res://addons/post_kit/shaders/post_shockwave.gdshaderinc"
#include "res://addons/post_kit/shaders/post_lens.gdshaderinc"
#include "res://addons/post_kit/shaders/post_dof.gdshaderinc"
#include "res://addons/post_kit/shaders/post_speed_blur.gdshaderinc"
#include "res://addons/post_kit/shaders/post_ao.gdshaderinc"
#include "res://addons/post_kit/shaders/post_god_rays.gdshaderinc"
#include "res://addons/post_kit/shaders/post_glare.gdshaderinc"

void vertex() {
	// The quad (2 x 2) covers the whole screen, whatever the camera.
	POSITION = vec4(VERTEX.xy, 0.5, 1.0);
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec2 aspect = vec2(px.y / px.x, 1.0);
	float noise = postkit_noise(FRAGCOORD.xy);

	// The depth effects read the picture where it really is (derivatives taken here, outside any
	// branch).
	float raw = postkit_raw_depth(SCREEN_UV);
	bool sky = postkit_is_sky(raw);
	vec3 p = postkit_view_pos(SCREEN_UV, raw, INV_PROJECTION_MATRIX);
	float depth_m = sky ? 1e6 : -p.z;
	vec3 n = normalize(cross(dFdx(p), dFdy(p)));
	n = dot(n, p) > 0.0 ? -n : n;

	// The bending effects move where the picture is read from.
	vec2 bend;
	vec2 uv = postkit_shockwave_uv(SCREEN_UV, aspect, bend);
	vec2 split = postkit_split(uv, px, bend);
	// Only where the picture moves by a visible part of a pixel is it replaced by the (opaque) screen
	// copy: elsewhere transparent things drawn before the pass stay.
	float moved_px = length((uv - SCREEN_UV) / px);
	float split_px = length(split / px);
	float bend_w = max(step(0.25, moved_px), smoothstep(0.5, 1.0, split_px));
	vec3 color = vec3(
		texture(postkit_screen, uv + split).r,
		texture(postkit_screen, uv).g,
		texture(postkit_screen, uv - split).b
	);

	float dof_w;
	vec3 blurred = postkit_dof(uv, px, depth_m, noise, INV_PROJECTION_MATRIX, dof_w);
	color = mix(color, blurred, dof_w);
	float speed_w;
	color = postkit_speed_blur(uv, aspect, color, noise, speed_w);

	float occlusion = sky ? 0.0 : postkit_ao(SCREEN_UV, px, p, n, noise, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
	float keep = (1.0 - occlusion) * postkit_vignette(SCREEN_UV, aspect);
	vec3 added = postkit_god_rays(SCREEN_UV, aspect.x, depth_m, sky, noise) + postkit_glare(uv, px, noise);
	// w: the share of the picture this pass replaces with color.
	float w = max(max(bend_w, dof_w), speed_w);

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Compatibility tonemaps and encodes what the pass writes, and its screen is already tonemapped
	// (post_display.gdshaderinc). The light is added in linear over what is there; the darkening is a
	// linear factor brought to the screen's colour (close to its 1 / 2.2 power, so it can blend with
	// what was drawn after the copy of the screen); what is written is solved back through the
	// tonemapper.
	float keep_screen = pow(max(keep, 0.0), 1.0 / 2.2);
	vec3 source = color * (w * keep_screen);
	if (dot(added, added) > 0.0) {
		vec3 under = texture(postkit_screen, SCREEN_UV).rgb;
		vec3 base = postkit_screen_to_linear(mix(under, color, w)) * keep;
		source += max(postkit_linear_to_screen(base + added) - postkit_linear_to_screen(base), vec3(0.0));
	}
	ALBEDO = dot(source, source) > 0.0 ? postkit_albedo_for(source) : vec3(0.0);
	ALPHA = 1.0 - (1.0 - w) * keep_screen;
#else
	// out = under * (1 - ALPHA) + ALBEDO: ((1 - w) * under + w * color) * keep + added.
	ALBEDO = color * w * keep + added;
	ALPHA = 1.0 - (1.0 - w) * keep;
#endif
}
