// SkyKit's volumetric clouds: a deck of clouds with a bottom and a top, marched along each view ray
// and lit by the sun (or the moon) through itself. The same functions draw them in the sky
// (SkyVolumetric, a sky layer: sky_volumetric_layer.gdshaderinc), in the reflections and in front of
// the world (SkyCloudPass, a full-screen pass), so all three agree. Any shader can include this file.
// Where the clouds are is the cloud deck's (sky_deck.gdshaderinc): the shadows on the ground and every
// other kind of cloud follow the same cover.
//
// skykit_volume_clouds() is the whole deck seen along a ray: skykit_volume_march() up to the deck's
// `far` (and the rain under it), then skykit_volume_beyond() past it (a flat layer whose cover turns
// into the share of the sky the deck covers), each faded into the air. A recipe with several decks
// lays them in the order the ray meets them.
//
// The model, after the papers it comes from:
// - Shape: a 2D cover (the deck) shaped by a height profile per cloud type (stratus to
//   cumulonimbus: the tops of the dense parts rise, a towering cloud narrows as it rises and a
//   cumulonimbus spreads into an anvil), eroded by a 3D noise at two sizes: billows, then wisps or
//   cauliflower from the base to the top. A. Schneider, "The Real-time Volumetric Cloudscapes of
//   Horizon Zero Dawn", SIGGRAPH 2015
//   (https://www.guerrilla-games.com/read/the-real-time-volumetric-cloudscapes-of-horizon-zero-dawn),
//   and "Nubis: Authoring Real-Time Volumetric Cloudscapes", SIGGRAPH 2017.
// - Steps: on a ladder spaced by the square root of the distance, two speeds (Schneider 2015).
// - Light: Beer's law along a few steps toward the light, the "powder" darkening of lit edges
//   (Schneider), a two-lobe Henyey-Greenstein phase (a silver lining toward the sun) and octaves of
//   attenuated scattering for the light that bounces inside (M. Wrenninge et al., "Oz: The Great and
//   Volumetric", SIGGRAPH 2013 talks), the last one fading as two-stream diffusion does, not
//   exponentially, integrated per step as S. Hillaire, "Physically Based Sky, Atmosphere and Cloud
//   Rendering in Frostbite", SIGGRAPH 2016.
// - The earth curves under the deck (a parabola: exact enough over the few hundred km that show),
//   so the deck sinks toward the horizon.
//
// Units: metres. The world's 0 is the ground's level (sea level) for the curve and the deck.

#ifndef SKYKIT_VOLUMETRIC
#define SKYKIT_VOLUMETRIC

#include "res://addons/sky_kit/shaders/sky_globals.gdshaderinc"
#include "res://addons/sky_kit/shaders/sky_noise.gdshaderinc"
#include "res://addons/sky_kit/shaders/sky_deck.gdshaderinc"
#include "res://addons/sky_kit/shaders/sky_air.gdshaderinc"

#define SKYKIT_EARTH_M 6360000.0
// How fast the billows rise through a cloud as it changes shape: this many billows a second of
// skykit_evolution (the detail, four times as fast).
const float SKYKIT_VOLUME_RISE = 1.0 / 240.0;

