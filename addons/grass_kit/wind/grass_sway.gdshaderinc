// GrassKit's wind on any mesh that is not grass: trees, bushes, maize, flowers, fences. It reads the
// same wind as the blades (grass_wind.gdshaderinc), so grass, props and particles move as one.
// Include it in a spatial shader and move the vertex in vertex():
//   #include "res://addons/grass_kit/wind/grass_sway.gdshaderinc"
//   float now = TIME;  // so that Godot knows that it moves (see grass_wind.gdshaderinc)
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
// The branches move by where they are in the model, so wood and leaves with the same `branch_*` stay
// together (a GrassSway can write them to all its materials).
// Leaves drawn as cards, in a mesh that knows where each one grows from, can shake around that point
// instead of bending (`leaf_shake`): grasskit_leaf_sway() moves that point with the plant and turns
// the card around it.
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
// Leaves, and the wood of their branches: how far the crown's outer parts sway around the trunk, as a
// share of the bend, at `branch_reach_m` from it.
uniform float branch_sway : hint_range(0.0, 0.5, 0.005) = 0.0;
// The branches' beat (Hz).
uniform float branch_hz : hint_range(0.0, 4.0, 0.05) = 0.7;
// Distance from the trunk where the branches sway fully (m).
uniform float branch_reach_m : hint_range(0.1, 20.0, 0.1) = 4.0;
// Leaves: a quick ripple of their own, as a share of the bend, at the top in a full gust.
uniform float flutter : hint_range(0.0, 0.5, 0.005) = 0.0;
// Leaves: how many times a second the ripple flaps.
uniform float flutter_hz : hint_range(0.0, 8.0, 0.05) = 2.5;
// Leaves: the length of one ripple along the plant (m); shorter = busier leaves.
uniform float flutter_wavelength_m : hint_range(0.1, 10.0, 0.05) = 1.5;
// grasskit_leaf_sway(): how far each leaf turns around where it grows, in a full gust at strength 1.
uniform float leaf_shake : hint_range(0.0, 90.0, 0.5) = 0.0;
// How many times a second it shakes, more or less: each leaf has its own beat.
uniform float leaf_shake_hz : hint_range(0.0, 8.0, 0.05) = 1.6;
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

