// A spark off a candle: a tiny glowing speck that faces the camera, brighter than white so the glow
// catches it, its colour and fade from its particle (CandleHolder's sparks: yellow, then orange,
// then red as it cools and goes out).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// How many times brighter than white a spark is as it leaves the flame.
uniform float brightness : hint_range(0.0, 40.0, 0.1) = 3.0;

void vertex() {
	// Face the camera, keeping the particle's own size.
	mat4 facing = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	facing = facing * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
}

void fragment() {
	vec2 from_middle = UV * 2.0 - 1.0;
	float speck = exp(-dot(from_middle, from_middle) * 5.0);
	ALBEDO = COLOR.rgb * speck * COLOR.a * brightness;
	ALPHA = 1.0;
}