// One deck's numbers (a SkyVolumetric's properties).
struct SkyVolume {
	float bottom; // m
	float top; // m
	float size; // m, how big a cloud is (the deck's cover)
	float cover; // 0 to 1; negative, -1 - it: moved by the weather (sky_deck.gdshaderinc)
	float softness;
	float drift;
	float pattern;
	float variation; // how much the cover changes from place to place
	float type; // 0 stratus, 0.5 cumulus, 1 cumulonimbus
	float bottom_smooth; // share of the height over which the base fades in: small, a flat cut
	float top_smooth; // 0 a flat top, 1 a round dome
	float shape_size; // m, the billows
	float detail_size; // m, the wisps
	float billow; // how much the billows carve the cover
	float erosion; // how much the detail frays it
	float wispy_bottom; // the detail at the base: 1 wisps, 0 cauliflower
	float wispy_top; // and at the top
	float flat_base; // how little the billows carve the base: 1 a flat base
	float density; // extinction per metre where it is thickest
	float density_at_base; // its share at the base (denser toward the top)
	float brightness; // the sun's light on it, 1 as on white paper
	vec3 sky_light; // how much of the sky's light reaches its shaded sides (a tint), linear
	vec3 base_color; // its colour at the base, linear
	vec3 top_color; // and at the top
	float color_height; // where the top's colour is reached, a share of the cloud's height
	float ground_light; // how much light the ground sends back up at its base
	float silver; // the forward lobe's share
	float forward; // its eccentricity
	float back; // the backward lobe's
	float powder;
	float rain; // how much rain falls from the thick parts, 0 to 1 (a storm adds to it)
	float fade; // m: 63 % of the way to the air's colour this far, when the Environment has no fog
	float far; // m, nothing is marched past it
	int steps;
	int light_steps;
};

float skykit_volume_remap(float x, float low, float high) {
	return clamp((x - low) / max(high - low, 1e-4), 0.0, 1.0);
}

// A point's height over the curved ground, `around` being where the curve is level (the camera).
float skykit_volume_height(vec3 p, vec3 around) {
	vec2 d = p.xz - around.xz;
	return p.y + dot(d, d) / (2.0 * SKYKIT_EARTH_M);
}

// The first distance > 0 along the ray where the curved height reaches `level`, or -1: going up
// from under it, going down from over it.
float skykit_volume_cross(vec3 origin, vec3 dir, float level) {
	// height(t) = origin.y + dir.y t + |dir.xz|^2 t^2 / 2R
	float a = dot(dir.xz, dir.xz) / (2.0 * SKYKIT_EARTH_M);
	float b = dir.y;
	float c = origin.y - level;
	if (c < 0.0) {
		// Under the level: one crossing ahead, going up.
		if (a < 1e-12) {
			return b > 0.0 ? -c / b : -1.0;
		}
		float disc = b * b - 4.0 * a * c;
		return 2.0 * c / (-b - sqrt(disc));
	}
	// Over it: a crossing only if the ray goes down enough to reach it.
	if (b >= 0.0) {
		return -1.0;
	}
	float disc = b * b - 4.0 * a * c;
	if (disc < 0.0) {
		return -1.0;
	}
	return 2.0 * c / (-b + sqrt(disc));
}

// Whether a ray from over the ground meets it (a crossing of a higher level past that point is on
// the far side of the earth's curve: no cloud is seen there).
bool skykit_volume_meets_ground(vec3 origin, vec3 dir) {
	return dir.y < 0.0 && skykit_volume_cross(origin, dir, 0.0) > 0.0;
}

// Where a ray enters and leaves the deck (x, y), ending at `reach`; y <= x: it does not meet it.
vec2 skykit_volume_span(vec3 origin, vec3 dir, SkyVolume v, float reach) {
	float h = origin.y;
	float enter = 0.0;
	float leave = reach;
	if (h < v.bottom) {
		// Under the deck. A ray that meets the ground first sees no cloud.
		if (skykit_volume_meets_ground(origin, dir)) {
			return vec2(1.0, 0.0);
		}
		enter = skykit_volume_cross(origin, dir, v.bottom);
		leave = skykit_volume_cross(origin, dir, v.top);
	} else if (h > v.top) {
		// Over it: in where it comes down to the top, out at the bottom (or back up through the top).
		enter = skykit_volume_cross(origin, dir, v.top);
		if (enter < 0.0) {
			return vec2(1.0, 0.0);
		}
		float below = skykit_volume_cross(origin, dir, v.bottom);
		leave = below > 0.0 ? below : enter + (v.top - v.bottom) * 4.0;
	} else {
		// Inside: out through whichever it meets first.
		float up = skykit_volume_cross(origin, dir, v.top);
		float down = dir.y < 0.0 ? skykit_volume_cross(origin, dir, v.bottom) : -1.0;
		leave = down > 0.0 ? down : up;
	}
	if (enter < 0.0 || leave < 0.0) {
		return vec2(1.0, 0.0);
	}
	return vec2(enter, min(leave, reach));
}

