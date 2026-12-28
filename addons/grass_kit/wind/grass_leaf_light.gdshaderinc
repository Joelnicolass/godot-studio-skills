// The light of leaves, for a shader that draws them as cards: what gets through a leaf with the light
// behind it, and how much of the sky each one sees. Include it in a spatial shader:
//   #include "res://addons/grass_kit/wind/grass_leaf_light.gdshaderinc"
//   varying vec3 leaf_face;
//   void fragment() {
//       ...
//       NORMAL = ...;                                   // the crown's (grass_crown.gdshaderinc)
//       leaf_face = grasskit_leaf_face(VERTEX, VIEW);   // or the leaf's own, from a normal map
//       AO = grasskit_leaf_sky(NORMAL, leaf_face, VIEW_MATRIX);
//   }
//   void light() {
//       DIFFUSE_LIGHT += grasskit_leaf_light(NORMAL, leaf_face, LIGHT, VIEW) * ATTENUATION * LIGHT_COLOR / PI;
//   }
// NORMAL says which side of the crown the leaf is on (who is lit), the leaf's own face says whether
// the light comes from behind it. Everything is in view space, as fragment() and light() have it.
// sway_leaves_backlit.gdshader is this on GrassKit's leaves. It runs on Compatibility, Mobile and
// Forward+.

#ifndef GRASSKIT_LEAF_LIGHT
#define GRASSKIT_LEAF_LIGHT

group_uniforms leaf_light;
// How much light goes through a leaf that has it behind, the most when you look toward the light.
uniform float leaf_through : hint_range(0.0, 2.0, 0.01) = 0.9;
// How much the sky's light (the ambient) depends on where a leaf looks: more on the ones that look up,
// less on the ones that look down, which gives the crown its volume where no light reaches. 0: the
// same on all.
uniform float leaf_sky : hint_range(0.0, 1.0, 0.01) = 1.0;
group_uniforms;

// How far past its edge the lit side of a clump goes (0: it ends where it turns away from the light).
const float GRASSKIT_LEAF_WRAP = 0.3;
// The light a leaf that looks down gets from the sky, and one that looks up: 1 is what Godot gives to all.
const float GRASSKIT_LEAF_SKY_LOW = 0.45;
const float GRASSKIT_LEAF_SKY_HIGH = 1.55;

// In fragment(): where the card itself looks, on the side the camera sees (VERTEX, VIEW).
vec3 grasskit_leaf_face(vec3 vertex, vec3 view) {
	vec3 face = normalize(cross(dFdx(vertex), dFdy(vertex)));
	return dot(face, view) < 0.0 ? -face : face;
}

// In light(): how much of a light shows on a leaf (multiply it by ATTENUATION * LIGHT_COLOR / PI).
float grasskit_leaf_light(vec3 normal, vec3 face, vec3 light, vec3 view) {
	float facing = clamp((dot(normal, light) + GRASSKIT_LEAF_WRAP) / (1.0 + GRASSKIT_LEAF_WRAP), 0.0, 1.0);
	float behind = clamp(-dot(face, light), 0.0, 1.0);
	float toward = clamp(-dot(view, light), 0.0, 1.0);
	return facing * facing + behind * (0.35 + toward * toward * toward) * leaf_through;
}

// In fragment(), for AO: how much of the sky's light a leaf gets (VIEW_MATRIX).
float grasskit_leaf_sky(vec3 normal, vec3 face, mat4 view_matrix) {
	float up = clamp(0.5 + 0.25 * dot(normal + face, normalize(view_matrix[1].xyz)), 0.0, 1.0);
	return mix(1.0, mix(GRASSKIT_LEAF_SKY_LOW, GRASSKIT_LEAF_SKY_HIGH, up * up), leaf_sky);
}

#endif
