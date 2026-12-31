shader_type canvas_item;
render_mode unshaded;

// What a hit does to the view: the edges are dragged outwards and split into colours, and whatever isn't burning goes
// dark. Near the hit it stays sharp. Put it on a ColorRect that fills the screen, in a CanvasLayer; on each hit set
// `much` to 1 and `at` to `camera.unproject_position(wound) / viewport_size`, bring `much` back down in half a second,
// and hide the ColorRect at 0: hidden it costs nothing.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float much : hint_range(0.0, 1.0) = 0.0;
uniform vec2 at = vec2(0.5);
uniform float drags : hint_range(0.0, 0.5) = 0.09;
uniform float splits : hint_range(0.0, 1.0) = 0.35;
uniform float dims : hint_range(0.0, 1.0) = 0.6;
const int STEPS = 10;

void fragment() {
	vec2 off = SCREEN_UV - at;
	float away = length(off * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0));
	float edge = smoothstep(0.25, 0.85, away);
	vec2 drag = off * drags * edge * much;
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec3 sum = vec3(0.0);
	for (int i = 0; i < STEPS; i++) {
		float share = (float(i) + jitter) / float(STEPS);
		sum.r += textureLod(screen, SCREEN_UV - drag * (share + splits), 0.0).r;
		sum.g += textureLod(screen, SCREEN_UV - drag * share, 0.0).g;
		sum.b += textureLod(screen, SCREEN_UV - drag * (share - splits), 0.0).b;
	}
	sum /= float(STEPS);
	float burns = smoothstep(0.5, 0.95, max(sum.r, max(sum.g, sum.b)));
	COLOR = vec4(sum * mix(1.0, 1.0 - dims * mix(0.75, 1.0, edge), much * (1.0 - burns)), 1.0);
}