// How high a cloud's top is (0 the deck's bottom, 1 its top) where the point is `mound` deep inside
// it (0 at its edge, 1 at its heart): a dome that rises toward the heart, and with the type.
float skykit_volume_top(float mound, SkyVolume v) {
	return mix(0.3, 1.0, v.type) * mix(0.1, 1.0, sqrt(clamp(mound, 0.0, 1.0)));
}

// The deck's cover around a point `h` up the deck (0 bottom, 1 top), as skykit_cloud_field: a
// towering cloud narrows as it rises (its cover shrinks with height: sloping sides, not a wall), and
// a cumulonimbus's cover reaches farther out near its top, where it spreads flat into an anvil
// (every part of the anvil reaches up to it).
vec2 skykit_volume_field(vec2 xz, float h, SkyVolume v) {
	float anvil = smoothstep(0.7, 1.0, v.type) * smoothstep(0.7, 0.8, h) * (1.0 - smoothstep(0.9, 0.97, h));
	float c = skykit_cover_own(v.cover);
	float narrow = c * (1.0 - 0.45 * smoothstep(0.5, 1.0, v.type) * smoothstep(0.05, 0.7, h));
	// No cover, no anvil: the 0.1 that spreads it past its towers comes in with the first clouds.
	float shaped = skykit_cover_like(v.cover, mix(narrow, min(c * 2.5 + 0.1 * smoothstep(0.0, 0.1, c), 0.95), anvil));
	vec2 field = skykit_cloud_field(xz, v.size, shaped, v.softness, v.drift, v.pattern, v.variation);
	field.y = mix(field.y, 1.0, anvil);
	return field;
}

// The noise's mipmap for a sample that stands for `footprint` metres, where one tile of the noise is
// `tile` metres: what is smaller than the sample averages out instead of sparkling.
float skykit_volume_lod(sampler3D noise, float footprint, float tile) {
	return log2(max(footprint * float(textureSize(noise, 0).x) / tile, 1.0));
}

// How thick the cloud is at p (0 to 1), given its height in the deck (0 bottom, 1 top) and the
// deck's cover over it (skykit_cloud_field: x the cover, y how deep inside the cloud). `footprint`:
// how many metres the sample stands for (a pixel's width there, or the step). `fine` adds the
// detail (the light march leaves it out after its first steps).
// The noise: r the billows, g the cauliflower (cells), b the wisps; a grey one serves all three.
float skykit_volume_density(vec3 p, float h, vec2 field, sampler3D noise, SkyVolume v, float footprint, bool fine) {
	if (h <= 0.0 || h >= 1.0 || field.x <= 0.0) {
		return 0.0;
	}
	float mask = field.x;
	float top = skykit_volume_top(field.y, v);
	float profile = smoothstep(0.0, max(v.bottom_smooth, 0.002), h) * (1.0 - smoothstep(top * (1.0 - clamp(v.top_smooth, 0.0, 1.0)), top, h));
	float envelope = mask * profile;
	if (envelope <= 0.0) {
		return 0.0;
	}
	vec3 carried = vec3(skykit_wind.x, 0.0, skykit_wind.y) * v.drift;
	vec3 q = p - carried + vec3(v.pattern * 4111.0, 0.0, v.pattern * 2393.0);
	// As the clouds change shape (skykit_evolution) the billows rise through them, a billow's size in
	// about four minutes, and the detail rises and turns faster: they boil.
	vec3 rise = fract(vec3(0.15, 1.0, -0.1) * skykit_evolution * SKYKIT_VOLUME_RISE);
	float base = textureLod(noise, q / v.shape_size - rise, skykit_volume_lod(noise, footprint, v.shape_size)).r;
	// The billows carve the sides and the top, and hardly the base: a flat base.
	float carve = v.billow * mix(1.0 - clamp(v.flat_base, 0.0, 1.0), 1.0, smoothstep(0.0, 0.25, h));
	float d = skykit_volume_remap(envelope, (1.0 - base) * carve, 1.0);
	if (d <= 0.0) {
		return 0.0;
	}
	if (fine && v.erosion > 0.0) {
		vec3 churn = fract(vec3(-0.6, 1.0, 0.45) * skykit_evolution * SKYKIT_VOLUME_RISE * 4.0);
		vec3 detail = textureLod(noise, q / v.detail_size + vec3(0.37, 0.11, 0.73) - churn, skykit_volume_lod(noise, footprint, v.detail_size)).rgb;
		// Wisps (a curly noise) or cauliflower (the cells' edges carved), from the base's kind to the
		// top's (Schneider 2015; Sky Creator's erosion types).
		float kind = clamp(mix(v.wispy_bottom, v.wispy_top, smoothstep(0.0, 0.6, h)), 0.0, 1.0);
		float fray = mix(1.0 - detail.g, detail.b, kind);
		d = skykit_volume_remap(d, fray * v.erosion, 1.0);
	}
	// Thinner at the base, denser toward the top (Schneider 2017; Sky Creator's density gradient).
	return d * mix(clamp(v.density_at_base, 0.0, 1.0), 1.0, smoothstep(0.0, 0.6, h / max(top, 0.05)));
}

