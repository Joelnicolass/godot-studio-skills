// The ground of a `SoftGround3D`, which sets every uniform. `soft_ground.gdshader` draws it all, and then
// `soft_ground_water.gdshader`, with REFLECTIONS, draws again the water that has something to reflect.
// The shape, the clods, the relief of the layers, the marks and the still water move the vertices; the layers, the
// wetness and the smallest shadows are worked out per pixel. Plan coordinates are meters from the node.

const int LAYERS = 4;
const int SHADOW_STEPS = 5;
// How much of the clods and the relief is left under what pressed them.
const float LEFT_CLODS = 0.15;
// The clods are read twice, at these sizes and turned, so they never repeat side by side.
const float BIG_CLODS_M = 7.0;
const float SMALL_CLODS_M = 2.3;
const mat2 CLODS_TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
// How far the clods twist the shape and the edges of the layers, against their height.
const float TWIST = 2.2;
// How much a ring of the rain tilts the water.
const float RINGS = 0.34;

uniform vec3 origin;
uniform vec3 eye; // from the node, also while the shadows are drawn
uniform float cell_per_m = 0.02; // how the cells of the mesh grow with the distance
uniform float finest_m = 0.03;

uniform sampler2D heights : filter_linear_mipmap, repeat_disable; // meters
uniform sampler2D cover : filter_linear, repeat_disable; // how much of each layer
uniform sampler2D still_water : filter_linear, repeat_disable; // the height of its surface, in meters
uniform vec4 area = vec4(0.0, 0.0, 1.0, 1.0); // what the three images cover: corner and size
uniform sampler2D shade : filter_linear, repeat_disable, hint_default_black; // how much light what stands on it hides
uniform sampler2D lumps : filter_linear_mipmap, repeat_enable; // see tools/make_lumps.gd
uniform sampler2D marks : filter_linear, repeat_disable; // see ground_mark.gdshader
uniform vec3 marks_area = vec3(0.0, 0.0, 24.0); // center and side

uniform int layer_count = 0;
uniform sampler2D colors[LAYERS] : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normals[LAYERS] : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D details[LAYERS] : filter_linear_mipmap, repeat_enable;
uniform vec4 tints[LAYERS] : source_color;
uniform vec4 pressed_tints[LAYERS];
uniform vec4 shapes[LAYERS]; // tile, relief, wetness and pixels per meter of `details`
uniform vec4 lumps_m = vec4(0.0); // the height of the clods of each layer

// A wave that runs over it (`show_wave`): its middle, how far from it the crest is, and how high; then how wide.
uniform vec4 wave = vec4(0.0);
uniform float wave_width = 1.0;

uniform float detail_reach_m = 12.0;
// How hard it rains: the drops make rings in the water.
uniform float rain : hint_range(0.0, 1.0) = 0.0;
uniform bool fine_shadows = true;

#ifdef REFLECTIONS
uniform int reflection_steps = 24;
const int REFLECTION_HALVINGS = 5;
// How far a reflection looks for something.
const float REFLECTION_REACH_M = 60.0;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D screen_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float reflected_m = 40.0; // the water farther than this reflects only the sky
#endif

varying vec3 at; // plan position and height
varying float base; // the height without clods, relief or marks
varying vec2 slope; // how the base rises across and along
varying vec2 whole_slope; // the same with the clods
varying float low; // the relief and the marks, in meters
varying float water; // 1 under a puddle
varying float shine; // how much light it gives back facing the viewer
varying vec4 mix_at;

vec2 area_uv(vec2 p) {
	return (p - area.xy) / area.zw;
}

// The shape, smoothed so its grid never shows. `texel_m` is how much ground a vertex or a pixel stands for.
float height_at(vec2 p, float texel_m) {
	vec2 side = vec2(textureSize(heights, 0));
	float lod = max(log2(texel_m * side.x / area.z), 0.0);
	vec2 place = area_uv(p) * side - 0.5;
	vec2 part = fract(place);
	place -= part;
	vec2 rest = 1.0 - part;
	vec2 w0 = rest * rest * rest / 6.0;
	vec2 w1 = (4.0 - 6.0 * part * part + 3.0 * part * part * part) / 6.0;
	vec2 w3 = part * part * part / 6.0;
	vec2 near_w = w0 + w1;
	vec2 far_w = 1.0 - near_w;
	vec2 near_uv = (place - 0.5 + w1 / near_w) / side;
	vec2 far_uv = (place + 1.5 + w3 / far_w) / side;
	return near_w.y * (near_w.x * textureLod(heights, near_uv, lod).r
			+ far_w.x * textureLod(heights, vec2(far_uv.x, near_uv.y), lod).r)
			+ far_w.y * (near_w.x * textureLod(heights, vec2(near_uv.x, far_uv.y), lod).r
			+ far_w.x * textureLod(heights, far_uv, lod).r);
}

