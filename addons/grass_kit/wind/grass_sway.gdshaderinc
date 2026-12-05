// GrassKit's wind on any mesh that is not grass: trees, bushes, maize, flowers, fences. It reads the
// same wind as the blades (grass_wind.gdshaderinc), so grass, props and particles move as one.
// Include it in a spatial shader and move the vertex in vertex():
//   #include "res://addons/grass_kit/wind/grass_sway.gdshaderinc"
//   float gust = 0.0;
//   VERTEX = grasskit_sway(VERTEX, COLOR, MODEL_MATRIX, INSTANCE_CUSTOM, gust);
// The model's foot must be at its origin: it bends from there. It moves in layers:
//   1. Bend: the model leans away from the wind from its foot, by the square of its height (or by
//      the red of its vertex colour with `bend_from_color`: a tuft painted dark at the root and
//      light at the tip). It swells with the gusts read at each vertex's ground point, so a gust
//      rolls over the crowns in step with the grass.
//   2. Wobble: a slower back-and-forth of the whole model, along the wind and a little across it,
//      at its own phase (a hash of where it stands), so neighbours never move as one.
//   3. Branches (`branch_sway`, for leaves): the crown's outer parts bob around the trunk, each
//      side at its own beat.
//   4. Flutter (`flutter`, for leaves): a quick ripple along the plant, stronger in a gust.
// How far each kind bends and wobbles comes from its GrassSway: in a MultiMesh, through the
// instance custom data (GrassSway.write_to), so a tree's bark and leaves, two materials, bend as
// one; a model drawn on its own (no custom data) takes the material's sway_* uniforms, which its
// GrassSway writes (its `materials`). Branches and flutter are shares of the kind's bend, so one
// material shared by a tall and a short kind stays light on the short one. The phase and the shade
// come from where the model stands: for props that stand still (a moving one changes phase as it
// crosses each quarter metre). Vertex shader only, no uniform per instance: it runs on Compatibility
// and WebGL 2.
//
// Adapted from the Agsy runner (field-game, prop_wind.gdshaderinc), itself from Albores.

#ifndef GRASSKIT_SWAY
#define GRASSKIT_SWAY

#include "res://addons/grass_kit/field/grass_wind.gdshaderinc"

group_uniforms wind;
// A model drawn on its own (no MultiMesh custom data): its GrassSway's bend_m (written by it).
uniform float sway_bend_m : hint_range(0.0, 4.0, 0.01) = 0.0;
// A model drawn on its own: its GrassSway's height_m.
uniform float sway_height_m : hint_range(0.05, 40.0, 0.05) = 1.0;
// A model drawn on its own: its GrassSway's wobble_m.
uniform float sway_wobble_m : hint_range(0.0, 2.0, 0.01) = 0.0;
// A model drawn on its own: its GrassSway's wobble_hz.
uniform float sway_wobble_hz : hint_range(0.0, 3.0, 0.01) = 0.5;
// The farthest the model leans sideways, as a share of its height: past it a shape would break.
uniform float max_lean : hint_range(0.05, 1.0, 0.01) = 0.45;
// Leaves: how far the crown's outer parts sway around the trunk, as a share of the bend, at
// `branch_reach_m` from it.
uniform float branch_sway : hint_range(0.0, 0.5, 0.005) = 0.0;
// Leaves: the branches' beat (Hz).
uniform float branch_hz : hint_range(0.0, 4.0, 0.05) = 0.7;
// Leaves: distance from the trunk where the branches sway fully (m).
uniform float branch_reach_m : hint_range(0.1, 20.0, 0.1) = 4.0;
// Leaves: a quick ripple of their own, as a share of the bend, at the top in a full gust.
uniform float flutter : hint_range(0.0, 0.5, 0.005) = 0.0;
// Leaves: how many times a second the ripple flaps.
uniform float flutter_hz : hint_range(0.0, 8.0, 0.05) = 2.5;
// Leaves: the length of one ripple along the plant (m); shorter = busier leaves.
uniform float flutter_wavelength_m : hint_range(0.1, 10.0, 0.05) = 1.5;
// Bend by the red of the vertex colour (0 root, 1 tip) instead of by height.
uniform bool bend_from_color = false;
group_uniforms;

// The wind's push in a full gust at strength 1 (grasskit_wind_push: 0.35 + 1.1): the bend is
// bend_m there.
const float GRASSKIT_FULL_PUSH = 1.45;
// The wobble's share across the wind (the rest goes along it), and that part's rate.
const float GRASSKIT_WOBBLE_ACROSS = 0.45;
const float GRASSKIT_WOBBLE_ACROSS_RATE = 0.73;
// The branches' bob: up and down as a share of their sway, at its own rate.
const float GRASSKIT_BRANCH_BOB = 0.6;
const float GRASSKIT_BRANCH_BOB_RATE = 1.31;
// The flutter's mix: the up-and-down flap (share and rate), and the share along the wind.
const float GRASSKIT_FLUTTER_UP = 0.8;
const float GRASSKIT_FLUTTER_UP_RATE = 1.37;
const float GRASSKIT_FLUTTER_ALONG = 0.5;