float skykit_volume_hg(float cos_theta, float g) {
	float g2 = g * g;
	// Times 4 pi: 1 on average over the sphere.
	return (1.0 - g2) / pow(max(1.0 + g2 - 2.0 * g * cos_theta, 1e-4), 1.5);
}

// The optical depth toward the light from p: a few steps that grow, through the clouds that are
// really there (the cover is read again at each step, so a cloud shades the next one).
float skykit_volume_shade(vec3 p, vec3 around, vec3 toward, sampler3D noise, SkyVolume v) {
	float thick = v.top - v.bottom;
	// Toward a low sun the light comes in from the side, through the clouds beside this one.
	float reach = min(thick / max(abs(toward.y), 0.12), 8000.0);
	float first = reach / float(max(v.light_steps * v.light_steps, 1));
	float depth = 0.0;
	float t = 0.0;
	for (int i = 1; i <= 12; i++) {
		if (i > v.light_steps) {
			break;
		}
		// Steps of 1, 3, 5... times the first (they add up to the reach).
		float ds = first * float(2 * i - 1);
		t += ds * 0.5;
		vec3 q = p + toward * t;
		float h = (skykit_volume_height(q, around) - v.bottom) / thick;
		if (h >= 1.0 || h <= 0.0) {
			break;
		}
		vec2 field = skykit_volume_field(q.xz, h, v);
		depth += skykit_volume_density(q, h, field, noise, v, ds * 0.5, i <= 2) * ds;
		t += ds * 0.5;
	}
	return depth * v.density;
}

