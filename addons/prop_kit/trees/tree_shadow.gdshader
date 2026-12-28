shader_type spatial;
render_mode cull_disabled, unshaded;

// The leaves of the shadow mesh of a tree. Nobody sees them: only the holes between them matter.

uniform sampler2D leaf_color : source_color, filter_linear_mipmap, repeat_disable;

void fragment() {
	ALPHA = textureLod(leaf_color, UV, 2.0).a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
}
