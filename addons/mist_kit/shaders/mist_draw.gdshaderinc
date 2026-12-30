// A MistField3D's mist, drawn on the inside of a box around it: each pixel marches its ray through
// the layer in a few steps, up to what the scene drew there (its depth), and adds up how much mist
// it crossed. The mist is a carpet on the ground: how much lies at each spot comes from the field's
// simulation (mist_sim.gdshader), and its top rises over a heap, sinks into a furrow and climbs where
// an effect lifted it. The ground under it comes from a height texture, fine wisps from a noise the
// wind carries. Godot lights it like any material, at the middle of the mist the ray crossed and
// facing the way the carpet's top slopes there: the sun (with its shadows, in mist_draw.gdshader), the
// ambient light and the fog, so it takes the day's colours by itself and its furrows show.
// Included by mist_draw.gdshader (the sun's shadows fall on the mist) and
// mist_draw_unshadowed.gdshader (they do not, and none are looked up).

// The simulation: r how much mist lies there (0.5 at rest), g lifted, ba velocity.
uniform sampler2D mist_sim : filter_linear, repeat_disable;
// The ground's height under the patch, metres from the field, in r.
uniform sampler2D mist_ground : filter_linear, repeat_disable;
// A tiling noise: r broad, g fine.
uniform sampler2D mist_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
// The field's space from the world's, and back.
uniform mat4 local_from_world = mat4(1.0);
uniform mat4 world_from_local = mat4(1.0);
// The box the mist lives in, in the field's space.
uniform vec3 box_low = vec3(-12.0, -1.0, -12.0);
uniform vec3 box_high = vec3(12.0, 3.0, 12.0);
// The window's size (x, z) and its middle, in the field's space.
uniform vec2 size = vec2(24.0);
uniform vec2 center = vec2(0.0);
uniform vec3 mist_color : source_color = vec3(0.9, 0.92, 0.95);
// How thick the mist is as it rests: light lost per metre.
uniform float density = 1.8;
// How high the carpet's top is as it rests, and how much higher it rises fully lifted.
uniform float height = 0.6;
uniform float lift_height = 1.5;
// Metres over which the window fades out at its edge.
uniform float edge_fade = 6.0;
// How much the noise breaks the mist into wisps (0: even), and how big they are.
uniform float breakup = 0.3;
uniform float noise_size = 6.0;
// Where the wind has carried the noise, in metres.
uniform vec2 noise_drift = vec2(0.0);
// The billows the carpet's top rolls in: how much they raise and sink it (0: flat), from one crest to the next in
// metres, how many times as long as wide, which way they run (x, z) and how much thinner and darker the mist is between
// two of them.
uniform float billows = 0.0;
uniform float billow_size = 5.0;
uniform float billow_stretch = 3.0;
uniform vec2 billow_along = vec2(1.0, 0.0);
uniform float hollow = 0.0;
uniform int steps = 8;
// The view smooths over frames (TAA, FSR 2): the march's dither changes every frame.
uniform bool temporal_dither = false;
// How much brighter the mist is looking toward the light (it scatters light forward). At 1 it can
// reach twice a white wall's light: a tonemapper (Filmic, ACES, AgX) keeps it from clipping.
uniform float glow = 1.0;
// How much of the lights' own light it takes (the ambient light, whole).
uniform float direct_light = 1.0;
// How dark the sun's shadow falls on it: 1 as on a solid, less as light spreads inside the mist and gets into the shadow.
uniform float shadow_depth = 1.0;

// Interleaved gradient noise (J. Jimenez, "Next Generation Post Processing in Call of Duty: Advanced
// Warfare", SIGGRAPH 2014): a different start for each pixel, so few steps leave no bands.
float ign(vec2 pixel) {
	return fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
}