// Rain from the deck's thick parts, between the ground and the deck's bottom: curtains under the
// clouds' hearts, blown downwind as they fall, seen from afar (near rain, drops and splashes, is the
// game's own). 12 samples along the ray, `lit` the light on it: rgb the light it sends back
// (premultiplied), a how much it covers; `mean_t` how far it is. Nothing without rain or a storm.
vec4 skykit_volume_rain(vec3 origin, vec3 dir, float reach, float jitter, sampler3D noise, SkyVolume v, float storm, vec3 lit, out float mean_t) {
	mean_t = 0.0;
	float amount = clamp(v.rain + 0.6 * storm, 0.0, 1.0);
	if (amount <= 0.0) {
		return vec4(0.0);
	}
	// The part of the ray under the deck's bottom and over the ground.
	float t0 = 0.0;
	float t1 = reach;
	if (origin.y > v.bottom) {
		t0 = skykit_volume_cross(origin, dir, v.bottom);
		if (t0 < 0.0) {
			return vec4(0.0);
		}
	} else if (dir.y > 0.0) {
		float up = skykit_volume_cross(origin, dir, v.bottom);
		t1 = up > 0.0 ? min(t1, up) : t1;
	}
	float ground = skykit_volume_cross(origin, dir, 0.0);
	t1 = ground > 0.0 ? min(t1, ground) : t1;
	if (t1 <= t0) {
		return vec4(0.0);
	}
	float wind = length(skykit_wind.zw);
	vec2 downwind = wind > 1e-3 ? skykit_wind.zw / wind : vec2(0.0);
	vec3 carried = vec3(skykit_wind.x, 0.0, skykit_wind.y) * v.drift;
	// 12 steps, closer together near the eye (step k at (k / 12)² of the way): the near curtains show
	// their edges, the far ones are a haze anyway.
	float span = t1 - t0;
	vec3 light = vec3(0.0);
	float through = 1.0;
	float t_sum = 0.0;
	for (int i = 0; i < 12; i++) {
		float a = (float(i) + jitter) / 12.0;
		float t = t0 + span * a * a;
		float ds = span * (2.0 * float(i) + 1.0) / 144.0;
		vec3 p = origin + dir * t;
		float y = skykit_volume_height(p, origin);
		if (y <= 0.0 || y >= v.bottom) {
			continue;
		}
		// The cloud it fell from is upwind: the lower the rain, the farther it was blown.
		vec2 from = p.xz - downwind * (v.bottom - y) * 0.3;
		vec2 field = skykit_volume_field(from, 0.05, v);
		float heart = field.x * smoothstep(0.45, 0.85, field.y);
		if (heart <= 0.0) {
			continue;
		}
		// Curtains: the noise stretched tall, thinning a little toward the ground.
		vec3 q = vec3(from.x, y, from.y) - carried;
		float curtain = smoothstep(0.25, 0.75, textureLod(noise, vec3(q.x / 6000.0, y / 40000.0, q.z / 6000.0), 3.0).r);
		curtain *= mix(0.6, 1.0, y / v.bottom);
		float step_through = exp(-amount * heart * curtain / 2500.0 * ds);
		float w = through * (1.0 - step_through);
		light += w * lit;
		t_sum += w * t;
		through *= step_through;
	}
	float covered = 1.0 - through;
	mean_t = covered > 1e-4 ? t_sum / covered : 0.0;
	return vec4(light, covered);
}

// The light on a deck, the same along every ray.
struct SkyVolumeLight {
	vec3 toward; // toward what lights it: the sun, or the moon at night
	vec3 key; // that light, at the clouds' height
	vec3 ambient; // the sky's light
	vec3 bounce; // the ground's, back up
	vec3 base_color; // the base's colour, darker in a storm
	float storm; // the weather's storm, 0 to 1
};

// The sun at the clouds' height (it crossed less air than at the ground: golden when the ground's
// is red, and still there a little after it set), or the moon once the sun is well down; in the dusk
// between, only the sky lights them. The sky's light comes from a SkyComposer (worked out from the
// sky's background). A storm makes the clouds thicker and darker.
SkyVolumeLight skykit_volume_light(SkyVolume v) {
	vec3 sun = normalize(skykit_sun.xyz);
	vec3 moon = normalize(skykit_moon.xyz);
	vec3 sun_light = skykit_sun_space.rgb * max(skykit_sun_space.w, 1.0) * skykit_air_sunlight(sun, 0.5 * (v.bottom + v.top));
	float moon_key = max(skykit_moon.w, 0.0) * (1.0 - smoothstep(-0.2, -0.1, sun.y)) * smoothstep(-0.02, 0.08, moon.y);
	bool by_sun = max(sun_light.r, max(sun_light.g, sun_light.b)) > 1e-4 || moon_key <= 0.0;
	SkyVolumeLight l;
	l.storm = clamp(skykit_weather.y, 0.0, 1.0);
	l.toward = by_sun ? sun : moon;
	l.key = (by_sun ? sun_light : skykit_moon_color.rgb * moon_key) * v.brightness * (1.0 - 0.4 * l.storm);
	l.ambient = skykit_air_light.rgb * v.sky_light * (1.0 - 0.4 * l.storm);
	l.bounce = (l.key * max(l.toward.y, 0.0) + l.ambient) * v.ground_light;
	l.base_color = v.base_color * (1.0 - 0.5 * l.storm);
	return l;
}

