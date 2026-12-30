shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
render_mode blend_premul_alpha;
#endif

// A fire in the 3D world (Flames3D), on a flat sheet: as it was placed, or turned to the camera.
#include "res://addons/fire_kit/shaders/fire_look.gdshaderinc"

const int FIXED = 0;
const int UPRIGHT = 1;

uniform int faces = 0;

void vertex() {
	if (faces != FIXED) {
		vec3 up = MODEL_MATRIX[1].xyz;
		vec3 right = INV_VIEW_MATRIX[0].xyz;
		if (faces == UPRIGHT) {
			bool is_flat = PROJECTION_MATRIX[3][3] != 0.0;
			vec3 to_eye = is_flat ? INV_VIEW_MATRIX[2].xyz : CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
			vec3 across = cross(normalize(up), to_eye);
			right = length(across) > 0.0001 ? normalize(across) : right;
		} else {
			up = INV_VIEW_MATRIX[1].xyz * length(up);
		}
		vec3 place = MODEL_MATRIX[3].xyz + right * length(MODEL_MATRIX[0].xyz) * VERTEX.x + up * VERTEX.y;
		MODELVIEW_MATRIX = VIEW_MATRIX;
		VERTEX = place;
	}
}

void fragment() {
	vec4 look = fire_look(UV);
	float brightest = max(look.r, max(look.g, look.b));
	if (brightest + look.a < 0.001) {
		discard;
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Godot 4.8 does not compile PREMUL_ALPHA_FACTOR here: the light hides what is behind it as much as it shines.
	float cover = clamp(max(look.a, brightest), 0.004, 1.0);
#else
	// So that the fog hides the light of a fire, and does not add its own where there is only light.
	float cover = max(look.a, 0.004);
	PREMUL_ALPHA_FACTOR = cover;
#endif
	ALBEDO = look.rgb / cover;
	ALPHA = cover;
}
