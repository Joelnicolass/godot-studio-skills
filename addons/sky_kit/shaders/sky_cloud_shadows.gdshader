// SkyCloudShadows' pass: one quad over the whole screen that reads the depth, rebuilds where each
// pixel is in the world and darkens it where the cloud deck (sky_deck.gdshaderinc) hides the sun, so
// every material gets the clouds' shadows with no change. It only darkens: it writes black with an
// alpha (premultiplied), so it needs no copy of the screen, and runs in Forward+, Mobile and
// Compatibility (the web's). Faces turned from the sun lose less (they had little sun to lose).
//
// Measured in Godot 4.7.2: every renderer uses reverse Z and clears depth to 0 where nothing was drawn
// (the sky); Forward+ and Mobile keep NDC depth in 0..1, Compatibility in -1..1, and Compatibility's
// screen holds tonemapped, sRGB-encoded colour (a linear factor k is about k^(1 / 2.2) there).
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled,
		shadows_disabled, blend_premul_alpha;

#include "res://addons/sky_kit/shaders/sky_deck.gdshaderinc"

uniform sampler2D skykit_shadow_depth : hint_depth_texture, filter_nearest, repeat_disable;

void vertex() {
	// The quad (2 x 2) covers the whole screen, whatever the camera.
	POSITION = vec4(VERTEX.xy, 0.5, 1.0);
}

void fragment() {
	float raw = texture(skykit_shadow_depth, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw * 2.0 - 1.0, 1.0);
#else
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
#endif
	vec4 view4 = INV_PROJECTION_MATRIX * ndc;
	vec3 view = view4.xyz / view4.w;
	// The surface's facing, from the depth (taken before any branch).
	vec3 facing = normalize(cross(dFdx(view), dFdy(view)));
	facing = dot(facing, view) > 0.0 ? -facing : facing;
	vec3 world = (INV_VIEW_MATRIX * vec4(view, 1.0)).xyz;
	vec3 normal = normalize(mat3(INV_VIEW_MATRIX) * facing);
	vec3 camera = INV_VIEW_MATRIX[3].xyz;
	vec3 sun = normalize(skykit_sun.xyz);
	float on = step(1e-7, raw) * step(1e-4, skykit_sun.w) * smoothstep(0.0, 0.08, sun.y);
	float reach = skykit_shadows.y;
	float fade = reach > 0.0 ? 1.0 - smoothstep(reach * 0.6, reach, distance(world.xz, camera.xz)) : 1.0;
	float facing_sun = mix(0.35, 1.0, smoothstep(-0.1, 0.3, dot(normal, sun)));
	float darkness = clamp(skykit_shadows.x, 0.0, 1.0) * on * fade * facing_sun;
	float keep = darkness > 0.0 ? skykit_deck_light(world, sun, darkness) : 1.0;
	ALBEDO = vec3(0.0);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALPHA = 1.0 - pow(keep, 1.0 / 2.2);
#else
	ALPHA = 1.0 - keep;
#endif
}