// The clouds along a ray from `origin` (the camera) toward `dir` (unit), up to `reach` metres (a
// wall, the ground; 1e9 for the sky): rgb the light they send back (premultiplied, linear), a how
// much they cover; `mean_t` how far what the eye sees of them is, in metres (for skykit_volume_air).
// `jitter` 0 to 1 per pixel hides the steps (skykit_blue_noise_at); `pixel_angle` how wide the pixel
// is, in radians (SkyKit.pixel_angle), picks how fine a detail it can show.
vec4 skykit_volume_march(vec3 origin, vec3 dir, float reach, float jitter, float pixel_angle, sampler3D noise, SkyVolume v, out float mean_t) {
	mean_t = 0.0;
	vec2 span = skykit_volume_span(origin, dir, v, min(reach, v.far));
	if (span.y <= span.x) {
		return vec4(0.0);
	}
	SkyVolumeLight l = skykit_volume_light(v);
	vec3 toward = l.toward;
	vec3 key = l.key;
	vec3 ambient = l.ambient;
	vec3 bounce = l.bounce;
	vec3 base_color = l.base_color;
	float storm = l.storm;
	vec3 flash_dir = normalize(skykit_flash.xyz);
	float flash = max(skykit_flash.w, 0.0);
	float cos_theta = dot(dir, toward);
	// Two lobes: a silver lining toward the light, a little light back. Capped, so the light around
	// the sun is a bright halo and not a white disc.
	float lobes = min(mix(skykit_volume_hg(cos_theta, -v.back), skykit_volume_hg(cos_theta, v.forward), v.silver), 8.0);
	float lobes_soft = min(mix(skykit_volume_hg(cos_theta, -v.back * 0.5), skykit_volume_hg(cos_theta, v.forward * 0.5), v.silver), 8.0);
	float lobes_softer = mix(skykit_volume_hg(cos_theta, -v.back * 0.25), skykit_volume_hg(cos_theta, v.forward * 0.25), v.silver);
	// Powder: lit edges are darker seen with the light behind the viewer.
	float powder_view = v.powder * (0.5 - 0.5 * cos_theta);
	float extinction = v.density * (1.0 + storm);
	// The samples sit on a ladder of 2 x steps rungs, evenly spaced between the square roots of the
	// near and far ends (rung k at (√near + (√far - √near) (k + jitter) / rungs)²): steps grow with the
	// distance from the eye, close together near, far apart far, where the clouds are small on the
	// screen, and as close at the deck's bottom seen from the ground as at its top. Two speeds
	// (Schneider 2015): through clear air, every 4th rung, only asking the deck whether there is
	// cloud; at a cloud, 3 rungs back, then every rung until 6 in a row find none. Every pixel's
	// samples stay on the same ladder, so neighbours do not change pattern where they meet a cloud.
	// At most `steps` rungs are marched inside the clouds.
	float n = float(v.steps * 2);
	float root_near = sqrt(span.x);
	float root_span = sqrt(span.y) - root_near;
	vec3 light = vec3(0.0);
	float through = 1.0;
	float thick = v.top - v.bottom;
	float t_sum = 0.0;
	int k = 0;
	int short_left = 0;
	int marched = 0;
	for (int i = 0; i < 1024; i++) {
		if (k >= v.steps * 2 || marched >= v.steps || through < 0.01) {
			break;
		}
		float r0 = root_near + root_span * (float(k) + jitter) / n;
		float r1 = root_near + root_span * (float(k + 1) + jitter) / n;
		float t = r0 * r0;
		float ds = r1 * r1 - t;
		vec3 p = origin + dir * t;
		float h = (skykit_volume_height(p, origin) - v.bottom) / thick;
		vec2 field = h > 0.0 && h < 1.0 ? skykit_volume_field(p.xz, h, v) : vec2(0.0);
		// Inside a cloud's shape: under the deck's cover and under that cloud's own top.
		bool inside = field.x > 0.0 && h < skykit_volume_top(field.y, v);
		if (short_left <= 0) {
			if (inside) {
				short_left = 6;
				k = max(k - 3, 0);
			} else {
				k += 4;
			}
			continue;
		}
		short_left -= 1;
		k += 1;
		if (inside) {
			// The sample stands for a pixel's width there, and a quarter of the step along the ray: what
			// the step skips shows as grain, while the billows a whole step would average away are what
			// gives a far cloud its outline.
			float d = skykit_volume_density(p, h, field, noise, v, max(t * pixel_angle, ds * 0.25), true);
			marched += 1;
			if (d > 0.002) {
				short_left = 6;
				float sigma = d * extinction;
				float depth = skykit_volume_shade(p, origin, toward, noise, v);
				// Octaves of light that bounced inside: each half as strong, half as dimmed and half as
				// forward as the one before (Wrenninge 2013, Hillaire 2016). The last is the light that
				// bounced many times, which fades as 1 / (1 + 0.75 (1 - g) depth) with g about 0.8 and not
				// exponentially (two-stream diffusion): a cloud base is grey, the inside of a storm cloud
				// dark grey, not black.
				float scattered = exp(-depth) * lobes + 0.5 * exp(-depth * 0.5) * lobes_soft + 0.25 * lobes_softer / (1.0 + 0.15 * depth);
				float powder = mix(1.0, 1.0 - exp(-depth * 2.0), powder_view);
				vec3 lit = key * scattered * powder;
				// The sky's light comes down through the cloud over this point, the ground's comes up
				// through the cloud under it (Hillaire 2016: one vertical optical depth each).
				float top_h = skykit_volume_top(field.y, v);
				float above = max(top_h - h, 0.0) * thick * extinction * d * 0.5;
				float under = h * thick * extinction * d * 0.5;
				lit += ambient * (0.75 * exp(-above) + 0.25 / (1.0 + 0.15 * above));
				lit += bounce * (0.75 * exp(-under) + 0.25 / (1.0 + 0.15 * under));
				// Its own colour, from the base's to the top's (Sky Creator's Color Bottom / Top).
				lit *= mix(base_color, v.top_color, smoothstep(0.0, max(v.color_height, 0.01), h / max(top_h, 0.05)));
				if (flash > 0.0) {
					float near_flash = exp(-acos(clamp(dot(dir, flash_dir), -1.0, 1.0)) * 5.0);
					lit += vec3(0.75, 0.8, 1.0) * flash * 40.0 * near_flash * exp(-depth * 0.3);
				}
				float step_through = exp(-sigma * ds);
				float w = through * (1.0 - step_through);
				light += w * lit;
				t_sum += w * t;
				through *= step_through;
			}
		}
	}
	// What is left past the last step is too little to show: the cloud is opaque (a sun behind it
	// would show through the last per cent). A ray that ran out of steps still in a cloud goes on
	// through more of it: under a tenth left, the rest looks like what it saw.
	bool cut = marched >= v.steps && short_left > 0;
	if (through < (cut ? 0.1 : 0.01)) {
		light /= 1.0 - through;
		t_sum /= 1.0 - through;
		through = 0.0;
	}
	float alpha = 1.0 - through;
	// The rain is lit by the sky that the storm over it mostly hides: darker than the open sky.
	float rain_t;
	vec4 rain = skykit_volume_rain(origin, dir, min(reach, v.far), jitter, noise, v, storm, base_color * (ambient * 0.6 + key * 0.08), rain_t);
	if (rain.a > 0.0) {
		// The rain is under the deck: in front of the clouds seen from under them, behind them from over.
		bool under = origin.y < v.bottom;
		vec4 front = under ? rain : vec4(light, alpha);
		vec4 back = under ? vec4(light, alpha) : rain;
		t_sum = under ? rain_t * rain.a + t_sum * (1.0 - rain.a) : t_sum + rain_t * rain.a * (1.0 - alpha);
		light = front.rgb + back.rgb * (1.0 - front.a);
		alpha = front.a + back.a * (1.0 - front.a);
	}
	mean_t = alpha > 1e-4 ? t_sum / alpha : 0.0;
	// The cut at `far` fades in.
	return vec4(light, alpha) * (1.0 - smoothstep(v.far * 0.8, v.far, mean_t));
}

