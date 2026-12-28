shader_type spatial;
render_mode cull_disabled, unshaded;

// The leaves of the shadow mesh of a tree. Nobody sees them: only the holes between them matter.

#include "light_gaps.gdshaderinc"

uniform sampler2D leaf_color : source_color, filter_linear_mipmap, repeat_disable;

varying float cover;

void vertex() {
	cover = gap_cover((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	if (cover < gaps) {
		discard;
	}
	ALPHA = textureLod(leaf_color, UV, 2.0).a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
}
