// StrokeKit on a canvas: over the finished 3D picture (Stroke3D) or in a 2D scene (Stroke2D). What the stroke bends is
// all that was drawn before it.

#include "res://addons/stroke_kit/shaders/stroke.gdshaderinc"

varying vec2 paper;
varying flat vec2 part;

void vertex() {
	vec2 at;
	vec2 pieces;
	bool is_drawn = stroke_tile(VERTEX, UV, StrokeEye(0.0), at, pieces);
	VERTEX = is_drawn ? at : vec2(0.0);
	paper = at;
	part = pieces;
}

void fragment() {
	mat2 on_paper = mat2(dFdx(paper), dFdy(paper));
	mat2 to_uv = mat2(dFdx(SCREEN_UV), dFdy(SCREEN_UV)) * inverse(on_paper);
	float start = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float deep;
	COLOR = stroke_paint(paper, part, StrokeEye(0.0), SCREEN_UV, to_uv, length(on_paper[0]), start, deep);
	if (COLOR == vec4(0.0)) {
		discard;
	}
}