// The clods at `p`: their height and slope, for clods of 1 m, and the noise that twists.
vec4 lump_at(vec2 p, float texel_m) {
	float texels = float(textureSize(lumps, 0).x) * texel_m;
	vec4 big = textureLod(lumps, p / BIG_CLODS_M, max(log2(texels / BIG_CLODS_M), 0.0));
	vec4 small = textureLod(lumps, CLODS_TURN * p / SMALL_CLODS_M + 0.37, max(log2(texels / SMALL_CLODS_M), 0.0));
	vec2 rise = big.gb * 0.7 / BIG_CLODS_M + (small.gb * CLODS_TURN) * 0.3 / SMALL_CLODS_M;
	return vec4(big.r * 0.7 + small.r * 0.3, rise, big.a * 0.7 + small.a * 0.3);
}

vec4 mark_at(vec2 p) {
	vec2 uv = (p - marks_area.xy) / marks_area.z + 0.5;
	vec2 edge = abs(uv - 0.5);
	float fade = smoothstep(0.5, 0.46, max(edge.x, edge.y));
	vec4 mark = textureLod(marks, uv, 0.0);
	// The map is transparent where nothing was pressed: its color already counts the alpha.
	return vec4(mark.rgb, 1.0) * fade;
}

float mark_height(vec4 mark) {
	return mark.g - mark.r;
}

vec4 cover_at(vec2 p) {
	vec4 amount = textureLod(cover, area_uv(p), 0.0);
	return amount / max(amount.r + amount.g + amount.b + amount.a, 0.001);
}

vec2 twist(vec4 lump, float lumpy) {
	return vec2(lump.a, lump.r) * lumpy * TWIST;
}

// The height of the relief of the layers at `p`, softer where it was pressed.
float relief_at(vec2 p, vec4 amount, float texel_m, float pressed) {
	float height = 0.0;
	for (int i = 0; i < layer_count; i++) {
		if (amount[i] > 0.02) {
			float lod = max(log2(shapes[i].w * texel_m), 0.0);
			height += (textureLod(details[i], p / shapes[i].x, lod).r - 0.5) * shapes[i].y * amount[i];
		}
	}
	return height * mix(1.0, LEFT_CLODS, pressed);
}

// The shape, twisted by its clods.
float twisted_height_at(vec2 p, float texel_m) {
	return height_at(p + twist(lump_at(p, texel_m), dot(cover_at(p), lumps_m)), texel_m);
}

// Everything, as the eye sees it.
float surface(vec2 p) {
	float away = distance(p, eye.xz);
	float texel_m = max(away * cell_per_m, finest_m);
	vec4 amount = cover_at(p);
	vec4 lump = lump_at(p, texel_m);
	float lumpy = dot(amount, lumps_m);
	float height = height_at(p + twist(lump, lumpy), texel_m);
	float clods = lump.r * lumpy;
	float near = 1.0 - smoothstep(detail_reach_m * 0.35, detail_reach_m, away);
	if (near > 0.0) {
		vec4 mark = mark_at(p);
		clods *= mix(1.0, LEFT_CLODS, min(mark.b, 1.0) * near);
		height += (mark_height(mark) + relief_at(p, amount, texel_m, mark.b)) * near;
	}
	return max(height + clods, textureLod(still_water, area_uv(p), 0.0).r);
}

