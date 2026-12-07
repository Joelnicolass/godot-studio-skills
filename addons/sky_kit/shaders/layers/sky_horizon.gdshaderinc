// SkyHills and SkyHaze: what stands along the horizon. Rows of hills, peaks, mesas or trees as
// silhouettes that fade into the horizon's colour the farther they are (and darken at night), with
// a rim of sunlight on their tops; and a band of haze that melts the horizon.

// The angle (degrees) a row of hills reaches at an azimuth (radians). Row 0 is the nearest.
// shape: 0 rounded hills, 1 peaks, 2 mesas, 3 trees.
float skykit_hills_height(float azimuth, float row, float height_deg, float roughness, int shape, float pattern) {
	vec2 around = vec2(cos(azimuth), sin(azimuth));
	float freq = (1.5 + row * 1.2) * (0.6 + roughness * 1.6);
	float n = skykit_fbm2(around * freq + vec2(row * 7.31 + pattern, row * 3.17 - pattern), 4);
	if (shape == 1) {
		n = 1.0 - abs(n * 2.0 - 1.0);
		n = n * n * 1.3;
	} else if (shape == 2) {
		n = smoothstep(0.46, 0.54, n) * 0.85 + n * 0.15;
	} else if (shape == 3) {
		float jitter = skykit_noise2(around * 160.0 + vec2(row * 11.0, pattern));
		float spikes = abs(fract(azimuth * (110.0 + row * 50.0) / 3.14159265 + jitter) * 2.0 - 1.0);
		n = 0.45 + 0.3 * n + 0.35 * (1.0 - spikes) * (0.4 + 0.6 * jitter);
	}
	return height_deg * mix(1.0, 0.5, row / 3.0) * n;
}

void skykit_hills_draw(inout SkyKit sk, vec3 color, int rows, float height_deg, float roughness, int shape, float fade,
		float night_dark, float rim, float pattern) {
	float elevation = degrees(asin(clamp(sk.dir.y, -1.0, 1.0)));
	if (elevation > height_deg * 1.4 + 0.5) {
		return;
	}
	float azimuth = atan(sk.dir.x, -sk.dir.z);
	float aa = max(fwidth(elevation) * 1.25, 1e-4);
	vec2 flat_dir = normalize(sk.dir.xz + vec2(1e-5));
	vec2 flat_sun = normalize(sk.sun.xz + vec2(1e-5));
	float toward = pow(max(dot(flat_dir, flat_sun), 0.0), 4.0) * (1.0 - sk.night) * smoothstep(-0.05, 0.1, sk.sun.y);
	int count = clamp(rows, 1, 4);
	for (int i = 3; i >= 0; i--) {
		if (i >= count) {
			continue;
		}
		float row = float(i);
		float top = skykit_hills_height(azimuth, row, height_deg, roughness, shape, pattern);
		float cover = 1.0 - smoothstep(top - aa, top, elevation);
		if (cover <= 0.0) {
			continue;
		}
		float far = count > 1 ? row / float(count - 1) : 0.0;
		vec3 c = mix(color, sk.horizon, clamp(fade, 0.0, 1.0) * far);
		c *= mix(1.0, 1.0 - clamp(night_dark, 0.0, 1.0), sk.night);
		c += sk.sun_color * sk.sun_energy * rim * toward * smoothstep(top - 1.2, top, elevation) * (1.0 - far * 0.6);
		sk.color = mix(sk.color, c, cover);
	}
}

void skykit_haze_draw(inout SkyKit sk, vec3 color, float height_deg, float density, float softness, float sun_glow, float below) {
	float elevation = degrees(asin(clamp(sk.dir.y, -1.0, 1.0)));
	float up = clamp(max(elevation, 0.0) / max(height_deg, 0.01), 0.0, 1.0);
	float amount = clamp(density, 0.0, 1.0) * pow(1.0 - up, max(softness, 0.05));
	if (elevation < 0.0) {
		amount = mix(amount, clamp(density, 0.0, 1.0), clamp(below, 0.0, 1.0));
	}
	vec3 c = color + sk.sun_color * sk.sun_energy * sun_glow * pow(max(dot(sk.dir, sk.sun), 0.0), 8.0) * (1.0 - sk.night);
	sk.color = mix(sk.color, c, amount);
}
