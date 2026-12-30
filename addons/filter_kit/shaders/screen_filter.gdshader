// FilterKit: one full-screen pass over the finished picture, drawn by `ScreenFilter` on its canvas layer. It reads
// what is under the layer (every 3D thing and every lower canvas layer) and writes it back in a style. Every stage
// is off at 0 and then skips its taps: tube curve, pixels, lens, shutter and warp, compression, blur band and bloom,
// echoes, outline, grade, LUT, palette or levels with dithering, tube lines, grain, vignette and the lens's barrel; `amount`
// mixes the result with the picture.
// The sums, and the mix, are done on the screen's values (sRGB, as a palette's colours are); a linear screen (HDR 2D)
// is encoded first and decoded back. It writes the screen's alpha back, so a transparent SubViewport stays transparent
// (in Compatibility: Forward+ and Mobile read the screen's alpha as 1).
// `ScreenFilter` writes every uniform from its `FilterStyle`: set them there, not here.
shader_type canvas_item;
render_mode unshaded, blend_disabled;

#include "res://addons/filter_kit/shaders/filter_color.gdshaderinc"

uniform sampler2D screen_near : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D screen_soft : hint_screen_texture, filter_linear, repeat_disable;

// Fed by ScreenFilter.
uniform bool linear_screen = false;
uniform float amount = 1.0;
// The grain's frame: a new pattern each time it changes (ScreenFilter counts them at `grain_fps`). A shader that
// read TIME would keep the editor redrawing.
uniform float grain_frame = 0.0;
// How the camera's turn moves the picture: x and y in screens per second at the middle, z in radians per second
// around it (right, down and clockwise are positive).
uniform vec3 turn = vec3(0.0);
// What warps the picture around it (every ScreenWarp3D in sight): where its middle is in the picture (heights of the
// screen from the middle), its radius (heights) and its strength. And how many whorls have flowed out of them.
uniform vec4 warps[8];
// How ragged the outline of each is, and where in the noise the swells that cross it are: no two go alike.
uniform vec2 warp_frays[8];
uniform int warp_count = 0;
uniform float warp_time = 0.0;
// The spot the picture is clear in: its middle on the screen, its radius (heights of the screen) and how much of what
// is outside it shows.
uniform vec4 spot = vec4(0.5, 0.5, 0.3, 0.0);
// How hard the air boils outside it, and how far out from its rim, in radii of the spot.
uniform float spot_stir = 1.0;
uniform float spot_reach = 1.0;
// How much the whole picture warps with nothing in it that does it, and how much of it is seen again over itself.
uniform float adrift = 0.0;
uniform float echoes = 0.0;

uniform float pixel_size = 0.0;
uniform float pixel_smooth = 0.0;

uniform float lens_curve = 0.0;
uniform float lens_fringe = 0.0;
uniform float lens_blur = 0.0;
uniform float lens_sharp = 0.45;
uniform float lens_barrel = 0.0;

uniform float shutter_open = 0.0;
uniform float shutter_roll = 0.0;

uniform float warp_reach = 1.0;
uniform float warp_bend = 0.0;
uniform float warp_smear = 0.0;
uniform float warp_fringe = 0.0;
uniform float warp_size = 160.0;
uniform float warp_calm = 0.8;
uniform float warp_full = 0.0;

uniform float spot_dim = 0.0;
uniform float spot_blur = 0.0;
uniform float spot_soft = 0.5;
uniform float spot_warp = 0.0;
uniform vec2 spot_keep_center = vec2(0.5, 0.8);
uniform float spot_keep_radius = 0.0;

uniform float compression_strength = 0.0;
uniform float compression_size = 8.0;

uniform float blur_size = 0.0;
uniform float blur_center = 0.55;
uniform float blur_band = 0.15;
uniform float blur_falloff = 0.3;

uniform float bloom_strength = 0.0;
uniform float bloom_threshold = 0.6;
uniform float bloom_size = 16.0;
uniform vec3 bloom_tint = vec3(1.0);

uniform float exposure = 1.0;
uniform float contrast = 1.0;
uniform float saturation = 1.0;
uniform float gamma = 1.0;
uniform float temperature = 0.0;
uniform float tint = 0.0;
uniform float split_strength = 0.0;
uniform float split_balance = 0.5;
uniform vec3 shadow_tint = vec3(0.5);
uniform vec3 highlight_tint = vec3(0.5);
uniform float mono = 0.0;
uniform vec3 mono_tint = vec3(1.0);
uniform float mono_keep = 0.0;
uniform vec3 mono_keep_color = vec3(1.0, 0.2, 0.0);
uniform float mono_keep_range = 0.785;
uniform float fade = 0.0;
uniform vec3 fade_color = vec3(0.5);

uniform sampler2D lut_picture : filter_linear, repeat_disable;
uniform float lut_size = 0.0;
uniform float lut_strength = 1.0;

