shader_type spatial;
render_mode cull_disabled, unshaded;

// The shadow of an impostor: the photo that the light would take, from sheets of its own, and with its real depth, so
// that the model also throws shadows on itself. It is apart from the impostor because a shader that writes DEPTH cannot
// skip what is hidden, and in front of the camera that costs a lot.

#define IMPOSTOR_SHADOW
#include "impostor.gdshaderinc"

// The closest one to the light: a single photo is enough for a shadow.
varying flat int light_photo;

void vertex() {
	IMPOSTOR_VERTEX
	ImpostorPick pick = impostor_pick(impostor_eye);
	int one = pick.parts.x > pick.parts.y ? 0 : 1;
	one = pick.parts[one] > pick.parts.z ? one : 2;
	light_photo = int(pick.photos[one] + 0.5);
}

void fragment() {
	ImpostorHit hit = impostor_meet(light_photo, impostor_at - impostor_eye);
	if (hit.color.a < 0.5) {
		discard;
	}
	vec3 at = VERTEX + impostor_to_view * (hit.at - impostor_at);
	DEPTH = impostor_depth(at - vec3(0.0, 0.0, impostor_shadow_push_m()), PROJECTION_MATRIX);
}
