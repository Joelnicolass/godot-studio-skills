// A tree's crown made of cards of leaves, lit as one volume (the look of a painted, Ghibli-like
// tree): each card's normal turns toward the normal of a ball around the crown (`crown_soften`), so
// the whole crown has one lit side and one shaded side instead of each card catching the light on
// its own, and the leaves deep inside are darker and cooler than the ones at the rim
// (`crown_inner`, `crown_outer`). Include it in a spatial shader for leaves:
//   #include "res://addons/grass_kit/wind/grass_crown.gdshaderinc"
//   varying vec3 crown_ball;
//   varying vec3 crown_spot;
//   void vertex() {
//       crown_ball = grasskit_crown_ball(VERTEX, MODEL_MATRIX);   // before the wind moves VERTEX
//       crown_spot = grasskit_crown_spot(VERTEX);
//       ...
//   }
//   void fragment() {
//       ...
//       ALBEDO = grasskit_from_linear(colour * grasskit_crown_tint(crown_spot));
//       NORMAL = grasskit_crown_normal(NORMAL, crown_ball, VIEW_MATRIX);
//   }
// The crown is a box in the model's space (`crown_center`, `crown_size`): the ball fills it, so a
// tall crown or a wide one gets a ball of its shape. GrassKit's «Fit crown» (select the tree; or
// GrassCrown.fit_node from code) measures it from the leaves. With no size the material has no crown and
// everything is as before. Both the ball's normal and how deep a leaf is come from where the leaf
// rests, before the wind: a ball that moved with the sway would make the light flicker.
// The vertex stage hands over straight-line quantities (where the leaf is in the ball, and the
// ball's normal before it is made unit length), so they blend exactly across a card of any size;
// the fragment stage measures and normalises them.
// The normal is mixed in fragment(): a card drawn on both sides shows its back with its normal
// turned (Godot does it before fragment() runs), and the crown takes the side of each card that
// faces out of it, so every leaf of a side gets the same light, front or back.
// Material uniforms only, none per instance: it runs on Compatibility and WebGL 2, and the
// MultiMesh custom data stays free (each instance of a model shares its model's crown).
//
// A crown baked in the mesh (GrassKit's «Bake crown», GrassCrown.bake) is lit clump by clump: the
// mesh's normals are the ones of its clumps of leaves, and the red of its vertex colour is the light
// that gets in there. `crown_baked` says so; then the ball is not used, and in fragment():
//       colour *= grasskit_crown_shade(light);   // the vertex colour's red, in a varying
//       NORMAL = grasskit_crown_sides(NORMAL, FRONT_FACING, VERTEX);

#ifndef GRASSKIT_CROWN
#define GRASSKIT_CROWN

#include "res://addons/grass_kit/field/grass_color.gdshaderinc"

group_uniforms crown;
// The mesh brings its crown baked in its normals («Bake crown» sets it): both sides of a card take
// the mesh's normal, and crown_center and crown_size are not read. It also suits a model whose
// author already gave its leaves the normals of the crown.
uniform bool crown_baked = false;
// The centre of the crown's box, in the model's space (m). «Fit crown» writes it.
uniform vec3 crown_center = vec3(0.0);
// The size of the crown's box (m); the ball fills it. 0 on any axis: no crown, each card lit on its
// own. «Fit crown» writes it.
uniform vec3 crown_size = vec3(0.0);
// 0: each card lit by its own normal; 1: the whole crown lit as one ball, the painted look, or clump
// by clump when it is baked (a little less lets each card's own light show through).
uniform float crown_soften : hint_range(0.0, 1.0, 0.01) = 1.0;
// The leaves deep inside the crown: darker and cooler (it multiplies their colour).
uniform vec4 crown_inner : source_color = vec4(0.58, 0.68, 0.76, 1.0);
// The leaves at the rim: lighter and warmer (it multiplies their colour).
uniform vec4 crown_outer : source_color = vec4(1.0, 1.0, 0.92, 1.0);
group_uniforms;

// How far up the ball's normals lean, as a share of the crown's half size: the top of the crown
// catches more of the sky and its underside is not black.
const float GRASSKIT_CROWN_LIFT = 0.25;
// How deep in the crown (0 centre, 1 rim) the inner tint starts giving way to the outer one, and
// where the outer one is whole.
const float GRASSKIT_CROWN_SHELL = 0.25;
const float GRASSKIT_CROWN_RIM = 0.95;