uniform int palette_count = 0;
uniform int palette_mode = 0;
uniform int palette_row_size = 4;
uniform int palette_rows = 1;
uniform float palette_zone_size = 48.0;
uniform float palette_keep_light = 0.0;
uniform vec3 palette_rgb[64];
uniform vec3 palette_lab[64];
uniform float palette_luma[64];
uniform vec2 palette_keys[16];
uniform float levels = 0.0;

uniform float dither_strength = 0.0;
uniform int dither_pattern = 0;
uniform float dither_size = 1.0;

uniform float outline_width = 0.0;
uniform float outline_threshold = 0.2;
uniform float outline_color_weight = 0.5;
uniform vec3 outline_color = vec3(0.05, 0.04, 0.04);

uniform float crt_curve = 0.0;
uniform float crt_scanlines = 0.0;
uniform float crt_line_size = 4.5;
uniform float crt_mask = 0.0;
uniform float crt_mask_size = 2.0;
uniform float crt_fringe = 0.0;
uniform float crt_brightness = 1.0;

uniform float grain_strength = 0.0;
uniform float grain_size = 2.0;
uniform float grain_shadows = 0.0;

uniform float vignette_strength = 0.0;
uniform float vignette_radius = 0.4;

const int TAPS = 12;
const float GOLDEN_ANGLE = 2.39996;
const int SMEAR_TAPS = 8;
const int LENS_TAPS = 14;
const int WARP_TAPS = 18;
// How much farther than an even one a ragged warp gets (ScreenWarp3D.FRAY_REACH).
const float FRAY_REACH = 1.6;
// The farthest a turn moves or smears the picture, a share of the screen.
const float TURN_LIMIT = 0.06;

vec3 read_near(vec2 uv) {
	vec3 c = texture(screen_near, uv).rgb;
	return linear_screen ? filter_encode(c) : c;
}

vec3 read_soft(vec2 uv) {
	vec3 c = texture(screen_soft, uv).rgb;
	return linear_screen ? filter_encode(c) : c;
}

// One read of the picture: between pixels where the lens or the shutter moved it, the pixel itself elsewhere.
vec3 read_at(vec2 uv, bool moved) {
	return moved ? read_soft(uv) : read_near(uv);
}

// The colour of a cell: the centre (crisp), or with `pixel_smooth` the mean of four taps in it (less shimmer as
// the picture moves). `fringe` moves red one way and blue the other.
vec3 read_cell(vec2 uv, vec2 cell_uv, vec2 fringe, bool moved) {
	vec3 c = read_at(uv, moved);
	if (fringe != vec2(0.0)) {
		c.r = read_at(uv + fringe, moved).r;
		c.b = read_at(uv - fringe, moved).b;
	}
	if (pixel_smooth > 0.0) {
		vec2 q = cell_uv * 0.25;
		vec3 mean = read_soft(uv + vec2(-q.x, -q.y)) + read_soft(uv + vec2(q.x, -q.y));
		mean += read_soft(uv + vec2(-q.x, q.y)) + read_soft(uv + vec2(q.x, q.y));
		c = mix(c, mean * 0.25, pixel_smooth);
	}
	return c;
}

// Where the lens reads the picture for a place of the screen: the corners stay, the middle grows.
vec2 through_lens(vec2 uv, float aspect) {
	vec2 p = uv - 0.5;
	float r2 = dot(p * vec2(aspect, 1.0), p * vec2(aspect, 1.0));
	float corner = (aspect * aspect + 1.0) * 0.25;
	float bend = 1.0 + lens_curve * r2 + lens_curve * 0.6 * r2 * r2;
	return p * bend / (1.0 + lens_curve * corner + lens_curve * 0.6 * corner * corner) + 0.5;
}

// How far from the middle a place of the screen is: 0 there, 1 in the corners.
float from_middle(vec2 uv, float aspect) {
	return length((uv - 0.5) * vec2(aspect, 1.0)) / (0.5 * sqrt(aspect * aspect + 1.0));
}

// How fast the camera's turn moves the picture at a place of the screen (screens per second).
vec2 turn_at(vec2 uv, float aspect) {
	vec2 p = (uv - 0.5) * vec2(aspect, 1.0);
	return turn.xy + turn.z * vec2(-p.y / aspect, p.x);
}

// A soft noise, -1 to 1, and how it slopes.
vec3 sloped_noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 f = at - cell;
	vec2 s = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec2 slope = 30.0 * f * f * (f * (f - 2.0) + 1.0);
	float a = filter_hash(cell);
	float b = filter_hash(cell + vec2(1.0, 0.0));
	float c = filter_hash(cell + vec2(0.0, 1.0));
	float d = filter_hash(cell + vec2(1.0, 1.0));
	float both = a - b - c + d;
	return 2.0 * vec3(a + (b - a) * s.x + (c - a) * s.y + both * s.x * s.y, slope * (vec2(b - a, c - a) + both * s.yx));
}

