// What burns, the same for the step of the fluid and for its look. Places are measured in flame heights from the node,
// with y down.

const int LINE = 0;
const int RING = 1;
const int IMAGE = 2;
const int BODIES = 3;

const int AROUND = 1;
const int LEFT_TO_RIGHT = 2;
const int BOTTOM_UP = 3;
const int FROM_IMAGE = 4;

// The hottest a fire gets: a texture keeps the heat from 0 to 1.
const float FIRE_HOTTEST = 1.5;
// How uneven the front of a fire that climbs is, in sizes of what it climbs.
const float RAGGED = 0.12;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
// Red, or the alpha: how much burns there. The green says when it catches, from 0 to 1.
uniform sampler2D image : filter_linear, repeat_disable;
uniform sampler2D image_order : filter_nearest, repeat_disable;
uniform bool image_is_alpha = true;

// The corner of the window and its size.
uniform vec4 window = vec4(-1.5, -2.0, 3.0, 2.5);
uniform int shape = 0;
uniform vec2 shape_at = vec2(0.0);
uniform vec2 shape_size = vec2(1.0);
uniform float thickness = 0.1;
// How far the edge of what burns strays, in thicknesses.
uniform float uneven = 0.15;
uniform int catches = 2;
// How far the fire has gone over the shape, from 0 to 1, and how much burns what it has not reached.
uniform float lit = 1.0;
uniform float unlit = 0.0;
// How much of it is cut in pieces: what the fire has not reached (x) and what it has (y). Another cut, other pieces.
uniform vec2 gaps = vec2(0.0);
uniform float cut = 0.0;
uniform float time = 0.0;

float air(vec2 at) {
	return clamp((textureLod(noise, at, 0.0).r - 0.5) * 1.7 + 0.5, 0.0, 1.0);
}

vec2 place_at(vec2 uv) {
	return window.xy + uv * window.zw;
}

// How far a place is from the line or the ring that burns.
float off_line(vec2 p) {
	vec2 from = p - shape_at;
	vec2 half_size = max(shape_size * 0.5, vec2(0.001));
	if (shape == LINE) {
		return length(vec2(max(abs(from.x) - half_size.x, 0.0), from.y));
	}
	return abs(length(from) - half_size.x);
}

// How much of an image, or of the bodies, there is: a half is its edge.
float image_at(vec2 p) {
	vec2 at = shape == BODIES ? (p - window.xy) / window.zw : (p - shape_at) / max(shape_size, vec2(0.001)) + 0.5;
	if (at.x < 0.0 || at.y < 0.0 || at.x > 1.0 || at.y > 1.0) {
		return 0.0;
	}
	vec4 there = textureLod(image, at, 0.0);
	return image_is_alpha ? there.a : there.r;
}

// How much of a `wide` line there is at `p`, with soft edges, or of the image.
float body_at(vec2 p, float wide) {
	if (shape >= IMAGE) {
		return smoothstep(0.25, 0.75, image_at(p));
	}
	float strays = (air(p / max(thickness, 0.01) * 0.11 + vec2(0.0, time * 0.13)) - 0.5) * uneven * thickness;
	return 1.0 - smoothstep(wide * 0.35, wide, off_line(p) + strays);
}

// When the fire gets to `p`, from 0 to 1.
float order_at(vec2 p) {
	vec2 from = p - shape_at;
	vec2 of = from / max(shape_size, vec2(0.001));
	if (catches == AROUND) {
		return fract(atan(from.x, -from.y) / TAU);
	}
	if (catches == FROM_IMAGE) {
		return textureLod(image_order, clamp(of + 0.5, vec2(0.0), vec2(1.0)), 0.0).g;
	}
	float along = catches == BOTTOM_UP ? 0.5 - of.y : of.x + 0.5;
	return shape >= IMAGE ? along + (air(p * 0.45) - 0.5) * RAGGED : along;
}

// How much the fire has caught where it gets at `order`.
float caught(float order) {
	if (lit >= 1.0) {
		return 1.0;
	}
	float gone = shape >= IMAGE && catches != FROM_IMAGE ? lit * (1.0 + RAGGED) - RAGGED * 0.5 : lit;
	return smoothstep(-0.006, 0.014, gone - order) * step(0.001, lit);
}

// 1 where the fire is getting now, less behind it.
float tip_at(float order) {
	return caught(order) * exp(-max(lit - order, 0.0) / 0.035) * smoothstep(1.0, 0.97, lit);
}

// How much of the fire there is, from 0 to 1, when it is cut in pieces.
float unbroken(float order, float broken) {
	if (broken <= 0.0) {
		return 1.0;
	}
	float piece = (textureLod(noise, vec2(order * 4.0, cut * 0.05), 0.0).r - 0.5) * 2.2 + 0.5;
	return smoothstep(broken - 0.05, broken + 0.05, piece);
}
