// Draws the photos of an ImpostorSet. A shader of your own needs two lines, and the rest is up to it:
//
//   uniform float my_own;
//   #include "res://addons/impostor_kit/shaders/impostor.gdshaderinc"
//   void vertex() {
//       IMPOSTOR_VERTEX
//   }
//   void fragment() {
//       IMPOSTOR_FRAGMENT
//       ALBEDO = seen.albedo;
//   }
//
// IMPOSTOR_VERTEX turns the quad to the camera. IMPOSTOR_FRAGMENT declares `Impostor seen`, what this pixel sees, and
// drops the pixels that are empty or that the real model still draws. See `impostor.gdshader`.
// Write your uniforms before the include: after it, Godot mixes up the ones named like a variable in here, and says nothing.

#include "impostor_fade.gdshaderinc"

const int IMPOSTOR_MODELS = 32;
const float IMPOSTOR_SHADOW_PUSH = 0.05;


// ImpostorSet fills all of these.
group_uniforms Photos;
// Color, and in alpha what is solid.
uniform sampler2DArray impostor_color : source_color, filter_linear_mipmap, repeat_disable;
// The normal in the axes of the model, and in alpha how close to the photo it is.
uniform sampler2DArray impostor_shape : filter_linear_mipmap, repeat_disable;
// Occlusion, roughness, metallic, and in alpha how little it glows: images lose the color of what is transparent.
uniform sampler2DArray impostor_matter : hint_default_white, filter_linear_mipmap, repeat_disable;
// Of each model: its middle, and half of its width.
uniform vec4 impostor_middles[32];
// Of each model: half of its height, half of the height and of the depth of its photos, and how wide its foot is.
uniform vec4 impostor_sizes[32];
// How many sides and heights there are, and the angles of the lowest and the highest.
uniform vec4 impostor_turns = vec4(24.0, 4.0, 0.0, 1.0);
// Columns and rows of photos in each layer.
uniform vec2 impostor_grid = vec2(12.0, 8.0);
// Off: the closest photos melt into each other. On: each pixel takes one of them, which is sharper but needs TAA.
uniform bool impostor_grain = false;
uniform float impostor_from_m = 20.0;
uniform float impostor_fade_m = 5.0;
group_uniforms;

// What a pixel sees of a model.
struct Impostor {
	float alpha;
	vec3 albedo;
	vec3 normal; // in view space
	float ao;
	float roughness;
	float metallic;
	vec3 emission;
	vec3 at; // from the origin of the model, in its own axes
	float most; // how much there is of the photo that `at` comes from
};

// Where a line of sight meets a photo: its place in the sheets, the point in the axes of the model and from its middle, and
// what the photo has there.
struct ImpostorHit {
	vec3 place;
	vec3 at;
	vec4 color;
	vec4 shape;
};

// The three photos taken from closest to where something is seen, and how much there is of each one.
struct ImpostorPick {
	vec3 photos;
	vec3 parts;
};

varying flat int impostor_model;
// In the axes of the model and from its middle: the camera, and this point of the quad.
varying flat vec3 impostor_eye;
varying vec3 impostor_at;
varying flat mat3 impostor_to_view;
varying flat float impostor_blur;
varying flat float impostor_away_m;

// Where the camera is for a model, even if it has no perspective.
vec3 impostor_eye_of(int model, mat4 model_matrix, mat4 inv_view, mat4 projection) {
	mat4 to_model = inverse(model_matrix);
	if (projection[3][3] > 0.5) {
		vec3 way = normalize(mat3(to_model) * inv_view[2].xyz);
		return way * impostor_sizes[model].z * 200.0;
	}
	return (to_model * vec4(inv_view[3].xyz, 1.0)).xyz - impostor_middles[model].xyz;
}