// How much the picture is warped at `p` (heights of the screen from the middle): 1 is as the style says, and a warp's
// strength can take it over. And the way out of what warps it (one long, and less where no way is out: in the middle of
// a thing and between two). It is the most at the rim, less inside, and nothing `warp_reach` radii farther out: the
// same on every side, or in patches as `warp_frays` says. `scale` is how big its whorls are drawn, 1 at the most.
float warp_at(vec2 p, out vec2 outward, out float scale) {
	float still = 1.0;
	float shown = 1.0;
	float sum = 0.0;
	float harder = 0.0;
	outward = vec2(0.0);
	scale = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= warp_count) {
			break;
		}
		vec2 away = p - warps[i].xy;
		float size = max(warps[i].z, 0.0001);
		float far = length(away) / size;
		float strong = warps[i].w;
		float fray = warp_frays[i].x;
		if (fray > 0.0 && far < 1.0 + warp_reach * FRAY_REACH) {
			// Swells about as wide as the thing cross it: they bite into its outline here and let it out there, and leave
			// whole sides of it alone. They fade out where the farthest of them ends.
			vec2 at = away / size;
			vec2 own = vec2(warp_frays[i].y, -0.7 * warp_frays[i].y);
			float swell = sloped_noise(at * 0.7 + own + warp_time * vec2(0.5, -0.35)).x;
			swell += 0.6 * sloped_noise(at * 1.6 + own - warp_time * vec2(0.45, 0.8)).x;
			strong *= mix(1.0, smoothstep(-0.55, 0.75, swell) * 1.35, fray);
			strong *= 1.0 - smoothstep(1.0 + warp_reach, 1.0 + warp_reach * FRAY_REACH, far);
			far = max(far - fray * (0.9 * swell - 0.25) * min(far, 1.5), 0.0);
		}
		float near = 1.0 - smoothstep(1.0, 1.0 + warp_reach, far);
		float much = min(strong, 1.0) * near * near;
		still *= 1.0 - much;
		harder += much * max(strong, 1.0);
		shown *= 1.0 - smoothstep(0.0, 0.2, warps[i].w) * warp_calm * (1.0 - smoothstep(0.85, 1.3, far));
		outward += away / max(length(away), 0.0001) * much * smoothstep(0.0, 0.5, far);
		sum += much;
		scale += much * (warp_full > 0.0 ? clamp(size * 1080.0 / warp_full, 0.125, 1.0) : 1.0);
	}
	outward /= max(sum, 0.0001);
	scale = sum > 0.0001 ? scale / sum : 1.0;
	return (1.0 - still) * shown * harder / max(sum, 0.0001);
}

// How far outside the spot a place of the picture is: 0 inside it and in the place that is kept, `spot.w` past the rim.
// `rim` is how much the air boils there, `outward` the way out of the spot, and `kept` is 0 in the place that is kept.
// `pixel` is one pixel of the screen, in heights of it.
float past_spot(vec2 uv, float aspect, float pixel, out float rim, out vec2 outward, out float kept) {
	vec2 p = (uv - spot.xy) * vec2(aspect, 1.0);
	float radius = max(spot.z, 0.0001);
	// A closed spot leaves not even the pixel in its middle clear.
	float far = (length(p) + (spot.z > 0.0 ? 0.0 : 2.0 * pixel)) / radius;
	// The rim is a pixel wide at least: a cut with no teeth, and no smoothstep from a number to itself.
	float soft = max(spot_soft, pixel / radius);
	outward = p / max(length(p), 0.0001);
	kept = 1.0;
	if (spot_keep_radius > 0.0) {
		kept = smoothstep(0.7, 1.0, length((uv - spot_keep_center) * vec2(aspect, 1.0)) / spot_keep_radius);
	}
	rim = 0.0;
	if (spot_warp > 0.0 && spot_reach > 0.0) {
		// Outside, it goes in tongues that lick around the rim: from a tenth of `spot_reach` to nearly twice that far.
		float tongue = sloped_noise(outward * 1.9 + warp_time * vec2(0.8, -0.55)).x;
		tongue += 0.6 * sloped_noise(outward * 4.7 - warp_time * vec2(0.7, 1.3)).x;
		float reach = 1.0 - smoothstep(0.0, max(spot_reach, 0.001) * (1.0 + 0.55 * tongue), far - 1.0);
		// Little inside, so what is there still reads, and none at all as `spot_reach` gets to 0.
		rim = smoothstep(-0.12, 0.12, far - 1.0) * smoothstep(0.0, 0.12, spot_reach) * reach * reach;
		rim *= spot_warp * spot_stir * spot.w * kept;
	}
	return smoothstep(1.0, 1.0 + soft, far) * spot.w * kept;
}

