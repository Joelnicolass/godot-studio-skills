// The wind of a tree, the same for its bark and its leaves: a material that is left out stays still and comes apart.
//
// A game with a wind of its own puts it in here instead: a shader that defines TREE_OWN_WIND and has these three
// functions before it includes the body (bark_body.gdshaderinc, leaves_body.gdshaderinc). README.md has an example.
//   float tree_clock();                      the seconds that what moves on its own counts with
//   vec3 tree_wind_way();                    where the wind blows to, in the world
//   vec3 tree_lean(vec3 vertex, vec4 color, mat4 model, vec4 custom, out float windy);

// A way of the world, or a distance in metres, as the model has it.
vec3 tree_to_model(vec3 way, mat4 model) {
	vec3 size = vec3(length(model[0].xyz), length(model[1].xyz), length(model[2].xyz));
	return transpose(mat3(model)) * way / (size * size);
}

#ifndef TREE_OWN_WIND
group_uniforms wind;
// All of these go with the same numbers in the bark and in the leaves.
// Where the wind blows to on the ground (x, z), and how strong it is: 0 calm, 1 a storm.
uniform vec2 wind_dir = vec2(0.8, 0.6);
uniform float wind_strength : hint_range(0.0, 2.0) = 0.6;
// How far the top of the tree leans in a full gust, and how tall it is (m).
uniform float lean_m : hint_range(0.0, 4.0, 0.05) = 1.0;
uniform float tall_m : hint_range(0.5, 60.0, 0.1) = 22.0;
group_uniforms;

float tree_clock() {
	return TIME;
}

vec3 tree_wind_way() {
	return normalize(vec3(wind_dir.x, 0.0, wind_dir.y));
}

// `vertex` with the whole tree leaning, by the square of its height: the foot of the model goes at its origin. `windy`
// gets how much wind there is there, for what moves on its own.
vec3 tree_lean(vec3 vertex, vec4 color, mat4 model, vec4 custom, out float windy) {
	vec3 at = (model * vec4(vertex, 1.0)).xyz;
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
}
#endif