// A corner of a quad that faces the camera and is just as big as the model looks. It leans, from the front of its foot to
// the middle of its top, so that it goes into the ground and behind other things where the model does.
vec3 impostor_corner(vec2 uv, int model, vec3 eye) {
	float wide = impostor_middles[model].w;
	float high = impostor_sizes[model].x;
	float foot = impostor_sizes[model].w;
	float away = length(eye);
	vec3 way = eye / away;
	vec3 right = length(way.xz) < 0.001 ? vec3(1.0, 0.0, 0.0) : normalize(vec3(way.z, 0.0, -way.x));
	float level = length(way.xz);
	float deep = wide * level + high * abs(way.y);
	away = max(away, deep * 1.1);
	vec2 corner = vec2(uv.x, 1.0 - uv.y) * 2.0 - 1.0;
	corner.x *= wide * away / sqrt(away * away - wide * wide);
	corner.y *= (high * level + wide * abs(way.y)) * away / (away - deep);
	// Both ends, up the screen and towards the camera.
	vec2 low = vec2(-high * level - foot * way.y, -high * way.y + foot * level);
	vec2 top = vec2(high * level, high * way.y);
	float lean = mix(low.y, top.y, (corner.y - low.x) / max(top.x - low.x, 0.01));
	lean = clamp(lean, -deep, deep) * (1.0 - smoothstep(0.8, 0.95, abs(way.y)));
	vec3 at = right * corner.x + cross(way, right) * corner.y;
	return eye + (at - eye) * (1.0 - lean / away);
}

ImpostorPick impostor_pick(vec3 eye) {
	vec3 way = normalize(eye);
	float sides = impostor_turns.x;
	float heights = impostor_turns.y;
	float side = fract(atan(way.x, way.z) / TAU + 1.0) * sides;
	float span = max(impostor_turns.w - impostor_turns.z, 0.001);
	float height = clamp((asin(clamp(way.y, -1.0, 1.0)) - impostor_turns.z) / span, 0.0, 1.0) * (heights - 1.0);
	vec2 from = vec2(floor(side), min(floor(height), max(heights - 2.0, 0.0)));
	vec2 next = vec2(side, height) - from;
	// Each square of four photos is split in two triangles.
	bool is_far = next.x + next.y > 1.0;
	vec2 a = is_far ? vec2(1.0) : vec2(0.0);
	vec3 parts = is_far ? vec3(next.x + next.y - 1.0, 1.0 - next.x, 1.0 - next.y) : vec3(1.0 - next.x - next.y, next);
	vec2 b = is_far ? vec2(0.0, 1.0) : vec2(1.0, 0.0);
	vec2 c = vec2(1.0) - b;
	vec3 columns = mod(from.x + vec3(a.x, b.x, c.x), sides);
	vec3 rows = min(from.y + vec3(a.y, b.y, c.y), heights - 1.0);
	// The closest one weighs more, so that there are fewer double edges.
	parts = max(parts - 0.05, 0.0);
	parts *= parts;
	return ImpostorPick(columns + rows * sides, parts / (parts.x + parts.y + parts.z));
}

// The size of a photo in pixels.
vec2 impostor_photo_px() {
	return vec2(textureSize(impostor_shape, 0).xy) / impostor_grid;
}

// How many times smaller than in the photo it looks, as a mipmap.
float impostor_blur_of(int model, float away_m, float size, mat4 projection, vec2 viewport) {
	float pixel_m = 2.0 / (projection[1][1] * viewport.y) * (projection[3][3] > 0.5 ? 1.0 : away_m) / size;
	vec2 photo = impostor_photo_px();
	float texel_m = 2.0 * impostor_sizes[model].y / photo.y;
	float smallest = log2(min(photo.x, photo.y) / 8.0);
	return clamp(log2(pixel_m / texel_m) - 0.5, 0.0, smallest);
}

// Where a point falls in a photo, from its top left corner.
vec2 impostor_spot(vec3 at, vec3 right, vec3 up, vec3 half_size) {
	return vec2(dot(at, right), -dot(at, up)) / half_size.xy * 0.5 + 0.5;
}

vec4 impostor_shape_at(vec2 spot, vec2 cell, vec2 margin) {
	spot = clamp(spot, margin * 2.0, 1.0 - margin * 2.0);
	vec3 place = vec3((cell + spot) / impostor_grid, float(impostor_model));
	return textureLod(impostor_shape, place, impostor_blur);
}