// How high the wave lifts `p`, and how that rises across and along.
vec3 wave_at(vec2 p) {
	if (wave.w <= 0.0) {
		return vec3(0.0);
	}
	vec2 away = p - wave.xy;
	float far = max(length(away), 0.1);
	float from_crest = (far - wave.z) / wave_width;
	float crest = exp(-from_crest * from_crest) * wave.w;
	return vec3(crest, away / far * crest * -2.0 * from_crest / wave_width);
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = world.xz - origin.xz;
	// Between its two neighbors, at the edge of a ring.
	vec2 side = UV2 * vec2(MODEL_MATRIX[0].x, MODEL_MATRIX[2].z);
	float height;
	if (dot(side, side) > 0.0) {
		height = 0.5 * (surface(p + side) + surface(p - side));
	} else {
		height = surface(p);
	}
	vec3 lifted = wave_at(p);
	VERTEX.y = height + lifted.x;
	at = vec3(p.x, height, p.y);
	if (!IN_SHADOW_PASS) {
		float texel_m = max(distance(p, eye.xz) * cell_per_m, finest_m);
		float step_m = max(texel_m, 0.06);
		base = twisted_height_at(p, texel_m);
		slope.x = twisted_height_at(p + vec2(step_m, 0.0), texel_m) - base;
		slope.y = twisted_height_at(p + vec2(0.0, step_m), texel_m) - base;
		slope = slope / step_m + lifted.yz;
		NORMAL = normalize(vec3(-slope.x, 1.0, -slope.y));
	}
}

#ifdef REFLECTIONS
// How many meters away `point`, of the screen, is: its last number is the depth.
float meters_to(vec3 point, mat4 projection) {
	return projection[3][2] / (point.z + projection[2][2]);
}

// How many meters `point`, of the screen, is behind what is seen there.
float hidden_by(vec3 point, mat4 projection) {
	float depth = textureLod(screen_depth, point.xy * 0.5 + 0.5, 0.0).r;
	return meters_to(point, projection) - meters_to(vec3(point.xy, depth), projection);
}

// What is on the screen where the ray from `from` along `way` (in view space) meets something, and how sure that is: 0
// where it leaves the screen or meets nothing. A pixel of ground seen almost from its side is many meters long:
// `slack`, times the distance squared, is how far behind it a ray can be without having met it.
vec4 seen_along(vec3 from, vec3 way, mat4 projection, float start, float slack) {
	float reach = way.z > 0.0 ? min(REFLECTION_REACH_M, (-0.1 - from.z) / way.z) : REFLECTION_REACH_M;
	vec4 first = projection * vec4(from, 1.0);
	vec4 last = projection * vec4(from + way * reach, 1.0);
	vec3 here = first.xyz / first.w;
	vec3 span = last.xyz / last.w - here;
	// It ends at the edge of the screen, so no step is wasted.
	vec2 room = (sign(span.xy) - here.xy) / (span.xy + sign(span.xy) * 0.00001);
	span *= min(1.0, min(span.x == 0.0 ? 1.0 : room.x, span.y == 0.0 ? 1.0 : room.y));
	float before = 0.0;
	float before_m = -from.z;
	for (int i = 0; i < reflection_steps; i++) {
		float now = (float(i) + start) / float(reflection_steps);
		vec3 point = here + span * now;
		float now_m = meters_to(point, projection);
		float least = slack * now_m * now_m;
		float hidden = hidden_by(point, projection);
		// Behind something, but not so far behind that the ray passed at its back.
		if (hidden > least && hidden < least + abs(now_m - before_m) + 0.5) {
			for (int k = 0; k < REFLECTION_HALVINGS; k++) {
				float middle = (before + now) * 0.5;
				if (hidden_by(here + span * middle, projection) > least) {
					now = middle;
				} else {
					before = middle;
				}
			}
			vec2 uv = (here + span * now).xy * 0.5 + 0.5;
			vec2 edge = smoothstep(0.0, 0.12, min(uv, 1.0 - uv));
			return vec4(textureLod(screen, uv, 0.0).rgb, edge.x * edge.y);
		}
		before = now;
		before_m = now_m;
	}
	return vec4(0.0);
}
#endif

