shader_type canvas_item;

// Over the whole picture: old film. `amount` turns it black and white, with contrast, grain and a
// flicker that change on the film's own frames; `black` cuts it to black; `distort` jolts the lens
// (the middle swells, the colours part toward the edges); `edge` bends the lens's edges for as long
// as it is up (they bow, waver, part their colours and blur; the middle stays sharp);
// `colour_fringe` keeps the parted colours in colour over the black and white. All at 0: the picture
// as it is.

uniform sampler2D screen : hint_screen_texture, filter_linear;
// From the picture's colours (0) to black and white film (1).
uniform float amount : hint_range(0.0, 1.0) = 0.0;
// From the picture (0) to black (1).
uniform float black : hint_range(0.0, 1.0) = 0.0;
uniform float contrast : hint_range(0.5, 3.0) = 1.25;
uniform float grain : hint_range(0.0, 0.5) = 0.12;
uniform float flicker : hint_range(0.0, 0.5) = 0.1;
// How dark the corners go, 0 to 1.
uniform float vignette : hint_range(0.0, 1.0) = 0.5;
// The lens jolt, 0 to 1 (LensJolt drives it).
uniform float distort : hint_range(0.0, 1.0) = 0.0;
// At a full jolt: how much the middle of the picture swells (0.3: a third bigger), and how far the
// red and the blue part at the edges (a share of the screen).
uniform float bulge : hint_range(0.0, 0.9) = 0.3;
uniform float fringe : hint_range(0.0, 0.1) = 0.025;
// The lens's edges, bent for as long as this is up, 0 to 1 (DollReveal drives it).
uniform float edge : hint_range(0.0, 1.0) = 0.0;
// At full `edge`: how far the edges bow (the middle grows by as much, so no border shows), how far
// they waver, how far the red and the blue part there and how far they blur (shares of the screen).
uniform float edge_bow : hint_range(0.0, 1.0) = 0.3;
uniform float edge_waver : hint_range(0.0, 0.05) = 0.005;
uniform float edge_fringe : hint_range(0.0, 0.1) = 0.02;
uniform float edge_blur : hint_range(0.0, 0.2) = 0.05;
// Where the colours part (the jolt's and the edges' fringe), how much of them stays in colour over
// the black and white: 0 grey, as film; 1 a red and a blue ghost on each side of what is lit.
uniform float colour_fringe : hint_range(0.0, 1.0) = 0.0;
// The film's frames a second: the grain and the flicker change this often.
uniform float film_fps : hint_range(1.0, 60.0) = 12.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Where to read the picture for a point: nearer the middle there, so the middle swells; the corners
// stay where they are, with no border.
vec2 lens(vec2 uv, float swell) {
	vec2 from_middle = uv - 0.5;
	return 0.5 + from_middle * (1.0 - swell * (1.0 - 2.0 * dot(from_middle, from_middle)));
}

void fragment() {
	vec2 uv = distort > 0.0 ? lens(SCREEN_UV, bulge * distort) : SCREEN_UV;
	// 0 in the middle, 1 in the corners; its square is (almost) only the edges.
	vec2 from_middle = uv - 0.5;
	float out_r = min(dot(from_middle, from_middle) * 2.0, 1.0);
	float at_edge = out_r * out_r;
	if (edge > 0.0) {
		float bow = edge_bow * edge;
		uv = 0.5 + from_middle * (1.0 + bow * at_edge) / (1.0 + bow);
		uv += edge_waver * edge * at_edge * vec2(sin(uv.y * 23.0 + TIME * 2.3), sin(uv.x * 19.0 + TIME * 1.7));
	}
	vec2 apart = (uv - 0.5) * (fringe * distort + edge_fringe * edge * out_r) * 2.0;
	vec2 smear = (uv - 0.5) * edge_blur * edge * at_edge;
	const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
	vec3 picture = vec3(0.0);
	// Each part's own brightness: the red ghost's, the middle's, the blue ghost's.
	vec3 parts = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 at = uv + smear * (float(i) / 3.0 - 0.5);
		vec3 red_side = texture(screen, at + apart).rgb;
		vec3 middle = texture(screen, at).rgb;
		vec3 blue_side = texture(screen, at - apart).rgb;
		picture += vec3(red_side.r, middle.g, blue_side.b);
		parts += vec3(dot(red_side, LUMA), dot(middle, LUMA), dot(blue_side, LUMA));
	}
	picture *= 0.25;
	parts *= 0.25;
	float frame = floor(TIME * film_fps);
	vec3 film = mix(vec3(dot(picture, LUMA)), parts, colour_fringe);
	film = clamp((film - 0.45) * contrast + 0.45, 0.0, 1.0);
	film *= 1.0 + flicker * (hash(vec2(frame, 3.1)) - 0.5);
	film += grain * (hash(floor(FRAGCOORD.xy / 1.5) + frame * 17.0) - 0.5);
	vec2 centre = SCREEN_UV - 0.5;
	film *= 1.0 - vignette * smoothstep(0.2, 0.75, length(centre));
	vec3 color = mix(picture, clamp(film, 0.0, 1.0), amount);
	COLOR = vec4(color * (1.0 - black), 1.0);
}