// Where `ray` meets what a photo shows.
ImpostorHit impostor_meet(int photo, vec3 ray) {
	float side = float(photo % int(impostor_turns.x)) / impostor_turns.x * TAU;
	float height = float(photo / int(impostor_turns.x)) / max(impostor_turns.y - 1.0, 1.0);
	height = mix(impostor_turns.z, impostor_turns.w, height);
	vec3 way = vec3(sin(side) * cos(height), sin(height), cos(side) * cos(height));
	vec3 right = vec3(cos(side), 0.0, -sin(side));
	vec3 up = cross(way, right);
	vec3 half_size = vec3(impostor_middles[impostor_model].w, impostor_sizes[impostor_model].yz);
	vec2 cell = vec2(float(photo % int(impostor_grid.x)), float(photo / int(impostor_grid.x)));
	vec2 margin = 0.5 * exp2(impostor_blur) / impostor_photo_px();
	ImpostorHit hit = ImpostorHit(vec3(0.0), vec3(0.0), vec4(0.0), vec4(0.0));

	// From where the line of sight crosses the middle of the photo, to the depth that the photo has there.
	ray /= dot(ray, way);
	vec3 flat_at = impostor_eye - ray * dot(impostor_eye, way);
	hit.shape = impostor_shape_at(impostor_spot(flat_at, right, up, half_size), cell, margin);
	float first = (hit.shape.a * 2.0 - 1.0) * half_size.z;
	vec2 spot = impostor_spot(flat_at + ray * first, right, up, half_size);
	// A second look, from both where it would be if the surface went on just as steep, and a last look there.
	hit.shape = impostor_shape_at(spot, cell, margin);
	float second = (hit.shape.a * 2.0 - 1.0) * half_size.z;
	float steep = abs(first) < 0.0001 ? 0.0 : clamp((second - first) / first, -1.0, 0.6);
	float third = clamp(first + (second - first) / (1.0 - steep), -half_size.z, half_size.z);
	hit.shape = impostor_shape_at(impostor_spot(flat_at + ray * third, right, up, half_size), cell, margin);
	hit.at = flat_at + ray * (hit.shape.a * 2.0 - 1.0) * half_size.z;
	spot = impostor_spot(hit.at, right, up, half_size);
	if (spot != clamp(spot, margin, 1.0 - margin)) {
		return hit;
	}
	hit.place = vec3((cell + spot) / impostor_grid, float(impostor_model));
#ifdef IMPOSTOR_SHADOW
	hit.color = vec4(textureLod(impostor_shape, hit.place, impostor_blur).r);
#else
	hit.color = textureLod(impostor_color, hit.place, impostor_blur);
#endif
	return hit;
}

// Adds what one photo shows along `ray`. Everything is multiplied by how solid it is.
void impostor_add(int photo, float part, vec3 ray, inout Impostor seen) {
	ImpostorHit hit = impostor_meet(photo, ray);
	part *= hit.color.a;
	if (part <= 0.0) {
		return;
	}
	vec4 matter = textureLod(impostor_matter, hit.place, max(impostor_blur - 1.0, 0.0));
	seen.alpha += part;
	seen.albedo += hit.color.rgb * part;
	seen.normal += (hit.shape.rgb * 2.0 - 1.0) * part;
	seen.ao += matter.r * part;
	seen.roughness += matter.g * part;
	seen.metallic += matter.b * part;
	seen.emission += hit.color.rgb * (1.0 - matter.a) / max(matter.a, 0.01) * part;
	if (part > seen.most) {
		seen.most = part;
		seen.at = hit.at;
	}
}