// The whorls at `p`, `scale` times as big: the slow ones and the fast ones. They do not slide as it changes: the picture
// goes over from whorls of one size to others half as big.
void whorls_at(vec2 p, vec2 out_way, float scale, out vec3 slow, out vec3 fast) {
	float halves = max(-log2(clamp(scale, 0.125, 1.0)), 0.0);
	float over = fract(halves);
	vec2 at = p * 1080.0 / max(warp_size, 1.0) * exp2(floor(halves));
	slow = sloped_noise(at - out_way * 0.35 + vec2(3.7, warp_time));
	fast = sloped_noise(at * 2.3 + slow.yz * 0.25 + warp_time * vec2(-0.6, 1.9));
	if (over > 0.001) {
		at *= 2.0;
		vec3 slower = sloped_noise(at - out_way * 0.35 + vec2(3.7, warp_time));
		fast = mix(fast, sloped_noise(at * 2.3 + slower.yz * 0.25 + warp_time * vec2(-0.6, 1.9)), over);
		slow = mix(slow, slower, over);
	}
}

// What a video keeps of a dark place: the block's mean in steps, and only the detail that stands out from it.
vec3 compress(vec3 c, vec3 mean) {
	float dark = (1.0 - smoothstep(0.15, 0.55, filter_luma(mean))) * step(0.001, compression_strength);
	float coarse = 0.09 * compression_strength;
	vec3 detail = c - mean;
	float stands_out = smoothstep(coarse * 0.35, coarse, abs(filter_luma(detail)));
	vec3 stepped = floor(mean / (coarse * 0.35) + 0.5) * coarse * 0.35;
	return mix(c, stepped + detail * stands_out, dark);
}

// How much of its colour a pixel keeps when the picture turns to one colour: all of it near the hue that stays.
float hue_kept(vec3 c) {
	vec3 own = c - dot(c, vec3(1.0 / 3.0));
	vec3 kept = mono_keep_color - dot(mono_keep_color, vec3(1.0 / 3.0));
	float near = dot(own, kept) / max(length(own) * length(kept), 0.00001);
	float top = max(c.r, max(c.g, c.b));
	float strong = (top - min(c.r, min(c.g, c.b))) / max(top, 0.02);
	return smoothstep(cos(mono_keep_range), cos(mono_keep_range * 0.5), near) * smoothstep(0.04, 0.2, strong);
}

float edge_between(vec3 a, vec3 b) {
	return abs(filter_luma(a) - filter_luma(b)) + length(a - b) * outline_color_weight;
}

// `own` is the picture's colour there with no fringes: what `mono_keep` judges the hue by.
vec3 grade(vec3 c, vec3 own) {
	c *= exposure;
	c += vec3(temperature, 0.0, -temperature) * 0.08 + vec3(tint, -tint, tint) * 0.05;
	c = (c - 0.5) * contrast + 0.5;
	c = pow(max(c, vec3(0.0)), vec3(1.0 / max(gamma, 0.05)));
	float l = filter_luma(c);
	c = mix(vec3(l), c, saturation);
	if (split_strength > 0.0) {
		float side = smoothstep(split_balance - 0.35, split_balance + 0.35, l);
		c += (mix(shadow_tint, highlight_tint, side) - 0.5) * split_strength * (1.0 - abs(l - 0.5));
	}
	if (mono > 0.0) {
		float turned = mono_keep > 0.0 ? mono * (1.0 - mono_keep * hue_kept(own)) : mono;
		c = mix(c, filter_luma(c) * mono_tint, turned);
	}
	if (fade > 0.0) {
		c = mix(fade_color * fade, vec3(1.0), clamp(c, 0.0, 1.0));
	}
	return c;
}

// The colour the LUT gives for `c`: its squares go from no blue to all of it; in each, red grows to the right and green
// downward.
vec3 through_lut(vec3 c) {
	vec3 at = clamp(c, 0.0, 1.0) * (lut_size - 1.0);
	float slice = min(floor(at.b), lut_size - 2.0);
	vec2 cell = vec2((at.r + 0.5) / (lut_size * lut_size), (at.g + 0.5) / lut_size);
	vec3 low = textureLod(lut_picture, cell + vec2(slice / lut_size, 0.0), 0.0).rgb;
	vec3 high = textureLod(lut_picture, cell + vec2((slice + 1.0) / lut_size, 0.0), 0.0).rgb;
	return mix(c, mix(low, high, at.b - slice), lut_strength);
}