// How high the billow at `at` (the field's x and z) is: 1 on a crest, 0 between two. Long tongues, with smaller ones
// across them, bent by the broad noise so that no two run alike.
float billow_at(vec2 at) {
	vec2 moved = at - noise_drift;
	vec2 across = vec2(-billow_along.y, billow_along.x);
	vec2 p = vec2(dot(moved, billow_along) / max(billow_stretch, 1.0), dot(moved, across)) / max(billow_size, 0.1);
	// The noise's own broad shapes are about a third of it across.
	p *= 0.36;
	// Bent as wide as they are, at two sizes: neighbours part, meet and turn, and none runs straight for long.
	vec2 round_p = moved / max(billow_size, 0.1) * 0.36;
	vec2 bend = vec2(textureLod(mist_noise, round_p * 0.23 + vec2(0.17, 0.59), 1.0).r, textureLod(mist_noise, round_p * 0.23 + vec2(0.71, 0.05), 1.0).r) - 0.5;
	bend += (vec2(textureLod(mist_noise, round_p * 0.7 + vec2(0.37, 0.83), 1.0).r, textureLod(mist_noise, round_p * 0.7 + vec2(0.91, 0.29), 1.0).r) - 0.5) * 0.4;
	p += bend * vec2(0.5, 1.5);
	float big = textureLod(mist_noise, p, 1.0).r;
	float small = textureLod(mist_noise, p * vec2(1.7, 2.6) + vec2(0.43, 0.11), 1.0).r;
	return smoothstep(0.22, 0.8, big * 0.72 + small * 0.28);
}

// How high the carpet's top is over the ground, from the simulation's texel `sim` there and the billow over it.
float top_of(vec4 sim, float billow) {
	return height * sim.r * 2.0 * (1.0 + billows * (billow * 2.0 - 1.0)) + sim.g * lift_height;
}

// How much of the carpet lies between `y0` and `y1` metres over the ground, on average, for a top
// at `top`: all of it up to two fifths of the top, then a ramp down to none at the top. Exact for a
// whole step of the march, so a ray crossing the thin carpet in a long step still finds it.
float profile_between(float y0, float y1, float top) {
	float knee = top * 0.4;
	float ramp = max(top - knee, 1e-3);
	vec2 y = clamp(vec2(min(y0, y1), max(y0, y1)), vec2(0.0), vec2(top));
	vec2 below = min(y, vec2(knee));
	vec2 over = max(y - knee, vec2(0.0));
	vec2 under_y = below + over - over * over / (2.0 * ramp);
	float span = max(y1, y0) - min(y1, y0);
	if (span < 1e-3) {
		float h = (y0 + y1) * 0.5;
		return h < 0.0 ? 0.0 : 1.0 - clamp((h - knee) / ramp, 0.0, 1.0);
	}
	return (under_y.y - under_y.x) / span;
}

// How much light the mist takes along the step from `p0` to `p1` (the field's space), per metre:
// the simulation, the ground and the noise read at its middle `p`. `lod` the noise's mip there.
// Every read is a textureLod, so the early returns are safe.
float mist_between(vec3 p0, vec3 p1, vec3 p, float lod) {
	vec2 uv = (p.xz - center) / size + 0.5;
	// The window is round (the ellipse in its box): its corners hold no mist. On a window that is not
	// square the fade stretches along the longer side.
	vec2 half_size = size * 0.5;
	float fade = clamp(edge_fade, 0.01, 0.5 * min(half_size.x, half_size.y));
	float inside_m = (1.0 - length((uv - 0.5) * 2.0)) * min(half_size.x, half_size.y);
	if (inside_m <= 0.0) {
		return 0.0;
	}
	vec4 sim = textureLod(mist_sim, uv, 0.0);
	float ground = textureLod(mist_ground, uv, 0.0).r;
	float billow = billows > 0.0 || hollow > 0.0 ? billow_at(p.xz) : 0.5;
	float profile = profile_between(p0.y - ground, p1.y - ground, top_of(sim, billow));
	if (profile <= 0.0) {
		return 0.0;
	}
	vec2 n_at = (p.xz - noise_drift) / max(noise_size, 0.1);
	// The edge frayed by the noise, inward only: none reaches the box's straight sides. The noise only
	// changes it within two fades of the edge.
	float broad = inside_m < 2.0 * fade ? textureLod(mist_noise, mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * n_at * 0.42 + vec2(0.31, 0.67), max(lod - 1.25, 0.0)).r : 1.0;
	float edge = smoothstep(0.0, fade, inside_m + (broad - 1.0) * fade);
	float wisps = 1.0;
	if (breakup > 0.0) {
		float fine = textureLod(mist_noise, n_at * 2.7 + vec2(0.37, 0.71) + p.y * 0.3, lod + 1.43).g;
		wisps = mix(1.0, 0.4 + fine * 1.2, breakup);
	}
	wisps *= mix(1.0, mix(0.12, 1.5, billow), hollow);
	return density * min(sim.r * 2.0, 1.5) * profile * edge * wisps;
}