// A hash of a ground point, 0..1, with no sine: stable far from the origin.
float grasskit_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// The spot a model stands on, to a quarter metre: its phase and shade do not change as it moves a
// little.
vec2 grasskit_spot(mat4 model) {
	return floor(model[3].xz * 4.0);
}

// The model's sway: its MultiMesh custom data (x wobble m, y wobble Hz, z bend m, w height m), or
// the material's when it has none.
vec4 grasskit_sway_data(vec4 custom) {
	if (all(equal(custom, vec4(0.0)))) {
		return vec4(sway_wobble_m, sway_wobble_hz, sway_bend_m, sway_height_m);
	}
	return custom;
}

// A shade of the model, 0..1, from where it stands: two models of one kind are not the same colour.
float grasskit_sway_shade(mat4 model) {
	return grasskit_hash(grasskit_spot(model) + vec2(17.3, 5.1));
}

// `vertex` (model space) moved by the wind, for a model at `model` with vertex colour `color` and
// MultiMesh custom data `custom` (vec4(0.0) for a model drawn on its own). `gust_out` gets the gust
// at the vertex (0..1, times the wind's strength and how high up the model it is), for a shader
// that lightens its leaves in a gust. Any scale, even different on each axis (no shear).
vec3 grasskit_sway(vec3 vertex, vec4 color, mat4 model, vec4 custom, out float gust_out) {
	gust_out = 0.0;
	vec4 data = grasskit_sway_data(custom);
	float bend_m = data.z;
	float height_m = max(data.w, 0.05);
	if (bend_m <= 0.0 && data.x <= 0.0) {
		return vertex;
	}
	vec3 scale2 = max(
		vec3(dot(model[0].xyz, model[0].xyz), dot(model[1].xyz, model[1].xyz), dot(model[2].xyz, model[2].xyz)),
		vec3(0.000001));
	vec3 local_m = vertex * sqrt(scale2);
	float h = clamp(local_m.y / height_m, 0.0, 1.0);
	float weight = bend_from_color ? color.r : h * h;
	vec3 world = (model * vec4(vertex, 1.0)).xyz;
	float phase = grasskit_hash(grasskit_spot(model)) * TAU;
	float t = grasskit_wind_time;
	float strength = grasskit_wind.z;
	vec2 dir = grasskit_wind.xy;
	vec2 across = vec2(-dir.y, dir.x);
	float gust = grasskit_wind_gust(world.xz);
	gust_out = gust * strength * (bend_from_color ? color.r : h);

	// 1. Bend: the breeze plus the gusts, read where the vertex stands; bend_m in a full gust at
	// strength 1.
	vec2 push = grasskit_wind_push(world.xz) * bend_m / GRASSKIT_FULL_PUSH;
	// 2. Wobble: back and forth along the wind, a little across it, livelier in a gust.
	float wobble_rad = t * data.y * TAU + phase;
	float swell = strength * (0.5 + gust);
	push += (dir * sin(wobble_rad)
			+ across * GRASSKIT_WOBBLE_ACROSS * sin(wobble_rad * GRASSKIT_WOBBLE_ACROSS_RATE + 1.7))
			* data.x * swell;
	vec3 offset = vec3(push.x, 0.0, push.y) * weight;

	// 3. Branches: the outer crown bobs and sways around the trunk, each side at its own beat.
	if (branch_sway > 0.0) {
		float reach = clamp(length(local_m.xz) / branch_reach_m, 0.0, 1.5);
		float side = atan(local_m.z, local_m.x);
		float beat = t * branch_hz * TAU + phase + side * 2.0;
		vec3 bob = vec3(dir.x, 0.0, dir.y) * sin(beat)
				+ vec3(0.0, GRASSKIT_BRANCH_BOB, 0.0) * sin(beat * GRASSKIT_BRANCH_BOB_RATE + 0.9);
		offset += bob * branch_sway * bend_m * reach * h * swell;
	}
	// 4. Flutter: a ripple that runs along the plant, flapping up and across.
	if (flutter > 0.0) {
		float along = dot(local_m, vec3(0.55, 0.7, 0.45)) * TAU / flutter_wavelength_m;
		float flap = t * flutter_hz * TAU + phase;
		float a = sin(flap + along);
		float b = sin(flap * GRASSKIT_FLUTTER_UP_RATE - along * 1.21 + 2.1);
		vec3 shake = vec3(across.x, 0.0, across.y) * a + vec3(0.0, GRASSKIT_FLUTTER_UP, 0.0) * b
				+ vec3(dir.x, 0.0, dir.y) * GRASSKIT_FLUTTER_ALONG * a * b;
		float lift = bend_from_color ? color.r : h;
		offset += shake * flutter * bend_m * lift * strength * (0.35 + gust * 1.4);
	}

	// Never lean sideways past max_lean of the height: big gusts bend, they do not break the shape.
	float lean = length(offset.xz);
	float most = max_lean * height_m;
	if (lean > most) {
		offset.xz *= most / lean;
		lean = most;
	}
	// Bent, the top dips a little, so it arcs instead of stretching.
	offset.y -= lean * lean / height_m * 0.5;
	// The world offset in the model's space: M = R S, so M^-1 d = S^-1 R^T d = (M^T d) / scale^2.
	return vertex + (transpose(mat3(model)) * offset) / scale2;
}

#endif