// grasskit_sway() in a gust that was already read.
vec3 grasskit_sway_in(float gust, vec3 vertex, vec4 color, mat4 model, vec4 custom, out float gust_out) {
	gust_out = 0.0;
	vec4 data = grasskit_sway_data(custom);
	float bend_m = data.z;
	float height_m = max(data.w, 0.05);
	bool is_still = bend_m <= 0.0 && data.x <= 0.0;
	if (is_still && grasskit_wave_shape.x <= 0.0) {
		return vertex;
	}
	vec3 scale2 = max(
		vec3(dot(model[0].xyz, model[0].xyz), dot(model[1].xyz, model[1].xyz), dot(model[2].xyz, model[2].xyz)),
		vec3(0.000001));
	vec3 local_m = vertex * sqrt(scale2);
	vec3 wave = grasskit_wave_offset((model * vec4(vertex, 1.0)).xz, local_m.y);
	if (is_still) {
		return vertex + (transpose(mat3(model)) * wave) / scale2;
	}
	float h = clamp(local_m.y / height_m, 0.0, 1.0);
	float weight = bend_from_color ? color.r : h * h;
	float phase = grasskit_hash(grasskit_spot(model)) * TAU;
	float t = grasskit_wind_clock();
	float strength = grasskit_wind.z;
	vec2 dir = grasskit_wind.xy;
	vec2 across = vec2(-dir.y, dir.x);
	gust_out = gust * strength * (bend_from_color ? color.r : h);

	// 1. Bend: the breeze plus the gusts, read where the vertex stands; bend_m in a full gust at
	// strength 1.
	vec2 push = grasskit_wind_push_of(gust) * bend_m / GRASSKIT_FULL_PUSH;
	// 2. Wobble: back and forth along the wind, a little across it, livelier in a gust.
	float wobble_rad = t * data.y * TAU + phase;
	float swell = strength * (0.5 + gust);
	push += (dir * sin(wobble_rad)
			+ across * GRASSKIT_WOBBLE_ACROSS * sin(wobble_rad * GRASSKIT_WOBBLE_ACROSS_RATE + 1.7))
			* data.x * swell;
	vec3 offset = vec3(push.x, 0.0, push.y) * weight;

	// 3. Branches: the outer crown bobs and sways around the trunk, each side at its own beat.
	if (branch_sway > 0.0) {
		float from_trunk = length(local_m.xz);
		float reach = clamp(from_trunk / branch_reach_m, 0.0, 1.5);
		// The side of the crown as a direction, and that direction turned twice and three times as far:
		// each side at its own beat, with no seam and no angle to work out.
		vec2 side = from_trunk > 0.0001 ? local_m.xz / from_trunk : vec2(1.0, 0.0);
		vec2 twice = vec2(side.x * side.x - side.y * side.y, 2.0 * side.x * side.y);
		vec2 thrice = vec2(twice.x * side.x - twice.y * side.y, twice.x * side.y + twice.y * side.x);
		float beat = t * branch_hz * TAU + phase;
		float bob_beat = beat * GRASSKIT_BRANCH_BOB_RATE + 0.9;
		vec3 bob = vec3(dir.x, 0.0, dir.y) * dot(vec2(sin(beat), cos(beat)), twice)
				+ vec3(0.0, GRASSKIT_BRANCH_BOB, 0.0) * dot(vec2(sin(bob_beat), cos(bob_beat)), thrice);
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
	offset += wave;
	// The world offset in the model's space: M = R S, so M^-1 d = S^-1 R^T d = (M^T d) / scale^2.
	return vertex + (transpose(mat3(model)) * offset) / scale2;
}

// `vertex` (model space) moved by the wind, for a model at `model` with vertex colour `color` and
// MultiMesh custom data `custom` (vec4(0.0) for a model drawn on its own). `gust_out` gets the gust
// at the vertex (0..1, times the wind's strength and how high up the model it is), for a shader
// that lightens its leaves in a gust. Any scale, even different on each axis (no shear).
vec3 grasskit_sway(vec3 vertex, vec4 color, mat4 model, vec4 custom, out float gust_out) {
	vec4 data = grasskit_sway_data(custom);
	// What stands still reads no wind.
	float gust = data.x > 0.0 || data.z > 0.0 ? grasskit_wind_gust((model * vec4(vertex, 1.0)).xz) : 0.0;
	return grasskit_sway_in(gust, vertex, color, model, custom, gust_out);
}

// The same for a card of leaves that grows from `anchor` (model space): it goes where the plant takes
// that point, and there it turns, lifted and twisted by the wind (`leaf_shake`). It moves whole, so it
// neither stretches nor leaves its branch. `turn` (0..1) is a random number of the card: its own beat.
vec3 grasskit_leaf_sway(vec3 vertex, vec3 anchor, float turn, vec4 color, mat4 model, vec4 custom, out float gust_out) {
	float gust = grasskit_wind_gust((model * vec4(anchor, 1.0)).xz);
	vec3 held = grasskit_sway_in(gust, anchor, color, model, custom, gust_out);
	vec3 arm = vertex - anchor;
	if (leaf_shake <= 0.0) {
		return held + arm;
	}
	// The wind and its side, as the model sees them.
	mat3 to_model = transpose(mat3(model));
	vec3 along = normalize(to_model * vec3(grasskit_wind.x, 0.0, grasskit_wind.y));
	vec3 up = normalize(to_model * vec3(0.0, 1.0, 0.0));
	vec3 side = cross(up, along);
	float beat = grasskit_wind_clock() * leaf_shake_hz * TAU * mix(0.75, 1.25, turn) + turn * 97.0;
	float quick = sin(beat * 2.7 + turn * 31.0);
	// It leans over with the gust, and flaps and twists around there.
	float lift = 0.45 * gust + (sin(beat) * 0.4 + quick * 0.15) * (0.3 + 0.7 * gust);
	float twist = (sin(beat * 0.83 + 2.0) * 0.4 + quick * 0.2) * (0.3 + 0.7 * gust);
	vec3 axis = side * lift + up * twist;
	float angle = length(axis);
	if (angle < 1e-5) {
		return held + arm;
	}
	axis /= angle;
	angle *= radians(leaf_shake) * grasskit_wind.z;
	return held + arm * cos(angle) + cross(axis, arm) * sin(angle) + axis * dot(axis, arm) * (1.0 - cos(angle));
}

#endif