// Which way the carpet's top faces at `uv` (the field's space): up, tilted by its slope over the
// ground and the ground's own.
vec3 top_normal(vec2 uv) {
	vec2 texel = 1.0 / vec2(textureSize(mist_sim, 0));
	vec2 ground_texel = 1.0 / vec2(textureSize(mist_ground, 0));
	float dx = top_of(textureLod(mist_sim, uv + vec2(texel.x, 0.0), 0.0), 0.5) - top_of(textureLod(mist_sim, uv - vec2(texel.x, 0.0), 0.0), 0.5);
	float dz = top_of(textureLod(mist_sim, uv + vec2(0.0, texel.y), 0.0), 0.5) - top_of(textureLod(mist_sim, uv - vec2(0.0, texel.y), 0.0), 0.5);
	float gx = textureLod(mist_ground, uv + vec2(ground_texel.x, 0.0), 0.0).r - textureLod(mist_ground, uv - vec2(ground_texel.x, 0.0), 0.0).r;
	float gz = textureLod(mist_ground, uv + vec2(0.0, ground_texel.y), 0.0).r - textureLod(mist_ground, uv - vec2(0.0, ground_texel.y), 0.0).r;
	vec2 slope = vec2(dx, dz) / (2.0 * texel * size) + vec2(gx, gz) / (2.0 * ground_texel * size);
	if (billows > 0.0) {
		vec2 at = (uv - 0.5) * size + center;
		float reach = billow_size * 0.12;
		vec2 rolls = vec2(billow_at(at + vec2(reach, 0.0)) - billow_at(at - vec2(reach, 0.0)), billow_at(at + vec2(0.0, reach)) - billow_at(at - vec2(0.0, reach)));
		slope += rolls * height * 2.0 * billows / (2.0 * reach);
	}
	return normalize(vec3(-slope.x, 1.0, -slope.y));
}

void vertex() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Compatibility looks the sun's shadow up where the box's vertices are, not at LIGHT_VERTEX: a face
	// under the ground would be in the ground's own shadow. The faces under the carpet's middle are
	// raised to it, over the ground (the box is subdivided), so the shadow is taken there; never above
	// the eye, or a camera in the carpet would see the faces from outside and lose them. The march does
	// not depend on the faces: it clips its ray to box_low and box_high itself. Forward+ and Mobile take
	// the shadow at LIGHT_VERTEX.
	vec3 local = (local_from_world * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 uv = clamp((local.xz - center) / size + 0.5, 0.0, 1.0);
	float middle_y = textureLod(mist_ground, uv, 0.0).r + height * 0.4;
	float eye_y = (local_from_world * vec4(CAMERA_POSITION_WORLD, 1.0)).y;
	middle_y = min(middle_y, eye_y - 0.1);
	VERTEX.y += max(middle_y - local.y, 0.0);
#endif
}

void fragment() {
	// Each pixel's ray: from the camera (perspective), or from its own spot on the camera's plane
	// (orthogonal, all of them parallel).
	bool ortho = PROJECTION_MATRIX[3][3] != 0.0;
	vec3 eye = (INV_VIEW_MATRIX * vec4(ortho ? vec3(VERTEX.xy, 0.0) : vec3(0.0), 1.0)).xyz;
	vec3 ray = normalize(mat3(INV_VIEW_MATRIX) * (ortho ? vec3(0.0, 0.0, -1.0) : VERTEX));
	// How far the scene is along this ray.
	float raw = texture(depth_texture, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, raw) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw);
