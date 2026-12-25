// The stains example's floor: GrassKit's ground colour, and at the end the stains the blades wear.
// A game's own ground shader adds the same last line.
shader_type spatial;

#include "res://addons/grass_kit/field/grass_ground.gdshaderinc"

uniform vec3 soil_color : source_color = vec3(0.33, 0.27, 0.18);

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = grasskit_ground_color(soil_color, world_position.xz, 1.0);
	ROUGHNESS = 0.95;
	grasskit_ground_stain(world_position.xz, ALBEDO, ROUGHNESS, SPECULAR);
}
