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

// Whether the viewport smooths over time (TAA, FSR 2, MetalFX): PropTree3D writes it.
uniform bool smooth_over_time = false;

// A number from 0 to 1 for each pixel, as spread as they can be. With smoothing over time it is another one each frame,
// and the smoothing makes one even picture of all of them.
float pixel_turn(vec2 pixel, float time) {
	pixel = floor(pixel) + (smooth_over_time ? 5.588238 * mod(floor(time * 60.0), 64.0) : 0.0);
	return fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
}

// Whether this pixel is of another level.
bool is_other_level(vec2 share, vec2 pixel, float time) {
	if (share.x >= 1.0 && share.y <= 0.0) {
		return false;
	}
	float turn = pixel_turn(pixel, time);
	return turn >= share.x || turn < share.y;
}
