// SkyKit's cloud shadows for a game's own spatial shaders: how much of a directional light reaches a
// point under the cloud deck (sky_deck.gdshaderinc), the same deck the sky's clouds draw, so the
// shadow falls under its cloud and drifts with it. A SkyCloudShadows writes skykit_shadows:
//   x how dark a shadow is (0 none, 1 black where only that light lit),
//   y how far from the camera they reach, in metres (they fade out before it; 0: no limit),
//   z 1 while SkyCloudShadows draws them on everything (its pass): these functions then give 1, so
//     nothing is shadowed twice,
//   w unused.
// With no deck (no cloud layer casts one) everything is in the open.
//
// In light(), only for directional lights (the sun, the moon), lighting as Godot's docs do (light()
// has no VERTEX: the world position comes from vertex() in a varying):
//
//   #include "res://addons/sky_kit/shaders/sky_shadows.gdshaderinc"
//   varying vec3 world_position;
//   void vertex() {
//       world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
//   }
//   void light() {
//       float cloud = LIGHT_IS_DIRECTIONAL ? skykit_cloud_light_at(world_position, LIGHT, INV_VIEW_MATRIX) : 1.0;
//       DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI * cloud;
//   }
//
// Or, with Godot's own lighting, in fragment() (it darkens the surface's colour, ambient light too,
// as the pass does):
//
//   ALBEDO *= skykit_cloud_shade_view(VERTEX, INV_VIEW_MATRIX);

#ifndef SKYKIT_SHADOWS
#define SKYKIT_SHADOWS

#include "res://addons/sky_kit/shaders/sky_deck.gdshaderinc"

// 1 near the camera, fading to 0 at skykit_shadows.y metres (none: 1).
float skykit_shadows_fade(vec3 world, vec3 camera) {
	float reach = skykit_shadows.y;
	if (reach <= 0.0) {
		return 1.0;
	}
	return 1.0 - smoothstep(reach * 0.6, reach, distance(world.xz, camera.xz));
}

// How much of a directional light from `toward` (world, unit, toward the light) reaches a point of
// the world, seen from `camera`: 1 in the open, 1 - darkness under a cloud.
float skykit_cloud_light(vec3 world, vec3 toward, vec3 camera) {
	if (skykit_shadows.z > 0.5) {
		return 1.0;
	}
	return skykit_deck_light(world, toward, skykit_shadows.x * skykit_shadows_fade(world, camera));
}

// The same in light(): a world position (a varying from vertex()), LIGHT and INV_VIEW_MATRIX.
float skykit_cloud_light_at(vec3 world, vec3 light, mat4 inv_view) {
	vec3 toward = normalize((inv_view * vec4(light, 0.0)).xyz);
	return skykit_cloud_light(world, toward, inv_view[3].xyz);
}

// How much the sun's light leaves of a point (its light from skykit_sun): multiply ALBEDO by it. 1
// with the sun off or under the horizon.
float skykit_cloud_shade(vec3 world, vec3 camera) {
	vec3 sun = normalize(skykit_sun.xyz);
	if (skykit_sun.w <= 0.0 || sun.y <= 0.0) {
		return 1.0;
	}
	return mix(1.0, skykit_cloud_light(world, sun, camera), smoothstep(0.0, 0.08, sun.y));
}

// The same from fragment()'s view-space VERTEX and INV_VIEW_MATRIX.
float skykit_cloud_shade_view(vec3 vertex, mat4 inv_view) {
	return skykit_cloud_shade((inv_view * vec4(vertex, 1.0)).xyz, inv_view[3].xyz);
}

#endif
