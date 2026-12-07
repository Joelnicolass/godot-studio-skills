// SkyPlanet: a planet or a big moon hanging in the sky, lit by the sun (a lit side, a dark side, a
// thin air glowing at its rim), with bands like a gas giant or a texture, and an optional ring that
// passes in front of it and behind it and lies in its shadow.

#include "res://addons/sky_kit/shaders/layers/sky_bodies.gdshaderinc"

// Where `dir` looks on a planet's surface map (equirectangular, around its own up), or (−1, −1)
// off it.
vec2 skykit_planet_uv(vec3 dir, vec3 center, float size_deg, float spin) {
	vec3 right;
	vec3 up;
	skykit_body_frame(center, right, up);
	vec2 disc = skykit_body_disc(dir, center, right, up, radians(max(size_deg, 0.01)) * 0.5);
	float r2 = dot(disc, disc);
	if (r2 >= 1.0) {
		return vec2(-1.0);
	}
	vec3 local = vec3(disc.x, disc.y, sqrt(1.0 - r2));
	return vec2(fract(atan(local.x, local.z) / 6.2831853 + 0.5 + spin), acos(clamp(local.y, -1.0, 1.0)) / 3.14159265);
}

void skykit_planet_draw(inout SkyKit sk, vec3 center, float size_deg, vec3 day_color, vec3 night_color, vec4 surface,
		float bands, float band_scale, vec3 air, float air_amount, bool has_ring, float ring_inner, float ring_outer,
		float ring_tilt_deg, float ring_roll_deg, vec3 ring_color, float ring_opacity, float energy, float day_visibility,
		bool below_horizon, float pattern) {
	float shown = mix(clamp(day_visibility, 0.0, 1.0), 1.0, sk.night) * (below_horizon ? 1.0 : smoothstep(-0.006, 0.002, sk.dir.y));
	if (shown <= 0.0) {
		return;
	}
	vec3 right;
	vec3 up;
	skykit_body_frame(center, right, up);
	float roll = radians(ring_roll_deg);
	vec3 ring_right = right * cos(roll) + up * sin(roll);
	vec3 ring_up = -right * sin(roll) + up * cos(roll);
	float radius = tan(radians(max(size_deg, 0.01)) * 0.5);
	vec3 light_dir = sk.sun;
	// The planet: a sphere of `radius` at distance 1 along center.
	float b = dot(sk.dir, center);
	float inside = b * b - (1.0 - radius * radius);
	float t_planet = inside > 0.0 && b > 0.0 ? b - sqrt(inside) : 1e9;
	vec3 planet = vec3(0.0);
	float planet_cover = 0.0;
	vec2 disc = skykit_body_disc(sk.dir, center, right, up, atan(radius));
	planet_cover = skykit_disc_cover(disc);
	if (planet_cover > 0.0) {
		float r2 = min(dot(disc, disc), 1.0);
		vec3 local = vec3(disc, sqrt(1.0 - r2));
		vec3 normal = right * local.x + up * local.y - center * local.z;
		float lit = smoothstep(-0.05, 0.2, dot(normal, light_dir));
		vec3 albedo = day_color;
		if (surface.a >= 0.0) {
			albedo = surface.rgb;
		} else if (bands > 0.0) {
			float wobble = skykit_fbm3(local * 3.0 + vec3(pattern), 3);
			float stripe = 0.5 + 0.5 * sin((local.y + wobble * 0.25) * band_scale + pattern);
			albedo = mix(day_color, day_color * vec3(0.72, 0.62, 0.55), stripe * bands);
		}
		float rim = pow(1.0 - local.z, 3.0);
		planet = albedo * lit * energy + night_color * (1.0 - lit) + air * air_amount * rim * (0.25 + lit);
	}
	// Its air glows a little past its rim, where the sun lights it.
	float past = max(length(disc) - 1.0, 0.0);
	vec3 glow = air * air_amount * exp(-past * 30.0) * (1.0 - planet_cover) * smoothstep(-0.2, 0.4, dot(skykit_unit(sk.dir - center * b, center), light_dir));
	vec3 ring = vec3(0.0);
	float ring_cover = 0.0;
	bool ring_front = false;
	if (has_ring) {
		vec3 normal = normalize(ring_up * cos(radians(ring_tilt_deg)) - center * sin(radians(ring_tilt_deg)));
		float facing = dot(sk.dir, normal);
		if (abs(facing) > 1e-5) {
			float t_ring = dot(center, normal) / facing;
			vec3 point = sk.dir * t_ring - center;
			float at = length(point) / radius;
			if (t_ring > 0.0 && at > ring_inner && at < ring_outer) {
				float across = (at - ring_inner) / max(ring_outer - ring_inner, 1e-4);
				float rings = 0.55 + 0.45 * sin(across * 70.0 + pattern) * sin(across * 23.0 + 1.3);
				float edge = smoothstep(0.0, 0.04, across) * smoothstep(1.0, 0.92, across);
				// In the planet's shadow?
				float lb = dot(point, light_dir);
				float lc = dot(point, point) - radius * radius;
				float shade = (lb < 0.0 && lb * lb - lc > 0.0) ? 0.12 : 1.0;
				ring = ring_color * energy * shade * (0.35 + 0.65 * abs(dot(normal, light_dir)));
				ring_cover = clamp(ring_opacity * rings * edge, 0.0, 1.0);
				ring_front = t_ring < t_planet;
			}
		}
	}
	vec3 behind = sk.color;
	if (!ring_front) {
		behind = mix(behind, behind * (1.0 - 0.5 * ring_cover) + ring * ring_cover, ring_cover);
	}
	behind = mix(behind, planet, planet_cover * shown);
	if (ring_front) {
		behind = mix(behind, behind * (1.0 - 0.5 * ring_cover) + ring * ring_cover, ring_cover);
	}
	sk.color = mix(sk.color, behind, shown) + glow * shown;
}
