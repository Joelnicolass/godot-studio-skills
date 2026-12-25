// Draws the stains of a GrassStainMap3D into its map (what the map holds: grass_stain.gdshaderinc).
// Each instance of the MultiMesh is one stain, a square around it; its colour carries how much it
// covers now, how dry it is, its shape's seed and its kind's index. Drawn twice, once per half of the
// map (`layer`), only when a stain falls or changes.
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// How far a square reaches, in radii of its stain (GrassStainMarks.REACH).
const float REACH = 1.7;
// Side of the grid the loose drops stand in, in radii.
const float DROP_CELL = 0.32;

// 0: the upper half (the colour). 1: the lower half (wetness, climb, shade, thickness).
uniform int layer = 0;
// Texels of one half.
uniform vec2 half_size = vec2(256.0);
// By kind (GrassStain). The colour (sRGB) and thick_shade.
uniform vec4 kind_color[16];
// wet, climb, ragged, drops.
uniform vec4 kind_look[16];
// dry_shade, and which silhouette below it uses (-1: the kit's own).
uniform vec4 kind_more[16];
uniform sampler2D shape_0 : filter_linear, repeat_disable;
uniform sampler2D shape_1 : filter_linear, repeat_disable;
uniform sampler2D shape_2 : filter_linear, repeat_disable;
uniform sampler2D shape_3 : filter_linear, repeat_disable;

// The point in radii of the stain, and in texels of this half.
varying vec2 local;
varying vec2 texel;
varying flat vec4 mark;

float hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float low = mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x);
	float high = mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x);
	return mix(low, high, f.y);
}

// The kit's silhouette at `p` (radii): how much it covers (x) and how deep inside it is (y, 0 at the
// edge). Lobes and thin fingers around, a rough edge, and loose drops beyond it.
vec2 splat(vec2 p, float seed, float ragged, float drops) {
	vec2 own = vec2(seed * 61.0, seed * 97.0) + 11.0;
	float far = length(p);
	vec2 way = far > 0.001 ? p / far : vec2(1.0, 0.0);
	float lobes = noise(way * 1.4 + own) - 0.5;
	float fingers = pow(noise(way * 4.5 + own.yx), 3.0);
	float rough = noise(p * 5.0 + own) - 0.5;
	float edge = 1.0 + ragged * (lobes * 0.75 + fingers * 0.7 - 0.2 + rough * 0.45);
	float soft = 0.06 + fwidth(far);
	float cover = 1.0 - smoothstep(edge - soft, edge + soft, far);
	float depth = clamp(1.0 - far / max(edge, 0.1), 0.0, 1.0);
	if (drops > 0.0) {
		vec2 cell = floor(p / DROP_CELL);
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 id = cell + vec2(float(x), float(y));
				float a = hash12(id + own);
				float b = hash12(id + own.yx + 5.0);
				vec2 heart = (id + 0.25 + 0.5 * vec2(a, b)) * DROP_CELL;
				float out_there = smoothstep(0.7, REACH - DROP_CELL * 0.5, length(heart));
				if (hash12(id - own) < drops * (1.0 - out_there)) {
					float size = DROP_CELL * mix(0.42, 0.12, clamp(out_there + b * 0.5, 0.0, 1.0));
					float drop = 1.0 - smoothstep(size - soft * 0.6, size + soft * 0.6, distance(p, heart));
					cover = max(cover, drop);
				}
			}
		}
	}
	return vec2(cover, depth);
}

// A silhouette of the game's: white where it stains.
vec2 drawn(vec2 p, int shape) {
	vec2 uv = p * 0.5 + 0.5;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return vec2(0.0);
	}
	vec4 at;
	if (shape == 0) {
		at = textureLod(shape_0, uv, 0.0);
	} else if (shape == 1) {
		at = textureLod(shape_1, uv, 0.0);
	} else if (shape == 2) {
		at = textureLod(shape_2, uv, 0.0);
	} else {
		at = textureLod(shape_3, uv, 0.0);
	}
	float cover = at.r * at.a;
	return vec2(cover, cover * clamp(1.0 - length(p), 0.0, 1.0));
}

void vertex() {
	local = VERTEX * REACH;
	texel = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - vec2(0.0, float(layer) * half_size.y);
	mark = COLOR;
}

void fragment() {
	// Never into the other half; and the stains end softly at the map's own edge.
	vec2 in_from_edge = min(texel, half_size - texel);
	float inside = min(in_from_edge.x, in_from_edge.y);
	if (inside < 0.0) {
		discard;
	}
	int kind = int(mark.a + 0.5);
	vec4 look = kind_look[kind];
	int shape = int(floor(kind_more[kind].y + 0.5));
	vec2 stain = shape < 0 ? splat(local, mark.z, look.z, look.w) : drawn(local, shape);
	float cover = stain.x * mark.x * smoothstep(0.0, 4.0, inside);
	if (layer == 0) {
		vec3 rgb = kind_color[kind].rgb * (1.0 - kind_more[kind].x * mark.y);
		COLOR = vec4(rgb * cover, cover);
	} else {
		float thick = cover * mix(0.3, 0.75, smoothstep(0.0, 0.6, stain.y));
		vec3 traits = vec3(look.x * (1.0 - mark.y), look.y, kind_color[kind].a);
		COLOR = vec4(traits * thick, thick);
	}
}
