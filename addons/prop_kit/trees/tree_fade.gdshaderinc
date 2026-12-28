// How the parts of a tree take over from each other with the distance, without a jump: around each limit both are drawn,
// each one on the pixels that the other leaves.

// Up to how far each level is drawn, in meters: near and middle. Farther there are pictures. As it comes, only the first
// level is ever drawn.
uniform vec2 levels_m = vec2(1e6);
// How many meters it takes to go from one to the next.
uniform float overlap_m : hint_range(0.5, 10.0, 0.5) = 4.0;

// How much of a level is there, from 0 to 1, and how much of it left already. `first` and `last` are the limits it goes
// between, as the model has them written: 0 is right here, 2 where the pictures start.
vec2 level_share(float first, float last, float away) {
	int from = int(first + 0.5);
	int to = int(last + 0.5);
	float come = from == 0 ? 1.0 : clamp((away - levels_m[from - 1]) / overlap_m + 0.5, 0.0, 1.0);
	return vec2(come, clamp((away - levels_m[to - 1]) / overlap_m + 0.5, 0.0, 1.0));
}

// What the smoothing over time (TAA, FSR 2, MetalFX) does in this frame: it moves the camera by a part of a pixel,
// another one each frame, and that part is the number, spread between 0 and 1. Without that smoothing it is always the
// same. TIME would change too, but a shader that names it makes Forward+ work out its vertices twice, moving or not.
float frame_turn(mat4 projection, vec2 size) {
	return (projection[2].x * projection[2].w + projection[3].x * projection[3].w) * size.x * 0.5;
}

// A number from 0 to 1 for each pixel, as spread as they can be. With smoothing over time it is another one each frame,
// and the smoothing makes one even picture of all of them.
float pixel_turn(vec2 pixel, float frame) {
	return fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))) + frame);
}

// Whether this pixel is of another level. `frame` is the frame_turn(). Discard at the end of fragment(): in Compatibility,
// what dFdx() and texture() give next to a pixel that was already discarded is not right.
bool is_other_level(vec2 share, vec2 pixel, float frame) {
	if (share.x >= 1.0 && share.y <= 0.0) {
		return false;
	}
	float turn = pixel_turn(pixel, frame);
	return turn >= share.x || turn < share.y;
}
