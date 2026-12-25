// For the game's ground shader, so the ground and the grass meet without a seam. Include it with
//   #include "res://addons/grass_kit/field/grass_ground.gdshaderinc"
// GrassKit's far grass fades to a colour between the ground's and the grass's; this gives the
// ground that same colour where the drawn grass ends and beyond it, so the edge never shows, and
// the grass's colour under the drawn blades. It also says where the ground's painted map grows
// grass, so the ground can show its own soil on a painted path. The wind's gusts can cross the
// ground too, as pale bands, and it wears the same stains as the blades. The values are global uniforms
// a GrassField3D writes (the stains, a GrassStainMap3D).

#include "res://addons/grass_kit/field/grass_wind.gdshaderinc"
#include "res://addons/grass_kit/field/grass_color.gdshaderinc"
#include "res://addons/grass_kit/field/grass_stain.gdshaderinc"

// x, y: the field's centre (x, z). z: its radius. w: where its blades start fading to the colour.
global uniform vec4 grasskit_field;
// rgb: the colour the grass reads as from afar (linear). a: how much of it the far grass keeps
// (GrassLook.far_grass).
global uniform vec4 grasskit_grass;
// x: how much the ground under the drawn blades takes the grass's colour (GrassLook.under_grass).
// y: how much of its own light and dark it keeps (under_relief). z: the brightness that counts as
// neither (the look's ground_color, linear). w: how dark the blades' shade leaves it (under_shade).
global uniform vec4 grasskit_under;
// Where grass grows (red), the ground's painted density map, over grasskit_area (x, z, width,
// depth).
global uniform sampler2D grasskit_density;
global uniform vec4 grasskit_area;

// Where the ground's painted map grows grass at `xz` (1 where nothing is painted, 0 outside the
// grass's ground): what to pass as `grass_here`, and where to show the ground's own soil.
float grasskit_painted_grass(vec2 xz) {
	vec2 uv = (xz - grasskit_area.xy) / grasskit_area.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return 0.0;
	}
	return texture(grasskit_density, uv).r;
}

// How much the drawn blades cover the ground at `xz` (0..1), where grass grows by `grass_here`: 1
// under the drawn grass, 0 where it has faded to the far colour. For what the blades would hide,
// such as the ground's shine against a low sun (SPECULAR, ROUGHNESS) and its normal map's relief.
float grasskit_under_cover(vec2 xz, float grass_here) {
	float far = smoothstep(grasskit_field.w, grasskit_field.z, distance(xz, grasskit_field.xy));
	return clamp(grass_here, 0.0, 1.0) * (1.0 - far);
}

// The ground's colour `ground_rgb` (as ALBEDO takes it: a `source_color` uniform or texture) at
// `xz`, where grass grows by `grass_here` (0..1, from the game's own map). Under the drawn blades it
// takes the grass's colour (so the ground between them reads as grass) and lies in their shade;
// from where the blades fade, it goes to the colour the far grass fades to. The same in every
// renderer.
vec3 grasskit_ground_color(vec3 ground_rgb, vec2 xz, float grass_here) {
	float d = distance(xz, grasskit_field.xy);
	float far = smoothstep(grasskit_field.w, grasskit_field.z, d);
	vec3 ground = grasskit_to_linear(ground_rgb);
	float light = dot(ground, vec3(0.2126, 0.7152, 0.0722)) / max(grasskit_under.z, 0.001);
	vec3 under = grasskit_grass.rgb * mix(1.0, clamp(light, 0.3, 2.0), grasskit_under.y);
	vec3 near = mix(ground, under, grasskit_under.x) * (1.0 - grasskit_under.w);
	vec3 meet = mix(ground, grasskit_grass.rgb, grasskit_grass.a);
	vec3 coloured = mix(ground, mix(near, meet, far), clamp(grass_here, 0.0, 1.0));
	return grasskit_from_linear(coloured);
}

// Pale bands where the wind's gusts cross the ground (bigger than on the grass, as from afar):
// multiply the ground's colour by 1.0 + this.
float grasskit_ground_bands(vec2 xz, float amount) {
	return grasskit_wind_gust(xz * 0.5) * grasskit_wind.z * amount;
}

// How much darker a stain is on the ground under the drawn blades than on them: it lies in their shade.
const float GRASSKIT_STAIN_UNDER = 0.45;

// The stains (GrassStainMap3D) over the game's ground, the same the blades wear there. Call it at the
// end of fragment(), once its own colour is done:
//   grasskit_ground_stain(world_position.xz, ALBEDO, ROUGHNESS, SPECULAR);
// Nothing changes where there is no stain. Under the drawn blades it is darker and does not shine, as
// they hide it from the light; on bare ground a wet one shines.
void grasskit_ground_stain(vec2 xz, inout vec3 albedo, inout float roughness, inout float specular) {
	// A render of the ground for its colour map (GrassGlobals.bake_view) sees it clean.
	if (grasskit_field.z > 1e9) {
		return;
	}
	vec4 stain;
	vec2 look;
	if (!grasskit_stain_at(xz, stain, look)) {
		return;
	}
	float hidden = grasskit_under_cover(xz, grasskit_painted_grass(xz));
	float shade = 1.0 - max(grasskit_under.w, GRASSKIT_STAIN_UNDER) * hidden;
	vec3 rgb = grasskit_from_linear(grasskit_to_linear(stain.rgb) * shade);
	// Never half over the ground's own colour: it would mix with it into a third one.
	float cover = smoothstep(0.0, 0.12, stain.a - grasskit_stain_grain(xz) * 0.75);
	float shine = cover * look.x * (1.0 - hidden);
	albedo = mix(albedo, rgb, cover);
	roughness = mix(roughness, GRASSKIT_WET_ROUGHNESS, shine);
	specular = mix(specular, GRASSKIT_WET_SPECULAR, shine);
}
