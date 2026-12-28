shader_type spatial;
render_mode cull_disabled;

// The usual impostor: the photos of a model, lit as its StandardMaterial3D. For a light of your own (leaves that glow, a
// toon ramp), copy this file and put the copy in the material of the ImpostorSet.

#include "impostor.gdshaderinc"

void vertex() {
	IMPOSTOR_VERTEX
}

void fragment() {
	IMPOSTOR_FRAGMENT
	ALBEDO = seen.albedo;
	ROUGHNESS = seen.roughness;
	METALLIC = seen.metallic;
	AO = seen.ao;
	EMISSION = seen.emission;
}
