shader_type canvas_item;
render_mode blend_disabled, unshaded;

// One step of a fire, drawn in its own texture, whose red is the heat. It is born where the shape burns; the air carries
// it up, faster the hotter it is, draws it together and turns it in eddies; and it cools. What the fire leaves behind
// goes on burning where it was. Another texture holds the step before: one cannot read itself.

#include "res://addons/fire_kit/shaders/fire_shape.gdshaderinc"

uniform sampler2D before : hint_default_black, filter_linear, repeat_disable;
// How far the window went since, in its own size.
uniform vec2 shift = vec2(0.0);
// In flame heights a second.
uniform vec2 wind = vec2(0.0);
uniform float dt = 0.016;
// Nothing burned before: what the other texture holds is not a step.
uniform bool is_first = false;
// 1 where the texture keeps 8 bits a channel: the rounding is spread, or a faint heat would never go out.
uniform float dither = 0.0;
uniform float frame = 0.0;

uniform float strength = 1.0;
uniform float fuel = 4.0;
uniform float steady = 0.6;
uniform float sway = 1.0;
uniform float tip = 0.35;

// How fast the air rises, in flame heights a second, and how much faster where it is as hot as 1.
const float RISES = 1.6;
const float RISES_HOT = 1.6;
const float COOLING = 2.2;
// How hard the heat draws the air to it from the sides, and from how far: it makes the flames end in a point.
const float DRAWS = 2.4;
const float DRAWS_FROM = 0.1;

float was(vec2 at) {
	if (is_first || at.x < 0.0 || at.y < 0.0 || at.x > 1.0 || at.y > 1.0) {
		return 0.0;
	}
	return textureLod(before, at, 0.0).r * FIRE_HOTTEST;
}

// Air that turns and neither gathers nor thins out: the slope of the noise, a quarter turn around.
vec2 eddies(vec2 at) {
	const vec2 e = vec2(0.02, 0.0);
	float across = textureLod(noise, at + e.xy, 0.0).r - textureLod(noise, at - e.xy, 0.0).r;
	float along = textureLod(noise, at + e.yx, 0.0).r - textureLod(noise, at - e.yx, 0.0).r;
	return vec2(along, -across) / (2.0 * e.x);
}

float grain(vec2 pixel) {
	vec3 p = fract(vec3(pixel, frame) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z) - 0.5;
}

void fragment() {
	vec2 at = place_at(UV);
	float order = order_at(at);
	float on = caught(order);
	float whole = mix(unbroken(order, gaps.x), unbroken(order, gaps.y), on);
	float here = body_at(at, thickness * mix(mix(0.3, 1.0, unlit), 1.0, on)) * strength * whole;
	// What the fire has not reached burns less, lower and thinner.
	float source = here * (fuel * mix(unlit, 1.0, on) + tip * 4.0 * tip_at(order));
	float least = here * steady * mix(sqrt(unlit), 1.0, on);
	float cools = COOLING * mix(unlit > 0.0 ? mix(4.0, 1.0, unlit) : 1.0, 1.0, on) * mix(mix(1.6, 5.0, on), 1.0, whole);

	vec2 from = UV + shift;
	vec2 per = 1.0 / window.zw;
	vec2 flow = vec2(0.0, -(RISES + RISES_HOT * was(from + vec2(0.0, 0.05) * per)));
	flow.x += DRAWS * (was(from + vec2(DRAWS_FROM, 0.0) * per) - was(from - vec2(DRAWS_FROM, 0.0) * per));
	vec2 turns = eddies(vec2(at.x * 0.29, at.y * 0.23 + time * 0.26)) * 0.115;
	turns += eddies(vec2(at.x * 0.72 + 0.37, at.y * 0.57 + time * 0.93)) * 0.092;
	turns += eddies(vec2(at.x * 1.7 + 0.71, at.y * 1.35 + time * 2.7)) * 0.038;
	flow += turns * sway + wind;
	float heat = was(from - flow * dt * per);

	float breath = 0.45 + 1.1 * air(vec2(at.x * 0.65, at.y * 0.45 + time * 0.9));
	heat = max(0.0, heat - dt * cools * (0.7 + 0.4 * heat * heat) * breath);
	float tongues = clamp(0.34 + (air(vec2(at.x * 0.6, at.y * 0.6 + time * 1.05)) - 0.5) * 3.1, 0.1, 1.05);
	float born = min(max(source * tongues, least), FIRE_HOTTEST);
	heat += max(born - heat, 0.0) * min(1.0, dt * 24.0);
	vec2 rim = min(UV, 1.0 - UV);
	heat *= smoothstep(0.0, 0.03, min(rim.x, rim.y));
	COLOR = vec4(vec3(heat / FIRE_HOTTEST + dither * grain(FRAGCOORD.xy) / 255.0), 1.0);
}
