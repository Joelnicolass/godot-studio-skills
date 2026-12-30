// What every StrokeKit shader draws: a line of up to 64 places with a width, on a sheet of paper. In 3D the paper is
// the screen (heights of it from its middle, y down); in 2D it is the canvas (its own units). Every length of the
// style is in widths of the stroke, so one style looks the same on a knife and on a giant, near and far.
//
// The mesh is a grid of 16 x 16 tiles. The vertex shader lays it over what the stroke reaches, folds away the tiles
// that touch nothing and tells the rest which pieces of the line can be the nearest one there: a few. A pixel then looks
// for its own among them: a tight turn or a line that crosses itself is drawn once, with no seam where a ribbon would
// fold over itself.
//
// The colour comes out premultiplied: what glows adds to the picture, what covers hides it, and where the stroke does
// nothing nothing is written. With STROKE_AIR the picture behind is read and bent; without it, it is never read. With
// STROKE_WORLD the line comes in the world's places and each view puts it on its own paper; without it, it comes on the
// paper already (stroke_paint.gd).

const float STROKE_TILES = 16.0;
// Nearer than this to the eye (metres), the line is cut.
const float STROKE_NEAR = 0.05;
// The share of the line in which a cut opens behind the head.
const float STROKE_TIP = 0.12;
const int STROKE_TAPS = 9;

// The line: each place, and how far along it is, in widths (w). In the world, x, y and z; on the paper, x, y and how
// big a width is there, or 0 where the line is cut (it went behind the camera). How many places; where the line starts
// (a trace leaves its oldest part behind) and how long it is, in widths.
uniform vec4 line[64];
uniform int line_count = 0;
uniform float begins = 0.0;
uniform float total = 1.0;
uniform bool loops = false;

// The beat: how far the head got, how closed it is, how hard the air is pulled, and the clock of what flows.
uniform float head = 1.0;
uniform float closed = 0.0;
uniform float air = 1.0;
uniform float time = 0.0;
uniform float strength = 1.0;
uniform float pattern = 0.0;
// The wave: its middle (as the places of the line) and its radius in widths, and how far it pushes the picture now, in
// widths.
uniform vec4 wave;
uniform float wave_now = 0.0;
// How far from the line anything is drawn, and how far a cut and its light get, in widths.
uniform float reach = 1.0;
uniform float ink_reach = 1.0;
#ifdef STROKE_WORLD
// How long a width is, in metres.
uniform float width = 1.0;
#else
// What the grid covers on the paper: its least corner and its greatest.
uniform vec4 box;
#endif
// The screen holds linear light (Forward+ and Mobile, in 3D or with HDR 2D).
uniform bool linear_screen = false;

// The style.
uniform float cuts = 1.0;
uniform float thickness = 1.0;
uniform float uneven = 0.0;
uniform sampler2D profile : filter_linear, repeat_disable;
uniform float lean = 0.0;
uniform float ragged = 0.0;
uniform float ragged_size = 1.0;
uniform float wander = 0.0;
uniform float wander_size = 1.0;
uniform float wander_sharp = 0.0;
uniform bool has_fill = false;
uniform sampler2D fill : filter_linear, repeat_disable;
uniform float fill_light = 0.0;
uniform float fill_energy = 1.0;
uniform float streaks = 0.0;
uniform float streak_length = 4.0;
uniform float tail_fade = 0.0;
uniform bool has_edge = false;
uniform sampler2D edge : filter_linear, repeat_disable;
uniform float edge_energy = 1.0;
uniform float edge_width = 0.02;
uniform float edge_glow = 0.0;
uniform float edge_glow_size = 0.2;
uniform float edge_flicker = 0.0;
uniform float edge_side = 0.0;
uniform float air_reach = 0.7;
uniform float air_drag = 0.0;
uniform float air_boil = 0.0;
uniform float air_slip = 0.0;
uniform float air_part = 0.0;
uniform float air_smear = 0.0;
uniform float air_fringe = 0.0;
uniform float close_from_tail = 0.7;
uniform float dissolve = 0.0;

// Red: noise with detail. Green: the same without it, to move the picture and not shred it.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

#ifdef STROKE_AIR
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
#endif

