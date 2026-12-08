// The meadow's ground: two scanned PBR textures (Poly Haven, CC0), the meadow's soil between the
// blades and the forest floor at the foot of each fir (where `forest_mask` says, baked from the
// trees), each read twice at two sizes and turns and blended by a noise, so neither repeats. It
// meets the grass without a seam because it includes GrassKit's grass_ground.gdshaderinc: under the
// drawn blades it takes part of the grass's colour, and where the blades fade it turns into the
// colour the far grass fades to. A big noise breaks the far meadow into lighter and darker patches.
// Forward+ (the lab's renderer): colours are linear as they come.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://addons/grass_kit/field/grass_ground.gdshaderinc"

group_uniforms meadow_soil;
// Only the colours are filtered anisotropically: the relief and the shine are too fine to show
// where it would help, far off and low, and the filter's reads cost there.
uniform sampler2D soil_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D soil_normal : hint_normal, filter_linear_mipmap, repeat_enable;
// Occlusion, roughness, metallic.
uniform sampler2D soil_orm : hint_default_white, filter_linear_mipmap, repeat_enable;
// How many metres one copy of the texture covers.
uniform float soil_tile_m = 2.6;
uniform vec4 soil_tint : source_color = vec4(1.0);
group_uniforms forest_floor;
uniform sampler2D forest_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D forest_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_orm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float forest_tile_m = 3.2;
uniform vec4 forest_tint : source_color = vec4(1.0);
// Where the forest floor shows (red), stretched over `forest_area` (x, z, width, depth).
uniform sampler2D forest_mask : hint_default_black, filter_linear, repeat_disable;
uniform vec4 forest_area = vec4(-130.0, -130.0, 260.0, 260.0);
group_uniforms variation;
// A seamless noise: which copy of each texture shows, and the meadow's patches.
uniform sampler2D patch_noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float patch_size_m = 45.0;
uniform float patch_amount : hint_range(0.0, 1.0, 0.01) = 0.25;
uniform float normal_strength : hint_range(0.0, 2.0, 0.01) = 1.0;
// Pale bands where the gusts cross the ground.
uniform float gust_bands : hint_range(0.0, 0.5, 0.01) = 0.04;
group_uniforms;

// The second read's turn (about 37°) and its normals turned back.
const mat2 TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// A texture set read twice (as is, and turned and bigger) and blended by `pick`: albedo, normal
// (tangent space, -1..1) and ORM. `pick` is 0 or 1 over most of the ground, so each read is made
// only where it shows; the reads take the slopes of `xz` from outside every branch (dx, dy), so a
// branch never blurs or sharpens them.
void read_twice(sampler2D albedo, sampler2D normal, sampler2D orm, vec2 xz, vec2 dx, vec2 dy,
		float tile_m, float pick, out vec3 albedo_out, out vec3 normal_out, out vec3 orm_out) {
	albedo_out = vec3(0.0);
	normal_out = vec3(0.0);
	orm_out = vec3(0.0);
	if (pick < 1.0) {
		vec2 uv = xz / tile_m;
		vec2 ux = dx / tile_m;
		vec2 uy = dy / tile_m;
		albedo_out += textureGrad(albedo, uv, ux, uy).rgb * (1.0 - pick);
		normal_out += (textureGrad(normal, uv, ux, uy).rgb * 2.0 - 1.0) * (1.0 - pick);
		orm_out += textureGrad(orm, uv, ux, uy).rgb * (1.0 - pick);
	}
	if (pick > 0.0) {
		float size = tile_m * 1.37;
		vec2 uv = TURN * xz / size + vec2(0.31, 0.17);
		vec2 ux = TURN * dx / size;
		vec2 uy = TURN * dy / size;
		vec3 normal_b = textureGrad(normal, uv, ux, uy).rgb * 2.0 - 1.0;
		normal_b.xy = transpose(TURN) * normal_b.xy;
		albedo_out += textureGrad(albedo, uv, ux, uy).rgb * pick;
		normal_out += normal_b * pick;
		orm_out += textureGrad(orm, uv, ux, uy).rgb * pick;
	}
	normal_out = normalize(normal_out);
}

void fragment() {
	vec2 xz = world_position.xz;
	vec2 dx = dFdx(xz);
	vec2 dy = dFdy(xz);
	float big = texture(patch_noise, xz / patch_size_m).r;
	float small = texture(patch_noise, xz / (patch_size_m * 0.17) + vec2(0.37, 0.71)).r;
	float pick = smoothstep(0.38, 0.62, small);

	float forest = texture(forest_mask, (xz - forest_area.xy) / forest_area.zw).r;
	forest = smoothstep(0.15, 0.85, forest + (small - 0.5) * 0.5);

	// Each set is read only where it shows: most of the meadow has no forest floor.
	vec3 soil = vec3(0.0);
	vec3 soil_n = vec3(0.0, 0.0, 1.0);
	vec3 soil_orm_v = vec3(1.0);
	if (forest < 1.0) {
		read_twice(soil_albedo, soil_normal, soil_orm, xz, dx, dy, soil_tile_m, pick, soil, soil_n, soil_orm_v);
	}
	vec3 floor_c = vec3(0.0);
	vec3 floor_n = vec3(0.0, 0.0, 1.0);
	vec3 floor_orm = vec3(1.0);
	if (forest > 0.0) {
		read_twice(forest_albedo, forest_normal, forest_orm, xz, dx, dy, forest_tile_m, 1.0 - pick, floor_c, floor_n, floor_orm);
	}

	vec3 ground = mix(soil * soil_tint.rgb, floor_c * forest_tint.rgb, forest);
	ground *= 1.0 + (big - 0.5) * 2.0 * patch_amount;
	float grass = grasskit_painted_grass(xz) * (1.0 - forest * 0.85);
	vec3 colour = grasskit_ground_color(ground, xz, grass);
	ALBEDO = colour * (1.0 + grasskit_ground_bands(xz, gust_bands));

	// Under the drawn blades the soil does not shine against the low sun, and its relief is hidden.
	float cover = grasskit_under_cover(xz, grass);
	vec3 orm = mix(soil_orm_v, floor_orm, forest);
	AO = orm.r;
	ROUGHNESS = mix(orm.g, 1.0, cover);
	SPECULAR = 0.3 * (1.0 - cover * 0.9);
	NORMAL_MAP = normalize(mix(soil_n, floor_n, forest)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = normal_strength * (1.0 - cover * 0.6);
}
