shader_type canvas_item;

// Over the whole picture: old film. `amount` turns it black and white, with contrast, grain and a
// flicker that change on the film's own frames; `black` cuts it to black; `distort` jolts the lens
// (the middle swells, the colours part toward the edges). All at 0: the picture as it is.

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
	vec3 picture;
	if (distort > 0.0) {
		vec2 uv = lens(SCREEN_UV, bulge * distort);
		vec2 apart = (uv - 0.5) * fringe * distort * 2.0;
		picture = vec3(texture(screen, uv + apart).r, texture(screen, uv).g, texture(screen, uv - apart).b);
	} else {
		picture = texture(screen, SCREEN_UV).rgb;
	}
	float frame = floor(TIME * film_fps);
	float grey = dot(picture, vec3(0.2126, 0.7152, 0.0722));
	grey = clamp((grey - 0.45) * contrast + 0.45, 0.0, 1.0);
	grey *= 1.0 + flicker * (hash(vec2(frame, 3.1)) - 0.5);
	grey += grain * (hash(floor(FRAGCOORD.xy / 1.5) + frame * 17.0) - 0.5);
	vec2 centre = SCREEN_UV - 0.5;
	grey *= 1.0 - vignette * smoothstep(0.2, 0.75, length(centre));
	vec3 color = mix(picture, vec3(clamp(grey, 0.0, 1.0)), amount);
	COLOR = vec4(color * (1.0 - black), 1.0);
}