#ifdef STROKE_WORLD
struct StrokeEye {
	mat4 to_eye;
	mat4 lens;
	float aspect;
};

// A place of the line as the eye has it.
vec4 stroke_place(int i, StrokeEye eye) {
	return vec4((eye.to_eye * vec4(line[i].xyz, 1.0)).xyz, line[i].w);
}

// Where something in front of the eye is on the paper, and how big a width is there.
vec3 stroke_on_paper(vec3 place, StrokeEye eye) {
	mat4 lens = eye.lens;
	float tall = lens[1][1];
	float x = lens[0][0] * place.x + lens[2][0] * place.z + lens[3][0];
	float y = tall * place.y + lens[2][1] * place.z + lens[3][1];
	return vec3(x * eye.aspect, -y * sign(tall), width * abs(tall)) * 0.5 / (lens[2][3] * place.z + lens[3][3]);
}

// The piece of the line between two places, on the paper: each end's place, size and distance along, and how far ahead
// of the eye it is. False when it is all behind; what goes through the eye is cut there.
bool stroke_piece(vec4 from, vec4 to, StrokeEye eye, out vec4 a, out vec4 b, out vec2 ahead) {
	ahead = -vec2(from.z, to.z) - STROKE_NEAR;
	if (ahead.x <= 0.0 && ahead.y <= 0.0) {
		return false;
	}
	float cut = ahead.x / (ahead.x - ahead.y);
	if (ahead.x < 0.0) {
		from = mix(from, to, cut);
	} else if (ahead.y < 0.0) {
		to = mix(from, to, cut);
	}
	ahead = -vec2(from.z, to.z);
	a = vec4(stroke_on_paper(from.xyz, eye), from.w);
	b = vec4(stroke_on_paper(to.xyz, eye), to.w);
	return true;
}

// The middle of the wave on the paper, and its size. A size of 0: there is none in sight.
vec3 stroke_wave(StrokeEye eye) {
	vec3 place = (eye.to_eye * vec4(wave.xyz, 1.0)).xyz;
	return wave_now != 0.0 && place.z < -STROKE_NEAR ? stroke_on_paper(place, eye) : vec3(0.0);
}
#else
struct StrokeEye {
	float unused;
};

vec4 stroke_place(int i, StrokeEye eye) {
	return line[i];
}

bool stroke_piece(vec4 from, vec4 to, StrokeEye eye, out vec4 a, out vec4 b, out vec2 ahead) {
	a = from;
	b = to;
	ahead = vec2(1.0);
	return from.z > 0.0 && to.z > 0.0;
}

vec3 stroke_wave(StrokeEye eye) {
	return wave_now != 0.0 ? wave.xyz : vec3(0.0);
}
#endif

// How wide the wave's crest is, in widths.
float stroke_crest(float radius) {
	return 0.3 + 0.12 * radius;
}

// How far `p` is from a piece, in widths.
float stroke_distance(vec2 p, vec4 a, vec4 b) {
	vec2 ab = b.xy - a.xy;
	float share = clamp(dot(p - a.xy, ab) / max(dot(ab, ab), 1e-12), 0.0, 1.0);
	return distance(p, a.xy + ab * share) / mix(a.z, b.z, share);
}