// The air between the eye and the clouds `mean_t` metres away: they melt into the air's colour
// toward the horizon (skykit_air), as fast as the Environment's fog makes the world melt, or by
// v.fade without one (Hillaire 2016, the aerial perspective at the clouds' mean distance).
vec4 skykit_volume_air(vec4 clouds, float mean_t, SkyVolume v) {
	float per_m = skykit_air.w > 0.0 ? skykit_air.w : 1.0 / max(v.fade, 1.0);
	float kept = exp(-per_m * mean_t);
	return vec4(clouds.rgb * kept + skykit_air.rgb * clouds.a * (1.0 - kept), clouds.a);
}

// Past `far`, where the march stops: the deck as a flat layer a third of the way up, on to the
// horizon (a sea of clouds seen from above has no edge), lit as a sunlit top seen from above or a
// base seen from below. One fetch of the cover map at the pixel's size, so it does not shimmer. rgb
// the light it sends back (premultiplied), a how much it covers, fading in over the march's last
// fifth; `t` how far it is.
vec4 skykit_volume_beyond(vec3 origin, vec3 dir, float reach, float pixel_angle, SkyVolume v, out float t) {
	t = 0.0;
	float mid = mix(v.bottom, v.top, 0.3);
	// Under the layer, a ray that meets the ground sees none of it.
	if (origin.y < mid && skykit_volume_meets_ground(origin, dir)) {
		return vec4(0.0);
	}
	float cross = skykit_volume_cross(origin, dir, mid);
	if (cross < v.far * 0.8 || cross > reach) {
		return vec4(0.0);
	}
	// A pixel's footprint stretches along the ray as the look grazes the layer (the slope of the
	// curved height at the crossing).
	float slope = abs(dir.y + dot(dir.xz, dir.xz) * cross / SKYKIT_EARTH_M);
	vec3 p = origin + dir * cross;
	float footprint = cross * pixel_angle / max(slope, 0.01);
	float cover = skykit_cloud_cover_far(p.xz, footprint, v.size, v.cover, v.softness, v.drift, v.pattern, v.variation);
	float a = cover * smoothstep(0.8, 1.0, cross / v.far);
	if (a <= 0.0) {
		return vec4(0.0);
	}
	SkyVolumeLight l = skykit_volume_light(v);
	vec3 lit = origin.y > mid
		? v.top_color * (l.key * (0.15 + 0.35 * max(l.toward.y, 0.0)) + l.ambient)
		: l.base_color * (l.ambient * 0.35 + l.key * 0.05);
	t = cross;
	return vec4(lit * a, a);
}

// `back` (premultiplied) under `front`: decks laid in the order a ray meets them.
vec4 skykit_volume_under(vec4 front, vec4 back) {
	return vec4(front.rgb + back.rgb * (1.0 - front.a), front.a + back.a * (1.0 - front.a));
}

// The clouds along a ray as the eye sees them: marched, and flat past `far`, each through the air
// between it and the eye.
vec4 skykit_volume_clouds(vec3 origin, vec3 dir, float reach, float jitter, float pixel_angle, sampler3D noise, SkyVolume v) {
	float mean_t;
	vec4 clouds = skykit_volume_air(skykit_volume_march(origin, dir, reach, jitter, pixel_angle, noise, v, mean_t), mean_t, v);
	if (clouds.a < 1.0) {
		float far_t;
		vec4 beyond = skykit_volume_beyond(origin, dir, reach, pixel_angle, v, far_t);
		if (beyond.a > 0.0) {
			clouds = skykit_volume_under(clouds, skykit_volume_air(beyond, far_t, v));
		}
	}
	return clouds;
}

#endif