// What the camera sees through this point of the quad.
Impostor impostor_look(vec2 pixel, float time) {
	vec3 ray = impostor_at - impostor_eye;
	// Each pixel has its own: from close up, both ends of something wide are seen from very different sides.
	ImpostorPick pick = impostor_pick(-ray);
	Impostor seen = Impostor(0.0, vec3(0.0), vec3(0.0), 0.0, 0.0, 0.0, vec3(0.0), vec3(0.0), 0.0);
	if (impostor_grain) {
		pixel += 5.588238 * mod(floor(time * 60.0), 64.0);
		float turn = impostor_noise(pixel);
		int one = turn < pick.parts.x ? 0 : (turn < pick.parts.x + pick.parts.y ? 1 : 2);
		impostor_add(int(pick.photos[one] + 0.5), 1.0, ray, seen);
	} else {
		for (int i = 0; i < 3; i++) {
			if (pick.parts[i] > 0.01) {
				impostor_add(int(pick.photos[i] + 0.5), pick.parts[i], ray, seen);
			}
		}
	}
	float solid = max(seen.alpha, 0.001);
	vec3 stretch = vec3(
		dot(impostor_to_view[0], impostor_to_view[0]),
		dot(impostor_to_view[1], impostor_to_view[1]),
		dot(impostor_to_view[2], impostor_to_view[2])
	);
	seen.albedo /= solid;
	seen.normal = normalize(impostor_to_view * (seen.normal / stretch) + vec3(0.0, 0.0, 1e-5));
	seen.ao /= solid;
	seen.roughness /= solid;
	seen.metallic /= solid;
	seen.emission /= solid;
	seen.at += impostor_middles[impostor_model].xyz;
	return seen;
}

// How solid a pixel has to be. What only some of the photos have comes and goes pixel by pixel, not all at once.
float impostor_least(vec2 pixel) {
	return impostor_grain ? 0.5 : mix(0.25, 0.75, impostor_noise(pixel + 37.0));
}

// The depth of a point of the view.
float impostor_depth(vec3 at, mat4 projection) {
	vec4 clip = projection * vec4(at, 1.0);
	return clamp(clip.z / clip.w, 0.0, 1.0);
}

// The photo that the light sees and the one that the camera sees never agree on where the surface is, up to the last
// centimeter: shadows start a bit deeper, or they would stain what throws them.
float impostor_shadow_push_m() {
	return impostor_sizes[impostor_model].z * IMPOSTOR_SHADOW_PUSH * length(impostor_to_view[1]);
}

// The shadow is drawn apart, by `impostor_shadow.gdshader`.
#ifdef IMPOSTOR_SHADOW
#define IMPOSTOR_IN_SHADOW_PASS true
#else
#define IMPOSTOR_IN_SHADOW_PASS false
#endif

// The number of the model comes in the mesh (UV2, a single one) or in the custom data of a MultiMesh.
#define IMPOSTOR_VERTEX \
	impostor_model = clamp(int(UV2.x + INSTANCE_CUSTOM.x + 0.5), 0, IMPOSTOR_MODELS - 1); \
	impostor_away_m = distance(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, MODEL_MATRIX[3].xyz); \
	impostor_eye = impostor_eye_of(impostor_model, MODEL_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX); \
	impostor_at = impostor_corner(UV, impostor_model, impostor_eye); \
	impostor_to_view = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX); \
	impostor_blur = impostor_blur_of(impostor_model, distance(INV_VIEW_MATRIX[3].xyz, MODEL_MATRIX[3].xyz), \
		length(MODEL_MATRIX[1].xyz), PROJECTION_MATRIX, VIEWPORT_SIZE); \
	VERTEX = impostor_middles[impostor_model].xyz; \
	NORMAL = normalize(impostor_eye); \
	if (IN_SHADOW_PASS == IMPOSTOR_IN_SHADOW_PASS \
			&& impostor_model_left(impostor_away_m, impostor_from_m, impostor_fade_m) < 1.0) { \
		VERTEX += impostor_at; \
	}

#define IMPOSTOR_FRAGMENT \
	if (!is_impostor_pixel(impostor_away_m, impostor_from_m, impostor_fade_m, FRAGCOORD.xy)) { \
		discard; \
	} \
	Impostor seen = impostor_look(FRAGCOORD.xy, TIME); \
	if (seen.alpha < impostor_least(FRAGCOORD.xy)) { \
		discard; \
	} \
	NORMAL = seen.normal; \
	LIGHT_VERTEX = VERTEX + impostor_to_view * (seen.at - impostor_middles[impostor_model].xyz - impostor_at);
