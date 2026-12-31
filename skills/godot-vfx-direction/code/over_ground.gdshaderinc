// An effect that is half buried: the ground does not cut it in a straight line, and everything else in front still hides
// it. For the shader of its sheet, which stops testing the depth and compares by hand. Copy it into the game.
//
//     render_mode unshaded, depth_draw_never, depth_test_disabled;
//     uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
//     uniform vec4 ground = vec4(0.0, 1.0, 0.0, 0.0);  // Which way it faces, and how high it is along that.
//
//     ALPHA *= over_ground(depth, SCREEN_UV, -VERTEX.z, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, ground);
//
// On a slope, `ground` is the plane under the effect: vec4(normal, dot(normal, a point of it)).

// What stands this high over the ground, in metres, is taken as the ground: all of it, and none of it.
const float GROUND_ALL = 0.25;
const float GROUND_NONE = 0.45;
// What is closer to the camera than this always hides it: the hands, the weapon.
const float HELD_M = 1.0;

// How much of the point is seen, 0 to 1. `away`: how far in front of the camera it is, in metres.
float over_ground(sampler2D depth, vec2 screen_uv, float away, mat4 to_view, mat4 to_world, vec4 ground) {
	vec3 ndc = vec3(screen_uv * 2.0 - 1.0, textureLod(depth, screen_uv, 0.0).r);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc.z = ndc.z * 2.0 - 1.0;
#endif
	vec4 there = to_view * vec4(ndc, 1.0);
	there.xyz /= there.w;
	float is_behind = smoothstep(-0.06, 0.06, -there.z - away);
	float height = dot((to_world * vec4(there.xyz, 1.0)).xyz, ground.xyz) - ground.w;
	float is_ground = (1.0 - smoothstep(GROUND_ALL, GROUND_NONE, height)) * step(HELD_M, -there.z);
	return max(is_behind, is_ground);
}
