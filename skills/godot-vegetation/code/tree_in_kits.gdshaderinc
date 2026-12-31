// TreeKit's trees in the wind of GrassKit, giving way to the photos of ImpostorKit. leaves_in_kits.gdshader and
// bark_in_kits.gdshader include it before TreeKit's own shaders. Take out the line of the kit that the game does not have.
#define WITH_GRASSKIT
#define WITH_IMPOSTORKIT

#ifdef WITH_GRASSKIT
// How far a kind of tree leans is its GrassSway, with the bark and the leaves in its `materials`.
#include "res://addons/grass_kit/wind/grass_sway.gdshaderinc"
#define TREE_OWN_WIND

float tree_clock() {
	return grasskit_wind_clock();
}

vec3 tree_wind_way() {
	return vec3(grasskit_wind.x, 0.0, grasskit_wind.y);
}

vec3 tree_lean(vec3 vertex, vec4 color, mat4 model, vec4 custom, out float windy) {
	float gust = grasskit_wind_gust((model * vec4(vertex, 1.0)).xz);
	windy = (0.3 + 0.9 * gust) * grasskit_wind.z;
	float unused = 0.0;
	return grasskit_sway_in(gust, vertex, color, model, custom, unused);
}
#endif

#ifdef WITH_IMPOSTORKIT
// ImpostorSet.hide_far() writes them, or the game: a PropField3D has no nodes for it to find.
uniform float impostor_from_m = 1000000.0;
uniform float impostor_fade_m = 5.0;
#include "res://addons/impostor_kit/shaders/impostor_fade.gdshaderinc"
#define TREE_IS_GONE(away_m, pixel) is_impostor_pixel(away_m, impostor_from_m, impostor_fade_m, pixel)
#ifdef IMPOSTOR_SHOT
#define TREE_PHOTO
#endif
#endif