// Which way the rings of the drops tilt the water at `p`. Each square of two grids has a drop after another. `pixel_m` is
// how much of the ground a pixel covers there: rings too fine for it would only flicker.
vec2 rings_at(vec2 p, float pixel_m) {
	vec2 tilt = vec2(0.0);
	for (int i = 0; i < 2; i++) {
		float per_m = 4.6 + float(i) * 2.9;
		vec2 grid = p * per_m + float(i) * 7.1;
		vec2 square = floor(grid);
		float luck = fract(sin(dot(square, vec2(127.1, 311.7))) * 43758.5453);
		float turns = TIME * (1.15 + luck * 0.6) + luck * 13.0;
		float age = fract(turns);
		vec2 seed = square + floor(turns) * 0.73;
		vec2 drop = fract(sin(vec2(dot(seed, vec2(269.5, 183.3)), dot(seed, vec2(113.5, 271.9)))) * 43758.5453) - 0.5;
		vec2 from_drop = fract(grid) - 0.5 - drop * 0.45;
		float away = length(from_drop);
		float crest = away - age * 0.46;
		// A ring ends before its square does.
		vec2 to_edge = 0.5 - abs(fract(grid) - 0.5);
		float fades = (1.0 - age) * (1.0 - age) * smoothstep(0.0, 0.12, min(to_edge.x, to_edge.y));
		fades *= smoothstep(0.12, 0.04, pixel_m * per_m);
		tilt += from_drop / max(away, 0.01) * sin(crest * 44.0) * smoothstep(0.11, 0.0, abs(crest)) * fades;
	}
	return tilt;
}

void fragment() {
	vec2 p = at.xz;
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	float away = distance(at, eye);
	bool is_near = away < detail_reach_m;

	vec4 lump = lump_at(p, max(length(dx), length(dy)));
	float lumpy = dot(cover_at(p), lumps_m);
	// From above, the textures would stretch down a bank: there they are read from its side. The clods hide the seam.
	bool is_side = length(slope) + lump.a * 0.5 > 0.95;
	bool is_across = abs(slope.x) > abs(slope.y);
	vec2 q_side = vec2(is_across ? p.y : p.x, -at.y);
	vec2 dh = vec2(dFdx(at.y), dFdy(at.y));
	vec2 q = is_side ? q_side : p;
	vec2 qx = is_side ? vec2(is_across ? dx.y : dx.x, -dh.x) : dx;
	vec2 qy = is_side ? vec2(is_across ? dy.y : dy.x, -dh.y) : dy;

	// The marks: how far down, and which way their sides face.
	vec4 mark = vec4(0.0);
	vec2 rise = vec2(0.0);
	if (is_near) {
		mark = mark_at(p);
	}
	if (is_near && fwidth(mark.b) + mark.b + mark.g > 0.0) {
		float step_m = marks_area.z / float(textureSize(marks, 0).x);
		rise.x = mark_height(mark_at(p + vec2(step_m, 0.0))) - mark_height(mark_at(p - vec2(step_m, 0.0)));
		rise.y = mark_height(mark_at(p + vec2(0.0, step_m))) - mark_height(mark_at(p - vec2(0.0, step_m)));
		rise /= 2.0 * step_m;
	}
	float pressed = min(mark.b, 1.0);
	float left_clods = mix(1.0, LEFT_CLODS, pressed);
	vec2 clods = lump.gb * lumpy * left_clods;

	// Each layer shows where it stands higher than the others.
	vec4 amount = max(cover_at(p + twist(lump, max(lumpy, 0.08))) - 0.1, 0.0);
	amount /= amount.r + amount.g + amount.b + amount.a;
	vec4 detail[LAYERS];
	vec4 rank = vec4(-1000.0);
	for (int i = 0; i < layer_count; i++) {
		if (amount[i] > 0.0) {
			detail[i] = textureGrad(details[i], q / shapes[i].x, qx / shapes[i].x, qy / shapes[i].x);
			rank[i] = detail[i].r + amount[i] * 1.7;
		}
	}
	float top = max(max(rank.r, rank.g), max(rank.b, rank.a)) - 0.22;
	vec4 share = max(rank - top, 0.0);
	share /= max(share.r + share.g + share.b + share.a, 0.0001);
	mix_at = is_side ? vec4(0.0) : share;

	vec3 matter = layer_count == 0 ? vec3(0.0, 0.9, 1.0) : vec3(0.0); // height, roughness and occlusion
	float wet = 0.0;
	for (int i = 0; i < layer_count; i++) {
		if (share[i] > 0.0) {
			matter += vec3((detail[i].r - 0.5) * shapes[i].y, detail[i].gb) * share[i];
			wet += shapes[i].z * share[i];
		}
	}
	matter.x *= is_side ? 0.0 : left_clods;
	low = matter.x + mark_height(mark);

	float pools = textureLod(lumps, p / 9.0 + 0.41, 4.0).a + 0.5;
	// Water stands where the images say, and in the low spots of what is very wet, if it is flat enough.
	float steep = length(slope);
	float level = mix(-0.06, 0.004, smoothstep(0.45, 1.0, wet)) + (pools - 0.55) * 0.05 + lump.r * lumpy * 0.6;
	level -= max(steep - 0.1, 0.0) * 0.25 + max(0.45 - wet, 0.0) * 0.5;
	float ground = low + lump.r * lumpy * left_clods;
	float pond = textureLod(still_water, area_uv(p), 0.0).r - base;
	float depth = max(level, pond) - ground;
	float shore = max(fwidth(depth), 0.002);
	water = smoothstep(-shore, shore, depth);
	vec2 rings = vec2(0.0);
	if (rain > 0.0 && water > 0.0 && away < detail_reach_m) {
		rings = rings_at(p, sqrt(abs(dx.x * dy.y - dx.y * dy.x))) * RINGS * rain * water * smoothstep(detail_reach_m, detail_reach_m * 0.5, away);
	}
#ifdef REFLECTIONS
	float reflects = water * (1.0 - smoothstep(reflected_m * 0.7, reflected_m, away));
	vec4 mirrored = vec4(0.0);
	// An orthogonal camera has no point that its rays leave from: there the water reflects only the sky.
	if (reflects > 0.02 && PROJECTION_MATRIX[3][3] == 0.0) {
		vec3 to_sky = reflect(-VIEW, normalize((VIEW_MATRIX * vec4(-rings.x, 1.0, -rings.y, 0.0)).xyz));
		// Each pixel starts at another place: the gaps between the steps turn into fine noise.
		float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		float slack = 4.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * max(eye.y - at.y, 0.1));
		mirrored = seen_along(VERTEX, to_sky, PROJECTION_MATRIX, 0.2 + grain * 0.8, slack);
	}
	if (reflects * mirrored.a < 0.01) {
		discard;
	}
	ALPHA = reflects * mirrored.a;
