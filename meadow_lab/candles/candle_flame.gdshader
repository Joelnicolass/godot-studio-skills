// A candle's flame: a card that turns round its upright axis to face the camera and draws a
// teardrop of light, with no texture: a white core, an orange body that thins to a tip and a blue
// foot. It is brighter than white, so the glow and the glare catch it. A noise rising through it
// makes it ripple from the foot up, its tip lick upwards and now and then tear off; it leans with
// the meadow's wind (GrassKit's wind globals, read by the lab, the only place that joins the
// kits). Its holder's pulse (CandleHolder) makes it brighter and taller with the light it gives.
//
// The card is a QuadMesh of 1 x 1 whose foot is at its origin (center_offset y 0.5); its node's
// scale gives the card's width (x) and the flame's height (y). CandleHolder sets it up.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled,
	skip_vertex_transform;

#include "res://addons/grass_kit/field/grass_wind.gdshaderinc"

// How many times brighter than white the core is.
uniform float brightness : hint_range(0.0, 40.0, 0.1) = 5.0;
uniform vec3 core_color : source_color = vec3(1.0, 0.94, 0.78);
uniform vec3 body_color : source_color = vec3(1.0, 0.5, 0.12);
uniform vec3 foot_color : source_color = vec3(0.22, 0.42, 1.0);
// How far the tip goes with the wind at strength 1, in flame heights.
uniform float wind_lean : hint_range(0.0, 2.0, 0.01) = 0.6;
// How much the flame ripples and licks (0 a still teardrop).
uniform float flicker : hint_range(0.0, 2.0, 0.01) = 1.0;
// The holder's pulse, the same as its light's: 1 at rest, more when it flares, less when it dips.
uniform float pulse = 1.0;

// x: across the card (-1..1). y: up the flame (0 at the foot, 1 at the tip).
varying vec2 v_at;
varying float v_seed;
varying float v_wind;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float width = length(MODEL_MATRIX[0].xyz);
	float height = length(MODEL_MATRIX[1].xyz);
	v_seed = hash(origin * 17.3);
	float t = TIME * (0.9 + v_seed * 0.25) + v_seed * 50.0;
	float y = VERTEX.y;
	v_at = vec2(VERTEX.x * 2.0, y);
	vec3 to_camera = CAMERA_POSITION_WORLD - origin;
	vec3 side = normalize(vec3(to_camera.z, 0.0, -to_camera.x) + vec3(0.0001, 0.0, 0.0));
	// The tip leans with the wind and sways a little on its own; the foot stays on the wick.
	vec2 push = grasskit_wind_push(origin.xz) * wind_lean;
	float pushed = length(push);
	push = pushed > 1.2 ? push / pushed * 1.2 : push;
	v_wind = min(pushed, 1.2);
	push += vec2(sin(t * 3.1) + 0.4 * sin(t * 7.9), cos(t * 2.3) + 0.4 * sin(t * 6.1)) * 0.02 * flicker;
	vec3 lean = vec3(push.x, 0.0, push.y) * height * y * y;
	// Taller as it flares, shorter as it dips, and lower when the wind lays it over.
	float tall = height * (0.6 + 0.4 * pulse) * (1.0 - 0.3 * length(push));
	vec3 world = origin + side * VERTEX.x * width + vec3(0.0, y * tall, 0.0) + lean;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(to_camera), 0.0)).xyz);
}

void fragment() {
	float y = clamp(v_at.y, 0.0, 1.0);
	float t = TIME + v_seed * 31.0;
	// A noise rising through the flame (faster in the wind): it bends the flame more towards its
	// tip, so the flame snakes, and it widens and narrows it.
	float rise = 2.2 + 1.5 * v_wind;
	float n1 = noise(vec2(v_at.x * 1.5 + v_seed * 9.0, y * 3.0 - t * rise));
	float n2 = noise(vec2(v_at.x * 3.1 - v_seed * 5.0, y * 6.0 - t * rise * 1.7));
	float wobble = (n1 - 0.5) + 0.5 * (n2 - 0.5);
	float x = v_at.x - wobble * flicker * 0.25 * y * y;
	// The flame's half width up its height: round at the foot, widest a quarter of the way up, then
	// thinning to a point; the noise breathes it.
	float half_width = 0.62 * smoothstep(0.0, 0.22, y) * mix(1.0, 0.08, smoothstep(0.22, 1.0, y));
	half_width *= 1.0 + flicker * 0.15 * (n2 - 0.5) * y;
	half_width = max(half_width, 0.001);
	float across = x / half_width;
	// The tip licks up and down, and now and then a tongue tears off above it.
	float top = 0.62 + flicker * 0.1 * (n1 - 0.4);
	float body = exp(-across * across * 2.5) * smoothstep(0.0, 0.06, y) * (1.0 - smoothstep(top - 0.1, top + 0.35, y));
	float tongue = smoothstep(0.62, 0.9, n2) * smoothstep(top, top + 0.15, y) * (1.0 - smoothstep(0.85, 1.0, y));
	body += tongue * exp(-across * across * 4.0) * 0.2 * flicker;
	// The core: narrower, lower and white.
	float core_across = x / max(half_width * 0.5, 0.001);
	float core = exp(-core_across * core_across * 3.0) * smoothstep(0.06, 0.2, y)
		* (1.0 - smoothstep(0.25, 0.6, y));
	// The blue foot, round the bottom of the flame.
	float foot = exp(-across * across * 1.5) * (1.0 - smoothstep(0.03, 0.2, y)) * smoothstep(0.0, 0.03, y);
	// A dip turns it a little redder.
	vec3 body_now = mix(body_color * vec3(1.0, 0.8, 0.7), body_color, smoothstep(0.7, 1.0, pulse));
	vec3 colour = body_now * body + core_color * core * 1.6 + foot_color * foot * 0.5;
	ALBEDO = colour * brightness * pulse;
	ALPHA = 1.0;
}