// The palette colour for `c`, `t` the dithering threshold (-0.5 to 0.5, already scaled). `zone` is the mean colour
// of the zone (ZONES only).
vec3 to_palette(vec3 c, float t, vec3 zone) {
	vec3 lab = filter_oklab(c);
	int index = 0;
	if (palette_mode == 0) {
		// The nearest colour, in OKLab: hue and lightness weigh as the eye sees them.
		vec3 target = filter_oklab(clamp(c + t * 0.5, 0.0, 1.0));
		float best = 1e9;
		for (int i = 0; i < 64; i++) {
			if (i >= palette_count) {
				break;
			}
			vec3 d = target - palette_lab[i];
			float dist = dot(d, d);
			if (dist < best) {
				best = dist;
				index = i;
			}
		}
	} else {
		// A ramp from dark to light (the colours come sorted by lightness): ZONES first picks the row whose mean
		// colour (OKLab's two colour axes) is nearest the zone's.
		int row = 0;
		int ramp = palette_count;
		if (palette_mode == 2) {
			ramp = palette_row_size;
			vec2 key = filter_oklab(zone).yz;
			float best = 1e9;
			for (int r = 0; r < 16; r++) {
				if (r >= palette_rows) {
					break;
				}
				vec2 d = key - palette_keys[r];
				float dist = dot(d, d);
				if (dist < best) {
					best = dist;
					row = r;
				}
			}
		}
		// The picture's lightness spread over the ramp's own (darkest to lightest colour), then the two colours
		// around it, dithered by how far it is between them: each colour shows where the picture is as light.
		// Lightness as the screen's values (sRGB), as dithering has always been done.
		int first = row * palette_row_size;
		float lo = palette_luma[first];
		float hi = palette_luma[first + ramp - 1];
		float target = mix(lo, hi, clamp(filter_luma(c), 0.0, 1.0));
		index = first + ramp - 1;
		for (int i = 0; i < 63; i++) {
			if (i >= ramp - 1) {
				break;
			}
			float below = palette_luma[first + i];
			float above = palette_luma[first + i + 1];
			if (target <= above) {
				float between = (target - below) / max(above - below, 0.0001);
				index = first + i + (between + t > 0.5 ? 1 : 0);
				break;
			}
		}
	}
	if (palette_keep_light <= 0.0) {
		return palette_rgb[index];
	}
	vec3 picked = palette_lab[index];
	picked.x = mix(picked.x, lab.x, palette_keep_light);
	return filter_from_oklab(picked);
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 frag = SCREEN_UV / px;
	// One "pixel at 1080 lines" in screen pixels: sizes follow the screen's height.
	float unit = 1.0 / (1080.0 * px.y);
	vec4 screen = texture(screen_near, SCREEN_UV);
	// The picture as the stages see it: the screen's values.
	vec3 picture = linear_screen ? filter_encode(screen.rgb) : screen.rgb;
	vec2 uv = SCREEN_UV;
	bool outside = false;
	if (crt_curve > 0.0) {
		vec2 centred = uv * 2.0 - 1.0;
		centred *= 1.0 + crt_curve * dot(centred, centred) * vec2(0.6, 0.8);
		uv = centred * 0.5 + 0.5;
		outside = uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0;
		frag = uv / px;
	}
	vec3 c = vec3(0.0);
	float past = 0.0;
	if (!outside) {
		// The cell: a square of whole screen pixels, so every cell is the same size.
		float cell_px = pixel_size > 0.0 ? max(1.0, floor(pixel_size * unit + 0.5)) : 1.0;
		vec2 cell = floor(frag / cell_px);
		vec2 cell_uv = cell_px * px;
		vec2 sample_uv = pixel_size > 0.0 ? (cell + 0.5) * cell_uv : uv;
		vec2 fringe = vec2(crt_fringe * max(cell_px, unit) * px.x, 0.0);
		// Where the cell is on the screen; from here on `sample_uv` is where the camera reads it.
		vec2 on_screen = sample_uv;
		float aspect = px.y / px.x;
		bool turning = turn != vec3(0.0);
		bool moved = lens_curve > 0.0 || (shutter_roll > 0.0 && turning);
		vec2 lean = vec2(0.0);
		if (shutter_roll > 0.0 && turning) {
			// Each row is read later than the one above: the picture has moved on. Less at the edges, which hold.
			lean = turn_at(on_screen, aspect) * (on_screen.y - 0.5) * shutter_roll;
			vec2 room = min(on_screen, 1.0 - on_screen);
			lean = clamp(lean, -TURN_LIMIT, TURN_LIMIT) * smoothstep(0.0, 0.12, room.x);
			sample_uv -= lean;
		}
		if (lens_curve > 0.0) {
			sample_uv = through_lens(sample_uv, aspect);
		}
		// The air that boils around something: it pushes the picture along whorls that flow out of it, and smears it
		// that way with its colours apart, in a curve.
		vec2 streak = vec2(0.0);
		vec2 curl = vec2(0.0);
		float warped = 0.0;
		float spot_rim = 0.0;
		float kept = 1.0;
		vec2 out_of_spot = vec2(0.0);
		if (spot.w > 0.0) {
			past = past_spot(sample_uv, aspect, px.y, spot_rim, out_of_spot, kept);
		}
		if (warp_count > 0 || spot_rim > 0.004 || adrift > 0.004) {
			vec2 p = (sample_uv - 0.5) * vec2(aspect, 1.0);
			vec2 out_way = vec2(0.0);
			float scale = 1.0;
			if (warp_count > 0) {
				// What boils elsewhere leaves the kept place alone too.
				warped = warp_at(p, out_way, scale) * mix(1.0, kept, spot.w);
				// The air of the spot and of the whole picture is always as big.
				float other = spot_rim + adrift;
				scale = mix(scale, 1.0, other / max(warped + other, 0.0001));
			}
			out_way = (out_way * warped + out_of_spot * spot_rim) / max(warped + spot_rim, 0.0001);
			warped = max(warped, spot_rim);
			if (adrift > 0.004) {
				// Never the same all over: swells wider than the picture's things go through it.
				float swell = sloped_noise(p * 2.1 + warp_time * vec2(0.45, -0.3)).x;
				swell += 0.5 * sloped_noise(p * 4.6 - warp_time * vec2(0.35, 0.6)).x;
				float drift = adrift * clamp(0.62 + 0.6 * swell, 0.12, 1.3) * mix(1.0, kept, spot.w);
				out_way *= warped / max(warped + drift, 0.0001);
				warped = max(warped, drift);
			}
			if (warped > 0.004) {
				vec3 slow;
				vec3 fast;
				whorls_at(p, out_way, scale, slow, fast);
				// Along the slope's side the noise makes whorls; the way out opens them.
				vec2 way = vec2(-slow.z, slow.y) * 0.5 + vec2(-fast.z, fast.y) * 0.22 + out_way * 0.55;
				way += out_of_spot * 0.7 * spot_rim / max(warped, 0.0001);
				vec2 to_uv = unit * px * warped * scale;
				sample_uv += (way * (0.6 + 0.4 * fast.x)) * warp_bend * to_uv;
				streak = way * warp_smear * to_uv;
				curl = vec2(-way.y, way.x) * slow.x * 0.7 * warp_smear * to_uv;
				moved = true;
			} else {
				warped = 0.0;
			}
		}
		moved = moved || lens_fringe > 0.0;
		c = read_cell(sample_uv, cell_uv, fringe, moved);
		// The cell as it is, before blur, bloom or fringes: what the outline compares with its neighbours.
		vec3 base = read_at(sample_uv, moved);
		// The lens sees red farther out and blue farther in. What each of the two has there of more or less than here
		// is kept apart up to the grade, so a black and white picture gets the fringes too.
		vec2 part = vec2(0.0);
		vec3 at_red = vec3(0.0);
		vec3 at_blue = vec3(0.0);
		if (lens_fringe > 0.0) {
			vec2 p = (on_screen - 0.5) * vec2(aspect, 1.0);
			float corner = (aspect * aspect + 1.0) * 0.25;
			part = p / sqrt(corner) * (dot(p, p) / corner) * lens_fringe * unit * px;
			at_red = read_at(sample_uv + part, moved) - base;
			at_blue = read_at(sample_uv - part, moved) - base;
		}

		// What tells the hue for `mono_keep`: with no fringes, and as soft as the picture is there.
		vec3 own = base;

		// The shutter and the edges of the lens in one go: each tap is a moment of the turn and a place of the disc a
		// point out of focus becomes.
		vec2 path = vec2(0.0);
		if (shutter_open > 0.0 && turning) {
			path = clamp(turn_at(on_screen, aspect) * shutter_open, -TURN_LIMIT, TURN_LIMIT);
		}
		path += streak;
		float path_px = length(path / px);
		float disc_px = 0.0;
		if (lens_blur > 0.0) {
			disc_px = lens_blur * unit * smoothstep(min(lens_sharp, 0.95), 1.0, from_middle(on_screen, aspect));
		}
		disc_px = max(disc_px, spot_blur * unit * past);
		if (path_px > 0.75 || disc_px > 0.5) {
			int taps = warped > 0.0 ? WARP_TAPS : (disc_px > 0.5 ? LENS_TAPS : SMEAR_TAPS);
			// The colours open along the smear: the more of the blur is the disc's, the less they do.
			float apart = warped > 0.0 ? warp_fringe * path_px / (path_px + disc_px) : 0.0;
			vec2 outward = normalize((on_screen - 0.5) * vec2(aspect, 1.0) + vec2(0.00001));
			// Starting each cell's taps at a place of its own turns the gaps between them into fine noise (a big pixel
			// stays one colour).
			float start = filter_threshold(cell, 2);
			vec3 smear = vec3(0.0);
			vec3 red = vec3(0.0);
			vec3 blue = vec3(0.0);
			vec3 weights = vec3(0.0);
			for (int i = 0; i < taps; i++) {
				float along = (float(i) + 0.5 + start) / float(taps) - 0.5;
				float turned = float(i) * GOLDEN_ANGLE + start * TAU;
				vec2 disc = vec2(cos(turned), sin(turned)) * sqrt((float(i) + 0.5) / float(taps));
				// Red gathers on the outer side of the disc and blue on the inner one: weighed like this their middles are
				// 0.4 of the way to its rim, so 2.5 times `part` leaves them as far apart as where nothing blurs.
				float side = lens_fringe > 0.0 ? dot(disc, outward) : 0.0;
				vec2 bow = curl * (4.0 * along * along - 0.33);
				vec3 s = read_soft(sample_uv + path * along + bow + disc * disc_px * px + part * side * 2.5);
				// A warp opens the colours along the smear, as a prism does: red at one end, green in the middle and blue at
				// the other.
				side = clamp(side + 2.0 * along * apart, -1.0, 1.0);
				vec3 weight = vec3(1.0 + side, 1.0 - 4.0 * along * along * apart, 1.0 - side);
				weight.xz *= weight.xz;
				smear += s * weight.y;
				red += s * weight.x;
				blue += s * weight.z;
				weights += weight;
			}
			smear /= weights.y;
			float shows = max(smoothstep(0.75, 3.0, path_px), smoothstep(0.5, 2.0, disc_px));
			c = mix(c, smear, shows);
			own = mix(base, smear, shows);
			if (lens_fringe > 0.0 || apart > 0.0) {
				at_red = mix(at_red, red / weights.x - smear, shows);
				at_blue = mix(at_blue, blue / weights.z - smear, shows);
			}
		}

		if (compression_strength > 0.0) {
			float block_px = max(2.0, floor(compression_size * unit + 0.5));
			vec2 block = (floor(on_screen / px / block_px) + 0.5) * block_px * px - lean;
			block = lens_curve > 0.0 ? through_lens(block, aspect) : block;
			vec2 q = 0.25 * block_px * px;
			vec3 mean = read_soft(block + vec2(-q.x, -q.y)) + read_soft(block + vec2(q.x, -q.y));
			mean += read_soft(block + vec2(-q.x, q.y)) + read_soft(block + vec2(q.x, q.y));
			c = mix(compress(c, mean * 0.25), c, min(warped, 1.0));
		}

		if (blur_size > 0.0 || bloom_strength > 0.0) {
			float away = max(abs(on_screen.y - blur_center) - blur_band, 0.0);
			float focus = blur_size > 0.0 ? smoothstep(0.0, max(blur_falloff, 0.001), away) : 0.0;
			vec2 blur_r = blur_size * focus * unit * px;
			vec2 bloom_r = bloom_size * unit * px;
			vec3 sum = c;
			vec3 glow = vec3(0.0);
			for (int i = 0; i < TAPS; i++) {
				float r = sqrt((float(i) + 0.5) / float(TAPS));
				vec2 dir = vec2(cos(float(i) * GOLDEN_ANGLE), sin(float(i) * GOLDEN_ANGLE)) * r;
				if (focus > 0.001) {
					sum += read_soft(sample_uv + dir * blur_r);
				}
				if (bloom_strength > 0.0) {
					vec3 s = read_soft(sample_uv + dir * bloom_r);
					float over = max(filter_luma(s) - bloom_threshold, 0.0) / max(1.0 - bloom_threshold, 0.01);
					glow += s * over * (1.0 - r * 0.6);
				}
			}
			if (focus > 0.001) {
				c = sum / float(TAPS + 1);
				// The fringes blur away with the picture.
				at_red *= 1.0 - focus;
				at_blue *= 1.0 - focus;
			}
			c += glow / float(TAPS) * bloom_strength * bloom_tint * 2.0;
		}

		if (echoes > 0.0) {
			// The second exposure: a little nearer, sliding, and only where a swell lets it through. It adds its light and
			// takes none away.
			vec2 p = (on_screen - 0.5) * vec2(aspect, 1.0);
			float through = sloped_noise(p * 1.7 + warp_time * vec2(-0.25, 0.4) + 9.3).x * 0.5 + 0.5;
			float shows = echoes * smoothstep(0.25, 0.75, through) * mix(1.0, kept, spot.w);
			if (shows > 0.004) {
				vec2 slide = 0.035 * vec2(sin(warp_time * 0.9), cos(warp_time * 0.7));
				vec2 twice = 0.5 + (sample_uv - 0.5) * (1.0 - 0.11 * echoes) + slide * echoes;
				vec2 apart = (twice - 0.5) * 0.022 * echoes + streak * 0.2;
				vec3 again = read_soft(twice);
				// Its colours are kept apart up to the grade with the lens's, so a black and white picture gets them too.
				vec3 seen_red = c + at_red;
				vec3 seen_blue = c + at_blue;
				seen_red += max(read_soft(twice + apart) - seen_red, vec3(0.0)) * shows;
				seen_blue += max(read_soft(twice - apart) - seen_blue, vec3(0.0)) * shows;
				c += max(again - c, vec3(0.0)) * shows;
				own += max(again - own, vec3(0.0)) * shows;
				at_red = seen_red - c;
				at_blue = seen_blue - c;
			}
		}

		float line = 0.0;
		if (outline_width > 0.0) {
			vec2 t = max(outline_width * unit, cell_px) * px;
			vec3 n = read_near(sample_uv + vec2(0.0, -t.y));
			vec3 s = read_near(sample_uv + vec2(0.0, t.y));
			vec3 e = read_near(sample_uv + vec2(t.x, 0.0));
			vec3 w = read_near(sample_uv + vec2(-t.x, 0.0));
			float edge = max(edge_between(n, s), edge_between(e, w));
			edge = max(edge, max(edge_between(base, n), edge_between(base, w)));
			line = smoothstep(outline_threshold, outline_threshold * 1.6, edge);
		}

		if (lens_fringe > 0.0 || (warped > 0.0 && warp_fringe > 0.0) || echoes > 0.0) {
			c = vec3(grade(c + at_red, own).r, grade(c, own).g, grade(c + at_blue, own).b);
		} else {
			c = grade(c, own);
		}
		bool has_lut = lut_size > 1.0 && lut_strength > 0.0;
		if (has_lut) {
			c = through_lut(c);
		}

		if (palette_count > 0 || levels > 0.0) {
			// The dithering cell: the pixel's cell, or squares of `dither_size`.
			vec2 dither_cell = pixel_size > 0.0 ? cell : floor(frag / max(1.0, floor(dither_size * unit + 0.5)));
			float t = filter_threshold(dither_cell, dither_pattern) * dither_strength;
			if (palette_count > 0) {
				vec3 zone = c;
				if (palette_mode == 2) {
					float zone_px = max(cell_px, floor(palette_zone_size * unit / cell_px + 0.5) * cell_px);
					vec2 zone_uv = (floor(frag / zone_px) + 0.5) * zone_px * px;
					zone_uv = lens_curve > 0.0 ? through_lens(zone_uv, aspect) : zone_uv;
					vec2 q = 0.3 * zone_px * px;
					zone = read_soft(zone_uv) + read_soft(zone_uv + vec2(-q.x, -q.y)) + read_soft(zone_uv + vec2(q.x, -q.y));
					zone += read_soft(zone_uv + vec2(-q.x, q.y)) + read_soft(zone_uv + vec2(q.x, q.y));
					zone = grade(zone * 0.2, zone * 0.2);
					zone = has_lut ? through_lut(zone) : zone;
				}
				c = to_palette(clamp(c, 0.0, 1.0), t, clamp(zone, 0.0, 1.0));
			} else {
				// `levels` values per channel, 0 to 1.
				float steps = max(levels, 2.0) - 1.0;
				c = floor(clamp(c, 0.0, 1.0) * steps + 0.5 + t) / steps;
			}
		}

		c = mix(c, outline_color, line);

		if (crt_scanlines > 0.0 || crt_mask > 0.0) {
			// A line of whole screen pixels, at least 2 (one lit, one dark): the lit core is the row in the middle,
			// the rows away from it darker, the farthest as dark as `crt_scanlines` says.
			float line_px = max(2.0, pixel_size > 0.0 ? cell_px : floor(crt_line_size * unit + 0.5));
			float row = mod(floor(frag.y), line_px);
			float core = floor((line_px - 1.0) * 0.5);
			float away = abs(row - core) / max(line_px - 1.0 - core, 1.0);
			c *= 1.0 - crt_scanlines * away * away;
			int column = int(mod(floor(frag.x / max(crt_mask_size, 1.0)), 3.0));
			vec3 phosphor = vec3(float(column == 0), float(column == 1), float(column == 2));
			c *= mix(vec3(1.0), phosphor * 1.5 + 0.25, crt_mask);
		}
		c *= crt_brightness;

		if (grain_strength > 0.0) {
			// Whole pixels: grains of one and a half would draw a grid.
			vec2 grain_cell = floor(frag / max(1.0, floor(grain_size * unit + 0.5)));
			float l = filter_luma(c);
			float shows = mix(1.0 - abs(l - 0.5), 1.0 - 0.9 * smoothstep(0.0, 0.6, l), grain_shadows);
			c += filter_hash(grain_cell + grain_frame * vec2(17.0, 31.0)) * grain_strength * shows;
		}
		if (vignette_strength > 0.0) {
			float d = length((uv - 0.5) * vec2(1.15, 1.0));
			c *= 1.0 - vignette_strength * smoothstep(vignette_radius, vignette_radius + 0.45, d);
		}
		c *= 1.0 - spot_dim * past;
		if (lens_barrel > 0.0) {
			float rim = mix(1.0, 0.7, lens_barrel);
			c *= 1.0 - smoothstep(rim, rim + 0.14, from_middle(uv, aspect));
		}
	}
	// Mixed on the screen's values, so half the amount looks halfway with HDR 2D too.
	c = mix(picture, max(c, vec3(0.0)), amount);
	if (linear_screen) {
		c = filter_decode(c);
	}
	COLOR = vec4(c, screen.a);
}