#endif

	vec3 color = layer_count == 0 ? vec3(0.32, 0.27, 0.23) : vec3(0.0);
	vec3 bump = layer_count == 0 ? vec3(0.0, 0.0, 1.0) : vec3(0.0);
	for (int i = 0; i < layer_count; i++) {
		if (share[i] > 0.0) {
			vec2 uv = q / shapes[i].x;
			vec2 grad_x = qx / shapes[i].x;
			vec2 grad_y = qy / shapes[i].x;
			vec3 tint = tints[i].rgb * mix(vec3(1.0), pressed_tints[i].rgb, pressed);
			color += textureGrad(colors[i], uv, grad_x, grad_y).rgb * tint * share[i];
			vec2 facing = textureGrad(normals[i], uv, grad_x, grad_y).xy * 2.0 - 1.0;
			bump += vec3(facing, sqrt(max(1.0 - dot(facing, facing), 0.0))) * share[i];
		}
	}
	// Big patches, so the repeats do not show from far.
	color *= 0.8 + 0.4 * (textureLod(lumps, p / 47.0, 3.0).a + 0.5);

	// What is wet is darker, richer and shines. The ground by a puddle is wet too.
	float damp = clamp(wet * mix(0.3, 1.7, smoothstep(0.2, 0.8, pools)) + pressed * wet * 0.4, 0.0, 1.0);
	damp = max(damp, smoothstep(-0.07, -0.01, pond - ground));
	vec3 dry = color;
	float grey = dot(color, vec3(0.3, 0.6, 0.1));
	color = mix(color, mix(vec3(grey), color, 1.1) * 0.45, damp);
	float rough = mix(matter.y, max(matter.y * 0.65, 0.34), damp);
	// Shallow water shows the bottom, and deep water the soil that floats in it.
	color = mix(color, mix(color * 0.8, dry * 0.3, 1.0 - exp(-max(depth, 0.0) * 60.0)), water);
	rough = mix(rough, 0.045, water * water * water);

	whole_slope = slope + clods;
	vec2 lean = (whole_slope + rise) * (1.0 - water) + rings;
	bump.xy *= mix(1.0, 0.3, pressed) * (1.0 - water);
	vec3 across = is_side && is_across ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 along = is_side ? vec3(0.0, -1.0, 0.0) : vec3(0.0, 0.0, 1.0);
	vec3 up = normalize(vec3(-lean.x, 1.0, -lean.y)) * max(bump.z, 0.25) + across * bump.x - along * bump.y;
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = mix(0.3, 0.35, damp);
	shine = 0.08 * SPECULAR;
	// Light hardly gets between the clods and down the marks.
	float shut = mix(1.0, smoothstep(-0.55, 0.1, lump.r), clamp(lumpy * 6.0, 0.0, 0.75));
	AO = mix(matter.z * shut * (1.0 - 0.6 * smoothstep(0.0, 0.05, mark.r)), 1.0, water);
	// Nor to the foot of what stands on the ground. The clods break the edge of that shade.
	float open = 1.0 - textureLod(shade, area_uv(p + twist(lump, 0.1)), 0.0).r;
	AO *= open;
	AO_LIGHT_AFFECT = mix(0.8, 0.3, open);
