// SkyStars: a field of stars that never shimmers. The sky is cut in cells (a 3D grid around the
// eye); a cell may hold one star at a point inside it, and a pixel only looks at its own cell, so a
// star costs nothing where there is none. A star is as wide as a few pixels whatever the screen
// (fwidth), many dim and a few bright, with a colour by its temperature, and twinkles more low.

// 0 round, 1 sparkle (a cross on the bright ones), 2 square (pixel art).
vec3 skykit_star_field(vec3 dir, float cells, float density, float size_px, float brightness, float seed,
		int shape, float twinkle, float speed, float time, float colors, float low) {
	vec3 p = dir * cells;
	vec3 cell = floor(p);
	vec3 h = skykit_hash33(cell + seed);
	if (h.x > density) {
		return vec3(0.0);
	}
	vec3 star = cell + 0.25 + 0.5 * skykit_hash33(cell + seed + 17.31);
	vec3 offset = p - star;
	float pixel = max(length(fwidth(p)), 1e-5);
	float radius = max(size_px, 0.5) * pixel * 0.5;
	float glow = 0.0;
	if (shape == 2) {
		vec3 a = abs(offset);
		glow = step(max(a.x, max(a.y, a.z)), radius);
	} else {
		float d = length(offset);
		glow = exp(-d * d / (radius * radius));
		if (shape == 1 && h.y > 0.85) {
			vec3 n = normalize(star);
			vec3 side = normalize(cross(n, abs(n.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
			vec3 up = cross(n, side);
			vec2 q = vec2(dot(offset, side), dot(offset, up)) / radius;
			float spike = exp(-abs(q.x) * 1.5) * exp(-q.y * q.y * 6.0) + exp(-abs(q.y) * 1.5) * exp(-q.x * q.x * 6.0);
			glow += spike * 0.5 * (h.y - 0.85) / 0.15;
		}
	}
	// Many dim, a few bright.
	float bright = brightness * (0.03 + 0.97 * pow(h.y, 8.0));
	float flicker = 1.0 - twinkle * (0.5 + 0.5 * sin(time * speed * (0.6 + h.z) + h.y * 40.0)) * (0.4 + 0.6 * low);
	vec3 tint = mix(vec3(0.62, 0.74, 1.0), vec3(1.0, 0.8, 0.58), h.z);
	return mix(vec3(1.0), tint, clamp(colors, 0.0, 1.0)) * bright * glow * flicker;
}

void skykit_stars_draw(inout SkyKit sk, float amount, float scale, float size_px, float brightness, float twinkle,
		float speed, float colors, int shape, float turn, float day_visibility, float horizon_fade_deg, float seed) {
	float shown = mix(clamp(day_visibility, 0.0, 1.0), 1.0, sk.night) * smoothstep(0.0, sin(radians(max(horizon_fade_deg, 0.01))), sk.dir.y);
	if (shown <= 0.0 || amount <= 0.0) {
		return;
	}
	vec3 dir = skykit_star_dir(sk, turn);
	float low = 1.0 - clamp(sk.dir.y, 0.0, 1.0);
	vec3 light = skykit_star_field(dir, scale, amount * 0.15, size_px, brightness, seed, shape, twinkle, speed, sk.time, colors, low);
	light += skykit_star_field(dir, scale * 0.35, amount * 0.12, size_px * 1.6, brightness * 2.5, seed + 91.7, shape, twinkle, speed, sk.time, colors, low);
	sk.color += light * shown;
}
