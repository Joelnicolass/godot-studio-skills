// StrokeKit in the 3D world: walls and bodies hide it. It bends only what is opaque (Godot's screen texture holds
// nothing else), and nothing in Compatibility: writing back what was read there would tonemap it twice.

#define STROKE_WORLD
#include "res://addons/stroke_kit/shaders/stroke.gdshaderinc"

varying vec2 paper;
varying flat vec2 part;

void vertex() {
	vec2 at;
	vec2 pieces;
	float aspect = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
	if (stroke_tile(VERTEX.xy, UV, StrokeEye(VIEW_MATRIX, PROJECTION_MATRIX, aspect), at, pieces)) {
		POSITION = vec4(at.x * 2.0 / aspect, -at.y * 2.0 * sign(PROJECTION_MATRIX[1][1]), 0.5, 1.0);
	} else {
		POSITION = vec4(0.0, 0.0, 0.5, 1.0);
	}
	paper = at;
	part = pieces;
}

void fragment() {
	float aspect = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
	StrokeEye eye = StrokeEye(VIEW_MATRIX, PROJECTION_MATRIX, aspect);
	mat2 on_paper = mat2(dFdx(paper), dFdy(paper));
	mat2 to_uv = mat2(dFdx(SCREEN_UV), dFdy(SCREEN_UV)) * inverse(on_paper);
	float start = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float deep;
	vec4 color = stroke_paint(paper, part, eye, SCREEN_UV, to_uv, length(on_paper[0]), start, deep);
	if (color == vec4(0.0)) {
		discard;
	}
	vec4 clip = PROJECTION_MATRIX * vec4(0.0, 0.0, -max(deep, STROKE_NEAR), 1.0);
	float depth = clip.z / clip.w;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	depth = depth * 0.5 + 0.5;
#endif
	DEPTH = depth;
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
