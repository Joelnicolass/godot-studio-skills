// Particles that drift with GrassKit's wind (pollen and seeds, small leaves, wind streaks): each one
// is born somewhere in a box around its emitter, drifts with the wind's push at its place (stronger
// in a gust), wanders a little, rises or falls, and fades in and out; in a gust it also shows more.
// Leaves tumble; streaks stretch along their motion and face the camera that carries the emitter.
// The box turns with the emitter's heading only, never its pitch, so a camera looking down still
// has it around its target. Particles live in world space (the emitter's local_coords off), so a
// camera that carries the emitter runs through them. Presentation only. wind_particles.tscn has
// three emitters with this shader (pollen, leaves, streaks). Each particle's shade is applied in
// linear (grass_color.gdshaderinc), so it looks the same in every renderer.
//
// Adapted from the Agsy runner (field-game, wind_drift.gdshader).

shader_type particles;

#include "res://addons/grass_kit/field/grass_color.gdshaderinc"
#include "res://addons/grass_kit/field/grass_wind.gdshaderinc"

group_uniforms spawn;
// Centre of the box where particles are born, from the emitter (m): x right, y up, z back (so -z is
// ahead of a camera). GrassWindParticles sets it for all its emitters.
uniform vec3 box_center_m = vec3(0.0, 2.0, -12.0);
// Half size of that box on each axis (m).
uniform vec3 box_half_m = vec3(10.0, 2.0, 16.0);
group_uniforms motion;
// Drift speed per unit of the wind's push (m/s): at the wind's strength 1 the push is about 0.35
// between gusts and 1.45 in a full gust.
uniform float wind_push = 4.0;
// Steady vertical speed (m/s): above 0 rises (pollen), below 0 falls (leaves).
uniform float rise_m_s = 0.1;
// How far each particle wanders off the wind (m/s), slowly changing direction.
uniform float wander_m_s = 0.4;
// Turns per second of a tumbling particle (0 = it keeps facing its way: pollen, streaks).
uniform float tumble_turns_s = 0.0;
// Streaks: the length grows with the speed (m of length per m/s); 0 = plain cards.
uniform float stretch_s = 0.0;
group_uniforms look;
// Size range (m), picked at birth.
uniform vec2 size_m = vec2(0.03, 0.06);
// Width over length of a card (leaves 0.5, streaks thin).
uniform float aspect = 1.0;
uniform vec4 color : source_color = vec4(1.0, 0.97, 0.8, 0.8);
// How much each particle's colour varies (lighter or darker).
uniform float color_variation : hint_range(0.0, 1.0) = 0.15;
// How much of its alpha a particle keeps out of a gust (1 = same in calm and gusts).
uniform float calm_alpha : hint_range(0.0, 1.0) = 0.5;
// Share of its life spent fading in, and again fading out.
uniform float fade : hint_range(0.0, 0.5) = 0.2;
group_uniforms;

float hash11(uint n) {
	n = (n << 13u) ^ n;
	n = n * (n * n * 15731u + 789221u) + 1376312589u;
	return float(n & 0x7fffffffu) / float(0x7fffffff);
}

float rand(uint seed, uint salt) {
	return hash11(seed * 7919u + salt * 104729u + 1u);
}

void start() {
	uint seed = NUMBER + RANDOM_SEED * 131u;
	if (RESTART_POSITION) {
		vec3 r = vec3(rand(seed, 1u), rand(seed, 2u), rand(seed, 3u)) * 2.0 - 1.0;
		vec3 local = box_center_m + r * box_half_m;
		// The emitter's heading on the ground plane only: its pitch never tips the box into the ground.
		vec3 ahead = -EMISSION_TRANSFORM[2].xyz;
		ahead.y = 0.0;
		ahead = length(ahead) > 0.001 ? normalize(ahead) : vec3(0.0, 0.0, -1.0);
		vec3 right = vec3(-ahead.z, 0.0, ahead.x);
		vec3 at = EMISSION_TRANSFORM[3].xyz + right * local.x + vec3(0.0, local.y, 0.0) - ahead * local.z;
		TRANSFORM = mat4(1.0);
		TRANSFORM[3].xyz = at;
	}
	VELOCITY = vec3(0.0);
	// x: phase, y: age (0..1), z: size, w: a random turn axis.
	CUSTOM = vec4(rand(seed, 4u), 0.0, mix(size_m.x, size_m.y, rand(seed, 5u)), rand(seed, 6u));
	float shade = 1.0 + (rand(seed, 7u) - 0.5) * 2.0 * color_variation;
	COLOR = vec4(grasskit_from_linear(grasskit_to_linear(color.rgb) * shade), 0.0);
}

void process() {
	CUSTOM.y = clamp(CUSTOM.y + DELTA / max(LIFETIME, 0.001), 0.0, 1.0);
	vec3 at = TRANSFORM[3].xyz;
	float t = grasskit_wind_clock() + CUSTOM.x * 50.0;
	vec2 push = grasskit_wind_push(at.xz) * wind_push;
	vec2 wander = vec2(sin(t * 0.7), cos(t * 0.53 + 1.7)) * wander_m_s;
	VELOCITY = vec3(push.x + wander.x, rise_m_s + sin(t * 1.3) * wander_m_s * 0.5, push.y + wander.y);

	float gust = grasskit_wind_gust(at.xz);
	float life = smoothstep(0.0, fade, CUSTOM.y) * (1.0 - smoothstep(1.0 - fade, 1.0, CUSTOM.y));
	COLOR.a = color.a * life * mix(calm_alpha, 1.0, gust);

	float size = CUSTOM.z;
	mat3 basis = mat3(1.0);
	if (stretch_s > 0.0) {
		// Along its motion: x is the streak's length, y its width (facing up).
		vec3 along = length(VELOCITY) > 0.001 ? normalize(VELOCITY) : vec3(1.0, 0.0, 0.0);
		// Its width faces the camera that carries the emitter, so a streak along the view stays seen.
		vec3 side = normalize(cross(along, at - EMISSION_TRANSFORM[3].xyz) + vec3(0.0, 0.001, 0.0));
		float len = size + length(VELOCITY) * stretch_s;
		basis = mat3(along * len, side * size * aspect, cross(along, side) * size);
	} else if (tumble_turns_s > 0.0) {
		float a = (grasskit_wind_clock() * tumble_turns_s + CUSTOM.x) * TAU;
		vec3 axis = normalize(vec3(CUSTOM.w - 0.5, 0.6, 0.5 - CUSTOM.x));
		float c = cos(a);
		float s = sin(a);
		mat3 turn = mat3(
			vec3(c + axis.x * axis.x * (1.0 - c), axis.y * axis.x * (1.0 - c) + axis.z * s,
				axis.z * axis.x * (1.0 - c) - axis.y * s),
			vec3(axis.x * axis.y * (1.0 - c) - axis.z * s, c + axis.y * axis.y * (1.0 - c),
				axis.z * axis.y * (1.0 - c) + axis.x * s),
			vec3(axis.x * axis.z * (1.0 - c) + axis.y * s, axis.y * axis.z * (1.0 - c) - axis.x * s,
				c + axis.z * axis.z * (1.0 - c)));
		basis = turn * mat3(vec3(size, 0.0, 0.0), vec3(0.0, size * aspect, 0.0), vec3(0.0, 0.0, size));
	} else {
		basis = mat3(vec3(size, 0.0, 0.0), vec3(0.0, size, 0.0), vec3(0.0, 0.0, size));
	}
	TRANSFORM[0].xyz = basis[0];
	TRANSFORM[1].xyz = basis[1];
	TRANSFORM[2].xyz = basis[2];
}
