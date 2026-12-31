// Hot air: what is behind a flame trembles and splits into colours. For the shader of a flame's own sheet (spatial,
// unshaded, depth_draw_never), which already knows how hot each point is. Copy it into the game.
//
//     uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
//     vec3 behind = through_heat(screen, SCREEN_UV, bend, split, VIEWPORT_SIZE);
//     vec3 flame = color * energy * mix(0.3, 1.0, room_for_light(screen, SCREEN_UV));
//
// The screen texture has nothing transparent in it (other flames, embers, rain): only a filter over the whole screen
// bends those, such as FilterKit's ScreenWarp3D.

// `bend`: which way and how far, in heights of the screen (0.02 shows, 0.1 is a lot). It comes from a noise that rises,
// times the heat of the point. `split`: 0 keeps the colours together, 1 opens them as far as they bend.
vec3 through_heat(sampler2D screen, vec2 uv, vec2 bend, float split, vec2 size) {
	bend.x *= size.y / size.x;
	return vec3(
		textureLod(screen, uv + bend * (1.0 + split), 0.0).r,
		textureLod(screen, uv + bend, 0.0).g,
		textureLod(screen, uv + bend * (1.0 - split), 0.0).b
	);
}

// 1 over something dark and 0 over something bright (mist with a light behind it, a sky), where light adds up and burns
// out. The two limits are a dark scene's: measure yours.
float room_for_light(sampler2D screen, vec2 uv) {
	return 1.0 - smoothstep(0.02, 0.2, dot(textureLod(screen, uv, 5.0).rgb, vec3(0.3, 0.6, 0.1)));
}