#ifdef REFLECTIONS
	// As light of its own and not as RADIANCE, which a ReflectionProbe or SDFGI paints over. Without SPECULAR none of
	// them is reflected here. The screen has the exposure of the camera in it already, and EMISSION gets it again.
	float head_on = 0.16 * SPECULAR * SPECULAR;
	float given = mix(head_on, 1.0, pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0));
	EMISSION = mirrored.rgb * given * EXPOSURE;
	SPECULAR = 0.0;
#endif
}

// How much of a light gets to `from` past the relief and the sides of the marks, walking a few centimeters towards it.
float light_past_relief(vec2 from, float from_height, vec2 ground_rise, vec4 amount, vec3 to_light) {
	float flat_length = max(length(to_light.xz), 0.02);
	vec2 way = to_light.xz / flat_length;
	float climb = to_light.y / flat_length - dot(ground_rise, way);
	float over = 0.0;
	for (int i = 1; i <= SHADOW_STEPS; i++) {
		float gone = 0.18 * pow(float(i) / float(SHADOW_STEPS), 1.6);
		vec2 p = from + way * gone;
		vec4 mark = mark_at(p);
		float height = mark_height(mark) + relief_at(p, amount, 0.004 + gone * 0.03, min(mark.b, 1.0));
		over = max(over, (height - from_height - climb * gone) / (0.004 + gone * 0.12));
	}
	return 1.0 - clamp(over, 0.0, 1.0);
}

void light() {
	float facing = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 arriving = ATTENUATION * LIGHT_COLOR / PI;
	if (facing > 0.0 && ATTENUATION > 0.0005) {
		float away = distance(at, eye);
		float reach = detail_reach_m * 0.7;
		if (fine_shadows && away < reach && water < 0.99) {
			vec3 to_light = (INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz;
			vec4 amount = mix_at;
			vec2 ground_rise = whole_slope;
			float from_height = low;
			float seen = light_past_relief(at.xz, from_height, ground_rise, amount, to_light);
			arriving *= mix(seen, 1.0, max(smoothstep(reach * 0.2, reach, away), water));
		}
		DIFFUSE_LIGHT += facing * arriving;
		vec3 between = normalize(LIGHT + VIEW);
		float a = max(ROUGHNESS * ROUGHNESS, 0.004);
		float n_h = clamp(dot(NORMAL, between), 0.0, 1.0);
		float l_h = clamp(dot(LIGHT, between), 0.0, 1.0);
		float d = n_h * n_h * (a * a - 1.0) + 1.0;
		float lobe = a * a / (4.0 * d * d * max(l_h * l_h, 0.1) * (ROUGHNESS + 0.5));
		float fresnel = shine + (1.0 - shine) * pow(1.0 - l_h, 5.0);
		SPECULAR_LIGHT += min(lobe * fresnel * facing, 8.0) * arriving * SPECULAR_AMOUNT;
	}
}