#endif
	vec4 seen = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 seen_at = seen.xyz / seen.w;
	float scene = ortho ? -seen_at.z : length(seen_at);
	// The ray in the field's space (it has no scale: distances are the world's).
	vec3 from = (local_from_world * vec4(eye, 1.0)).xyz;
	vec3 toward = mat3(local_from_world) * ray;
	vec3 safe = mix(vec3(1e-6), toward, step(vec3(1e-6), abs(toward)));
	vec3 inv = 1.0 / safe;
	vec3 a = (box_low - from) * inv;
	vec3 b = (box_high - from) * inv;
	float near = max(max(min(a.x, b.x), min(a.y, b.y)), min(a.z, b.z));
	float far = min(min(max(a.x, b.x), max(a.y, b.y)), max(a.z, b.z));
	near = max(near, 0.0);
	far = min(far, scene);
	if (far <= near) {
		discard;
	}
	int count = max(steps, 1);
	float step_m = (far - near) / float(count);
	float start = ign(FRAGCOORD.xy + (temporal_dither ? 5.588238 * mod(floor(TIME * 60.0), 64.0) : 0.0));
	// How wide a pixel is a metre away (orthogonal: anywhere), and a noise texel: the noise's mip at
	// each distance.
	float pixel_m = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float texel_m = max(noise_size, 0.1) / float(textureSize(mist_noise, 0).x);
	// The light still getting through, where the mist is (weighted by how much each step took), and
	// how much was taken.
	float transmittance = 1.0;
	vec3 middle = vec3(0.0);
	float taken = 0.0;
	for (int i = 0; i < count; i++) {
		float t0 = near + float(i) * step_m;
		float t1 = t0 + step_m;
		float t = t0 + start * step_m;
		vec3 p = from + toward * t;
		float lod = log2(max((ortho ? 1.0 : t) * pixel_m / texel_m, 1.0));
		float lost = 1.0 - exp(-mist_between(from + toward * t0, from + toward * t1, p, lod) * step_m);
		middle += p * transmittance * lost;
		taken += transmittance * lost;
		transmittance *= 1.0 - lost;
		// Opaque already (a camera in the mist, a ray along it): what lies further on does not show.
		if (transmittance < 0.01) {
			break;
		}
	}
	if (taken < 1e-4) {
		discard;
	}
	ALPHA = 1.0 - transmittance;
	// Lit where most of the mist is, facing the way the carpet's top slopes there.
	vec3 lit_local = middle / taken;
	// Between two billows less light gets down to it.
	ALBEDO = mist_color * (hollow > 0.0 ? mix(1.0, mix(0.35, 1.2, billow_at(lit_local.xz)), hollow) : 1.0);
	vec3 lit_world = (world_from_local * vec4(lit_local, 1.0)).xyz;
	LIGHT_VERTEX = (VIEW_MATRIX * vec4(lit_world, 1.0)).xyz;
	vec3 facing = mat3(world_from_local) * top_normal((lit_local.xz - center) / size + 0.5);
	NORMAL = normalize((VIEW_MATRIX * vec4(facing, 0.0)).xyz);
}

void light() {
	// Mist takes light from every side, more on the side of its top that faces the light, and
	// scatters it a little more forward: brighter looking toward the sun.
	// A light under the horizon (a sun that set) lights none of it.
	float lit = dot(NORMAL, LIGHT);
	float above = smoothstep(-0.6, -0.1, lit);
	float facing = clamp((lit + 0.6) / 1.6, 0.0, 1.0);
	float forward = pow(clamp(dot(LIGHT, -VIEW), 0.0, 1.0), 3.0);
	// Only the sun reaches everywhere: what any other light loses with the distance is not a shadow.
	float reaches = LIGHT_IS_DIRECTIONAL ? mix(1.0, ATTENUATION, shadow_depth) : ATTENUATION;
	DIFFUSE_LIGHT += direct_light * LIGHT_COLOR * reaches * above * (0.45 + 0.75 * facing + glow * forward) / PI;
}