// True when the material lights its crown as one ball (a size on every axis, and none baked).
bool grasskit_crown_on() {
	return !crown_baked && min(crown_size.x, min(crown_size.y, crown_size.z)) > 0.0;
}

// In vertex(), with VERTEX before the wind moves it: where the leaf is in the crown's ball, scaled
// so the ball has radius 1 (its length is how deep the leaf is: 0 at the centre, 1 at the rim).
// Pass it to the fragment in a varying.
vec3 grasskit_crown_spot(vec3 vertex) {
	if (!grasskit_crown_on()) {
		return vec3(0.0);
	}
	return (vertex - crown_center) / (crown_size * 0.5);
}

// In vertex(), with VERTEX before the wind moves it, and MODEL_MATRIX: the ball's normal at this
// leaf, in world space, not yet unit length. Pass it to the fragment in a varying.
vec3 grasskit_crown_ball(vec3 vertex, mat4 model_matrix) {
	if (!grasskit_crown_on()) {
		return vec3(0.0);
	}
	vec3 half_size = crown_size * 0.5;
	// The gradient of |spot|², which a box of any shape stretches, leaning up a little.
	vec3 n = (grasskit_crown_spot(vertex) + vec3(0.0, GRASSKIT_CROWN_LIFT, 0.0)) / half_size;
	// A normal goes to the world by the inverse transpose of the model's basis: right for any scale,
	// a MultiMesh instance's too (MODEL_MATRIX has it in vertex()).
	mat3 basis = mat3(model_matrix[0].xyz, model_matrix[1].xyz, model_matrix[2].xyz);
	mat3 to_world = abs(determinant(basis)) > 1e-12 ? transpose(inverse(basis)) : basis;
	return to_world * n;
}

// In fragment(): NORMAL (the side of the card that faces the camera) turned toward the crown's
// ball by `crown_soften`, from the side of the card that faces out of the crown. `ball` is what
// grasskit_crown_ball() gave; VIEW_MATRIX.
vec3 grasskit_crown_normal(vec3 normal, vec3 ball, mat4 view_matrix) {
	if (!grasskit_crown_on() || crown_soften <= 0.0 || dot(ball, ball) < 1e-12) {
		return normal;
	}
	vec3 outward = normalize((view_matrix * vec4(ball, 0.0)).xyz);
	// The card's side that faces out of the crown, fading to nothing where the card is edge-on to
	// the ball: the light turns smoothly across a card, with no seam.
	vec3 card = normal * clamp(dot(normal, outward) * 4.0, -1.0, 1.0);
	return normalize(mix(card, outward, crown_soften));
}

// In fragment(): what the crown does to a leaf's colour at its depth, in linear (multiply a linear
// colour by it). `spot` is what grasskit_crown_spot() gave. White with no crown.
vec3 grasskit_crown_tint(vec3 spot) {
	if (!grasskit_crown_on()) {
		return vec3(1.0);
	}
	float rim = smoothstep(GRASSKIT_CROWN_SHELL, GRASSKIT_CROWN_RIM, length(spot));
	return mix(grasskit_to_linear(crown_inner.rgb), grasskit_to_linear(crown_outer.rgb), rim);
}

// In fragment(), for a baked crown: the mesh's normal on both sides of the card (Godot turned it on
// the back), mixed with the card's own face by `crown_soften`. `front_facing` is FRONT_FACING and
// `vertex` is VERTEX, both as fragment() has them. With none baked, `normal` as it came.
vec3 grasskit_crown_sides(vec3 normal, bool front_facing, vec3 vertex) {
	if (!crown_baked) {
		return normal;
	}
	vec3 clump = normalize(front_facing ? normal : -normal);
	if (crown_soften >= 1.0) {
		return clump;
	}
	vec3 face = normalize(cross(dFdx(vertex), dFdy(vertex)));
	// The side of the card that faces out of its clump, as in grasskit_crown_normal().
	vec3 card = face * clamp(dot(face, clump) * 4.0, -1.0, 1.0);
	return normalize(mix(card, clump, crown_soften));
}

// In fragment(), for a baked crown: what the crown does to a leaf's colour where `light` (0..1, the
// red of the vertex colour) gets to it, in linear. White with none baked.
vec3 grasskit_crown_shade(float light) {
	if (!crown_baked) {
		return vec3(1.0);
	}
	return mix(grasskit_to_linear(crown_inner.rgb), grasskit_to_linear(crown_outer.rgb), clamp(light, 0.0, 1.0));
}

#endif
