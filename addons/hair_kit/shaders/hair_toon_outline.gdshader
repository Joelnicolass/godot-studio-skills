// The outline of toon hair: its mesh again, a little larger and turned inside out (an inverted hull),
// drawn in one colour behind the hair. Put a material with it in the toon material's Next Pass. For a
// solid hair mesh: a flat card has no inside, so its outline shows as a ghost card.
shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque;

uniform vec4 outline_color : source_color = vec4(0.06, 0.03, 0.08, 1.0);
// How thick, in pixels on screen at any distance.
uniform float outline_px : hint_range(0.0, 8.0, 0.1) = 2.0;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 view_normal = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 out_way = (PROJECTION_MATRIX * vec4(view_normal, 0.0)).xy;
	if (dot(out_way, out_way) > 1e-8) {
		clip.xy += normalize(out_way) * outline_px * 2.0 / VIEWPORT_SIZE * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