// Lays the grid over what the stroke reaches. `corner` and `middle` are the vertex and the middle of its tile in the
// grid, 0 to 1; `at` is where the vertex goes on the paper, and `part` the pieces that can be the nearest to a pixel of
// the tile (from, to). False: nothing is drawn in this tile.
bool stroke_tile(vec2 corner, vec2 middle, StrokeEye eye, out vec2 at, out vec2 part) {
	vec4 a;
	vec4 b;
	vec2 ahead;
	at = vec2(0.0);
	part = vec2(0.0);
	vec3 ripple = stroke_wave(eye);
#ifdef STROKE_WORLD
	vec2 low = vec2(1e9);
	vec2 high = vec2(-1e9);
	vec4 before = stroke_place(0, eye);
	for (int i = 1; i < line_count; i++) {
		vec4 place = stroke_place(i, eye);
		if (stroke_piece(before, place, eye, a, b, ahead)) {
			float around = reach * max(a.z, b.z);
			low = min(low, min(a.xy, b.xy) - around);
			high = max(high, max(a.xy, b.xy) + around);
		}
		before = place;
	}
	if (ripple.z > 0.0) {
		float around = (wave.w + 2.2 * stroke_crest(wave.w)) * ripple.z;
		low = min(low, ripple.xy - around);
		high = max(high, ripple.xy + around);
	}
	vec2 border = vec2(eye.aspect, 1.0) * 0.5;
	low = max(low, -border);
	high = min(high, border);
#else
	vec2 low = box.xy;
	vec2 high = box.zw;
#endif
	if (low.x >= high.x || low.y >= high.y) {
		return false;
	}
	at = mix(low, high, corner);
	vec2 here = mix(low, high, middle);
	float half_tile = length(high - low) * 0.5 / STROKE_TILES;
	float nearest = 1e9;
	float least = 1e9;
	vec4 from = stroke_place(0, eye);
	for (int i = 1; i < line_count; i++) {
		vec4 to = stroke_place(i, eye);
		if (stroke_piece(from, to, eye, a, b, ahead)) {
			nearest = min(nearest, stroke_distance(here, a, b));
			least = min(least, min(a.z, b.z));
		}
		from = to;
	}
	// In widths, where they are the smallest: a tile is never bigger than this.
	float loose = half_tile / least;
	if (nearest < reach + loose) {
		// A pixel of the tile is as far from its nearest piece as the middle is from its own, give or take the tile.
		float most = nearest + 2.0 * loose;
		float first = 1e9;
		float last = 0.0;
		from = stroke_place(0, eye);
		for (int i = 1; i < line_count; i++) {
			vec4 to = stroke_place(i, eye);
			if (stroke_piece(from, to, eye, a, b, ahead) && stroke_distance(here, a, b) <= most) {
				first = min(first, float(i - 1));
				last = float(i);
			}
			from = to;
		}
		part = vec2(first, last);
		return true;
	}
	float gap = abs(distance(here, ripple.xy) - wave.w * ripple.z);
	return ripple.z > 0.0 && gap < 2.2 * stroke_crest(wave.w) * ripple.z + half_tile;
}

