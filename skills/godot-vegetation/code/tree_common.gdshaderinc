// What the bark and the leaves of a tree share: the wind that leans both, and how both give way to the photos of far
// away. A material of the tree that is left out stays still and comes apart from the rest.
//
// On its own it has a small wind. If the game has these kits, take the slashes out of their line:
//#define WITH_GRASSKIT
//#define WITH_IMPOSTORKIT

#ifdef WITH_GRASSKIT
// The wind of the grass. How far a kind of tree leans is its GrassSway, with the bark and the leaves in its `materials`.
#include "res://addons/grass_kit/wind/grass_sway.gdshaderinc"
#else
group_uniforms wind;
// All of these go with the same numbers in the bark and in the leaves.
// Where the wind blows to on the ground (x, z), and how strong it is: 0 calm, 1 a storm.
uniform vec2 wind_dir = vec2(0.8, 0.6);
uniform float wind_strength : hint_range(0.0, 2.0) = 0.6;
// How far the top of the tree leans in a full gust, and how tall it is (m).
uniform float lean_m : hint_range(0.0, 4.0, 0.05) = 1.0;
uniform float tall_m : hint_range(1.0, 60.0, 0.5) = 22.0;
group_uniforms;
#endif

#ifdef WITH_IMPOSTORKIT
// ImpostorSet.hide_far() writes them.
uniform float impostor_from_m = 1000000.0;
uniform float impostor_fade_m = 5.0;
#include "res://addons/impostor_kit/shaders/impostor_fade.gdshaderinc"
#endif

// The seconds that what moves on its own counts with.
float tree_clock() {
#ifdef WITH_GRASSKIT
	return grasskit_wind_clock();
#else
	return TIME;
#endif
}

// Where the wind blows to, in the world.
vec3 tree_wind_way() {
#ifdef WITH_GRASSKIT
	return vec3(grasskit_wind.x, 0.0, grasskit_wind.y);
#else
	return normalize(vec3(wind_dir.x, 0.0, wind_dir.y));
#endif
}

// A way of the world, or a distance in metres, as the model has it.
vec3 tree_to_model(vec3 way, mat4 model) {
	vec3 size = vec3(length(model[0].xyz), length(model[1].xyz), length(model[2].xyz));
	return transpose(mat3(model)) * way / (size * size);
}

// `vertex` with the whole tree leaning, by the square of its height: the foot of the model goes at its origin. `windy`
// gets how much wind there is there, for what moves on its own. There is none in the photos.
vec3 tree_lean(vec3 vertex, vec4 color, mat4 model, vec4 custom, out float windy) {
	windy = 0.0;
#ifdef IMPOSTOR_SHOT
	return vertex;
#else
	vec3 at = (model * vec4(vertex, 1.0)).xyz;
#ifdef WITH_GRASSKIT
	float gust = grasskit_wind_gust(at.xz);
	windy = (0.3 + 0.9 * gust) * grasskit_wind.z;
	float unused = 0.0;
	return grasskit_sway_in(gust, vertex, color, model, custom, unused);
#else
	// A gust that travels: the same for all of them at once looks like a machine.
	vec3 way = tree_wind_way();
	float gust = smoothstep(0.1, 0.9, 0.5 + 0.5 * sin(dot(at, way) * 0.21 - TIME * 1.1 + sin(at.x * 0.13) * 2.0));
	windy = (0.3 + 0.9 * gust) * wind_strength;
	float high = max(at.y - model[3].y, 0.0) / tall_m;
	float phase = dot(model[3].xz, vec2(1.7, 2.3));
	float sway = 0.75 + 0.25 * sin(TIME * 1.3 + phase);
	float lean = high * high * windy * sway * lean_m;
	// Bent, the top comes down a little, so that it does not stretch.
	return vertex + tree_to_model(way * lean - vec3(0.0, lean * lean / tall_m * 0.5, 0.0), model);
#endif
#endif
}

// Whether this pixel is of the photo that takes over far away. `away_m`: from the camera to the foot of the tree.
bool is_far_photo(float away_m, vec2 pixel) {
#ifdef WITH_IMPOSTORKIT
	return is_impostor_pixel(away_m, impostor_from_m, impostor_fade_m, pixel);
#else
	return false;
#endif
}
