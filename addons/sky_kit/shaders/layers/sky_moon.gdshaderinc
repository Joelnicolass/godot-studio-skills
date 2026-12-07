// SkyMoon: a moon lit from one side. Its phase comes from where the sun is (the lit side faces it,
// so it is full opposite the sun and new beside it), or from a number. Its face is a texture (a
// photo of the full moon, square) or made in the shader; the dark side keeps a little earthshine.
// The disc covers the stars behind it at night; by day it is pale.

#include "res://addons/sky_kit/shaders/layers/sky_bodies.gdshaderinc"

// The moon's face where no texture is given, 0 to 1: dark seas and small craters.
float skykit_moon_face(vec3 n, float detail) {
	float seas = smoothstep(0.42, 0.62, skykit_fbm3(n * 1.7 + vec3(3.1, 1.7, 0.4), 4));
	float craters = skykit_fbm3(n * 9.0, 3);
	return clamp(1.0 - detail * (0.45 * seas + 0.35 * smoothstep(0.55, 0.75, craters)), 0.0, 1.0);
}

// Where `dir` looks on the face texture of a moon at `center` (0 to 1 on the disc).
vec2 skykit_moon_uv(vec3 dir, vec3 center, float size_deg) {
	vec3 right;
	vec3 up;
	skykit_body_frame(center, right, up);
	return skykit_body_disc(dir, center, right, up, radians(max(size_deg, 0.01)) * 0.5) * vec2(0.5, -0.5) + 0.5;
}

// `lit_by`: 0 the sun, 1 the phase given. `face`: the texture's colour there (a < 0: none).
void skykit_moon_draw(inout SkyKit sk, vec3 center, vec3 color, float size_deg, float energy, int lit_by, float phase,
		vec4 face, float detail, float earthshine, float halo, float halo_size_deg, float day_visibility,
		bool below_horizon) {
	float shown = mix(clamp(day_visibility, 0.0, 1.0), 1.0, sk.night) * (below_horizon ? 1.0 : smoothstep(-0.006, 0.002, sk.dir.y));
	if (shown <= 0.0) {
		return;
	}
	vec3 right;
	vec3 up;
	skykit_body_frame(center, right, up);
	vec3 light = sk.sun;
	if (lit_by == 1) {
		float a = fract(phase) * 6.2831853;
		light = normalize(center * cos(a) + right * sin(a) + vec3(0.0, 1e-4, 0.0));
	}
	// How much of its face is lit, seen from here: 0 new, 1 full.
	float full = 0.5 - 0.5 * dot(center, light);
	float angle = skykit_angle(sk.dir, center);
	sk.color += color * halo * full * exp(-angle / max(radians(halo_size_deg), 1e-4)) * shown;
	if (sk.cubemap) {
		return;
	}
	float radius = radians(max(size_deg, 0.01)) * 0.5;
	vec2 disc = skykit_body_disc(sk.dir, center, right, up, radius);
	float cover = skykit_disc_cover(disc);
	if (cover <= 0.0) {
		return;
	}
	float r2 = min(dot(disc, disc), 1.0);
	vec3 local = vec3(disc, sqrt(1.0 - r2));
	vec3 normal = right * local.x + up * local.y - center * local.z;
	float albedo = face.a >= 0.0 ? skykit_luma(face.rgb) * 1.6 : skykit_moon_face(local, detail);
	float lit = smoothstep(-0.04, 0.12, dot(normal, light));
	vec3 surface = color * albedo * energy * (lit + earthshine * (1.0 - lit));
	if (face.a >= 0.0) {
		surface = face.rgb * 1.6 * energy * (lit + earthshine * (1.0 - lit)) * color;
	}
	// The dark side hides the stars and the night behind it; by day the air in front shows.
	sk.color *= 1.0 - cover * 0.9 * sk.night;
	sk.color += surface * cover * shown;
}