vec3 stroke_decode(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

// A colour of the style as the screen holds it.
vec3 stroke_ink(vec3 c) {
	return linear_screen ? stroke_decode(c) : c;
}

// A number from 0 to 1 of a cut's own.
float stroke_own(float which, float salt) {
	return fract((which + 1.0) * 0.6180340 + salt + pattern * 0.7548777);
}

// How many times the noise repeats per width so that a detail is `size` widths long. A closed line takes a whole
// number of them: it has no seam.
float stroke_pace(float size) {
	float pace = 0.125 / max(size, 0.001);
	return loops ? max(round(total * pace), 1.0) / total : pace;
}

// The noise, from -0.5 to 0.5. `pixel` is the size of a pixel in the noise's own units: far away, its detail fades
// instead of boiling.
float stroke_grain(vec2 at, float pixel) {
	return textureLod(noise, at, log2(max(pixel * 256.0, 1.0))).r - 0.5;
}

float stroke_swell(vec2 at) {
	return textureLod(noise, at, 0.0).g - 0.5;
}

// How far the middle of the stroke wanders off the line at `far` widths along, and how steeply (x, y).
vec2 stroke_wanders(float far, float size, float salt) {
	float steps = far / size;
	float turns = loops ? max(round(total / size), 2.0) : 0.0;
	if (loops) {
		steps = far * turns / total;
	}
	float i = floor(steps);
	float next = loops ? mod(i + 1.0, turns) : i + 1.0;
	float from = textureLod(noise, vec2(i * 0.1371 + salt, salt * 1.7 + pattern * 0.31), 0.0).r - 0.5;
	float to = textureLod(noise, vec2(next * 0.1371 + salt, salt * 1.7 + pattern * 0.31), 0.0).r - 0.5;
	float share = steps - i;
	float eased = mix(share * share * (3.0 - 2.0 * share), share, wander_sharp);
	return vec2(mix(from, to, eased), (to - from) / size) * 2.0;
}

#ifdef STROKE_AIR
vec4 stroke_look(vec2 uv) {
	return textureLod(screen, clamp(uv, vec2(0.0005), vec2(0.9995)), 0.0);
}

// The picture at `uv`, stretched along `streak` (`long_` pixels), with red to one end and blue to the other as `air_fringe` says.
vec4 stroke_smeared(vec2 uv, vec2 streak, float long_, float start) {
	vec4 sum = vec4(0.0);
	vec4 share = vec4(0.0);
	// One look for every pixel and a half of it, with an odd number: red, green and blue have one each.
	int taps = min(int(long_ / 3.0) * 2 + 3, STROKE_TAPS);
	for (int i = 0; i < taps; i++) {
		float t = (float(i) + start) / float(taps);
		vec3 apart = max(1.0 - abs(t - vec3(0.85, 0.5, 0.15)) * 2.4, vec3(0.0)) + 0.02;
		vec4 takes = vec4(mix(vec3(1.0), apart, air_fringe), 1.0);
		sum += stroke_look(uv + streak * (t - 0.5)) * takes;
		share += takes;
	}
	return sum / share;
}
#endif

// The stroke at `p`, premultiplied. `part` is the tile's; `uv` is the pixel on the screen and `to_uv` turns a step on
// the paper into one on the screen; `pixel` is the size of a pixel on the paper; `start` a different number (0 to 1)
// in each pixel. `deep` is how far ahead of the eye the nearest place of the line is (the wave's middle, where there is
// no line).
vec4 stroke_paint(vec2 p, vec2 part, StrokeEye eye, vec2 uv, mat2 to_uv, float pixel, float start, out float deep) {
	float nearest = 1e6;
	float d = 1e6;
	float over = 0.0;
	float far = 0.0;
	vec2 along = vec2(1.0, 0.0);
	float size = 0.0;
#ifdef STROKE_WORLD
	deep = -(eye.to_eye * vec4(wave.xyz, 1.0)).z;
#else
	deep = 1.0;
#endif
	int first_piece = int(part.x + 0.5);
	vec4 from = stroke_place(first_piece, eye);
	for (int i = first_piece; i < int(part.y + 0.5); i++) {
		vec4 a;
		vec4 b;
		vec2 ahead;
		vec4 to = stroke_place(i + 1, eye);
		bool is_ahead = stroke_piece(from, to, eye, a, b, ahead);
		from = to;
		if (!is_ahead) {
			continue;
		}
		vec2 ab = b.xy - a.xy;
		float long_ = max(length(ab), 1e-7);
		vec2 way = ab / long_;
		float t = dot(p - a.xy, way) / long_;
		float share = clamp(t, 0.0, 1.0);
		float here = mix(a.z, b.z, share);
		vec2 off = p - a.xy - ab * share;
		float dist = length(off) / here;
		if (dist < nearest) {
			nearest = dist;
			size = here;
			along = way;
			float side = dot(off, vec2(-way.y, way.x)) / here;
			bool beyond = !loops && ((i == 0 && t < 0.0) || (i == line_count - 2 && t > 1.0));
			over = beyond ? abs(dot(off, way)) / here : 0.0;
			d = beyond ? side : (side < 0.0 ? -dist : dist);
			// What is even in the world is not on the screen: this is right in perspective.
			far = mix(a.w * a.z, b.w * b.z, share) / here;
			deep = mix(ahead.x * a.z, ahead.y * b.z, share) / here;
		}
	}
	vec3 ripple = stroke_wave(eye);
	bool is_near = nearest < reach;
	if (!is_near && ripple.z <= 0.0) {
		return vec4(0.0);
	}
	float unit = is_near ? size : ripple.z;
	float px = pixel / max(unit, 1e-7);
	float s = clamp((far - begins) / total, 0.0, 1.0);
	float shows = smoothstep(0.0, 1.0, (head * (1.0 + STROKE_TIP) - s) / STROKE_TIP);
	float closes = clamp(closed * (1.0 + close_from_tail) - s * close_from_tail, 0.0, 1.0);
	float shut = closes * closes;

	// The nearest cut: `rim` is how far its edge is (inside, less than 0), in widths.
	float rim = 1e3;
	float half_wide = 0.0;
	float side = 1.0;
	float across = 0.0;
	float mine = 0.0;
	float bed = d;
	float free = loops ? 1.0 : min(min(s, 1.0 - s) * 8.0, 1.0);
	float lane = 1.0 / cuts;
	if (nearest < ink_reach) {
		// Only a cut that wanders can be far from its lane.
		float close_to = floor(d / lane + cuts * 0.5);
		float first_cut = wander > 0.0 ? 0.0 : max(close_to - 1.0, 0.0);
		float last_cut = wander > 0.0 ? cuts - 1.0 : min(close_to + 1.0, cuts - 1.0);
		for (float k = first_cut; k <= last_cut; k += 1.0) {
			float mid = d;
			float steep = 1.0;
			if (wander > 0.0) {
				vec2 big = stroke_wanders(far, wander_size, 0.13 + k * 0.29);
				vec2 small = stroke_wanders(far, wander_size * 0.37, 0.57 + k * 0.41) * 0.4;
				mid -= wander * free * (big.x + small.x);
				steep = 1.0 / sqrt(1.0 + pow(wander * free * (big.y + small.y), 2.0));
			}
			float first = loops ? 0.0 : 0.36 * uneven * stroke_own(k, 0.3);
			float last = loops ? 1.0 : 1.0 - 0.44 * uneven * stroke_own(k, 0.7);
			// A closed line has no ends: it is as thick as the middle all around.
			float q = loops ? 0.5 : (s - first) / (last - first);
			float opens = q < 0.0 || q > 1.0 ? 0.0 : textureLod(profile, vec2(q, 0.5), 0.0).r;
			float rough = 0.0;
			if (ragged > 0.0) {
				float pace = stroke_pace(ragged_size);
				rough = stroke_grain(vec2(far * pace, k * 0.37 + pattern * 0.17), px * pace);
				rough += 0.6 * stroke_grain(vec2(far * pace * 3.0, k * 0.71 + time * 0.2), px * pace * 3.0);
			}
			float wide = 0.5 * lane * thickness * opens * shows * (1.0 - shut * (1.0 - dissolve));
			wide *= (1.0 - 0.7 * uneven * stroke_own(k, 0.5)) * max(1.0 + 1.6 * ragged * rough, 0.0);
			float middle = (k + 0.5) * lane - 0.5 + 0.5 * lane * uneven * (stroke_own(k, 0.9) - 0.5);
			middle += lean * wide;
			float e = (abs(mid - middle) - wide) * steep;
			e = over > 0.0 ? max(e, over) : e;
			if (wide > 0.0002 && e < rim) {
				rim = e;
				half_wide = wide;
				side = mid > middle ? 1.0 : -1.0;
				across = 0.5 - 0.5 * clamp((mid - middle) / wide, -1.0, 1.0);
				mine = k;
				bed = mid;
			}
		}
	}

	vec4 color = vec4(0.0);
#ifdef STROKE_AIR
	// The picture goes after the stroke, boils and opens around it. Everything fades toward the two ends.
	float ends = loops ? 1.0 : 4.0 * s * (1.0 - s);
	// A bell that gets to nothing at 1.8 times its reach, and not a real one: past it there is nothing to draw.
	float bell = max(1.0 - pow(d / (air_reach * 1.8), 2.0), 0.0);
	float here = is_near ? ends * bell * bell * bell * smoothstep(0.0, 0.15, head * 1.15 - s) : 0.0;
	float strip = floor(d / lane + cuts * 0.5 + 0.5);
	float slip = (fract(strip * 0.6180340 + 0.13) - 0.5) * 2.0 * here * (1.0 - closes);
	vec2 whorl = vec2(0.0);
	if (air_boil > 0.0 && here > 0.0) {
		vec2 swirl = vec2(far, d) * 0.16;
		whorl.x = stroke_swell(swirl + time * vec2(0.03, 0.07));
		whorl.y = stroke_swell(swirl.yx + 0.5 - time * vec2(0.06, 0.02));
	}
	vec2 dragged = (along * air_drag + whorl * air_boil * 2.0) * here * air;
	// What a cut opens closes again a little farther: over 3 times as wide as half the cut.
	float parts = max(1.0 - max(rim, 0.0) / (half_wide * 3.0 + 0.05), 0.0);
	parts *= parts * smoothstep(0.0002, 0.002, half_wide);
	dragged += vec2(-along.y, along.x) * side * half_wide * air_part * parts;
	vec2 crest = vec2(0.0);
	if (ripple.z > 0.0) {
		vec2 out_ = (p - ripple.xy) / ripple.z;
		float ring = max(length(out_), 0.0001);
		crest = out_ / ring * exp(-pow((ring - wave.w) / stroke_crest(wave.w), 2.0)) * wave_now * ripple.z / unit;
	}
	vec2 bent = (dragged + along * slip * air_slip + crest) * unit * strength;
	vec2 streak = (dragged + crest) * unit * strength * air_smear;
	// Under a pixel nothing moved: the picture stays as it is.
	float moved = clamp(length(bent) / pixel - 0.1, 0.0, 1.0);
	if (moved > 0.0) {
		vec2 from_uv = uv - to_uv * bent;
		float long_ = length(streak) / pixel;
		vec4 seen = long_ > 1.3 ? stroke_smeared(from_uv, to_uv * streak, long_, start) : stroke_look(from_uv);
		color = vec4(seen.rgb, 1.0) * moved;
	}
#endif

	if (rim > 1e2) {
		return color;
	}
	// A cut thinner than a pixel fades instead of breaking into dots.
	float solid = clamp(0.5 - rim / px, 0.0, 1.0) * clamp(2.0 * half_wide / px, 0.0, 1.0);
	if (dissolve > 0.0 && closes > 0.0) {
		float pace = stroke_pace(0.6);
		float eats = stroke_grain(vec2(far * pace, bed * 0.35 + mine * 0.37), px * pace) + 0.5;
		solid *= mix(1.0, smoothstep(-0.04, 0.04, eats - closes * 1.08 + 0.04), dissolve);
	}
	if (has_fill) {
		vec4 paint = textureLod(fill, vec2(across, 0.5), 0.0);
		paint.a *= solid * strength * mix(1.0, smoothstep(0.0, 1.0, s / max(head, 0.001)), loops ? 0.0 : tail_fade);
		if (streaks > 0.0) {
			float pace = stroke_pace(streak_length);
			vec2 hair = vec2(far * pace - time * 0.15, across * 0.45 * max(half_wide * cuts * 2.0, 0.25) + mine * 0.37);
			float line_ = stroke_grain(hair, max(px * pace, px * 0.4)) + 0.5;
			// The hairs thin out toward the tail.
			paint.a *= mix(1.0, smoothstep(0.35, 0.65, line_ + 0.35 * (s - 0.35)), streaks);
		}
		vec3 ink = stroke_ink(paint.rgb) * fill_energy;
		float covers = paint.a * (1.0 - fill_light);
		color = color * (1.0 - covers) + vec4(ink * paint.a, covers);
	}
	if (has_edge) {
		float thin = max(edge_width, px * 0.6);
		float hot = exp(-abs(rim) / thin) * edge_width / thin;
		hot += edge_glow * exp(-max(rim, 0.0) / edge_glow_size) * exp(-max(-rim, 0.0) / (thin * 4.0));
		float pace = stroke_pace(0.35);
		float licks = stroke_grain(vec2(far * pace - time * 0.3, bed * 0.5 + time * 0.2), px * pace);
		hot *= smoothstep(0.0002, 0.006, half_wide) * max(1.0 + 2.0 * edge_flicker * licks, 0.0) * (1.0 - 0.6 * closes);
		hot *= edge_side >= 0.0 ? mix(1.0, across * across, edge_side) : mix(1.0, pow(1.0 - across, 2.0), -edge_side);
		// Dissolving, the cut keeps its width: its edge goes with it.
		hot *= 1.0 - dissolve * smoothstep(0.2, 0.9, closes);
		vec4 burns = textureLod(edge, vec2(clamp(hot, 0.0, 1.0), 0.5), 0.0);
		color.rgb += stroke_ink(burns.rgb) * burns.a * min(hot, 1.0) * edge_energy * strength;
	}
	return color;
}
