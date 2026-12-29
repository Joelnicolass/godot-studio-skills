// The tall mist of a MistBanks3D, written into the renderer's volumetric fog: thick at the ground, and torn higher up
// into banks and veils that the wind carries. Whoever stands in it is hidden in parts, more or less at each height, and
// the lights and their shadows cross it. It lies on the same ground as the carpet of its MistField3D, and it is thin
// where a body opened the carpet.
shader_type fog;

// The field's: its simulation (r how much mist, 0.5 at rest), its ground (r, in its space), its window.
uniform sampler2D mist_sim : filter_linear, repeat_disable;
uniform sampler2D mist_ground : filter_linear, repeat_disable;
uniform sampler2D shape_texture : filter_linear, repeat_enable;
// Where there can be mist: as in mist_sim.gdshader.
uniform sampler2D mist_mask : filter_linear, repeat_disable;
uniform vec4 mask_area = vec4(-12.0, -12.0, 24.0, 24.0);
uniform float mask_outside = 1.0;
uniform float use_mask = 0.0;
uniform mat4 local_from_world = mat4(1.0);
uniform vec2 size = vec2(24.0);
uniform vec2 center = vec2(0.0);
uniform vec2 noise_drift = vec2(0.0);
uniform float edge_fade = 6.0;
// Where the camera is, in the field's space, and how far from it there is no tall mist.
uniform vec3 eye = vec3(0.0);
uniform float clear_near = 2.0;
uniform vec3 mist_color : source_color = vec3(0.95);
uniform float density = 0.25;
uniform float height = 2.4;
uniform float coverage = 0.6;
uniform float torn = 0.7;
uniform float bank_size = 14.0;
uniform float evolved = 0.0;

// A noise with height made out of a flat one: slices of it, each one from another place.
float slices(vec2 at, float level, float drift) {
	float below = floor(level);
	float part = smoothstep(0.0, 1.0, level - below);
	vec2 jump = vec2(0.371, 0.713);
	float low = textureLod(shape_texture, at + jump * below + drift, 0.0).r;
	float high = textureLod(shape_texture, at + jump * (below + 1.0) + drift, 0.0).r;
	return mix(low, high, part);
}

float mask_at(vec2 at) {
	if (use_mask < 0.5) {
		return 1.0;
	}
	vec2 uv = (at - mask_area.xy) / max(mask_area.zw, vec2(1e-3));
	bool inside = uv == clamp(uv, 0.0, 1.0);
	return inside ? textureLod(mist_mask, uv, 0.0).r : mask_outside;
}

void fog() {
	vec3 at = (local_from_world * vec4(WORLD_POSITION, 1.0)).xyz;
	vec2 uv = (at.xz - center) / size + 0.5;
	vec2 half_size = size * 0.5;
	float inside_m = (1.0 - length((uv - 0.5) * 2.0)) * min(half_size.x, half_size.y);
	float up = at.y - textureLod(mist_ground, uv, 0.0).r;
	vec2 blown = (at.xz - noise_drift) / bank_size;
	// Broad banks: where they gather, the mist climbs.
	float broad = textureLod(shape_texture, blown + evolved * 0.013, 0.0).r * 0.6 + textureLod(shape_texture, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * blown * 0.41 + 0.31 - evolved * 0.007, 0.0).r * 0.4;
	float middle = 0.82 - coverage * 0.64;
	float bank = smoothstep(middle - 0.13, middle + 0.13, broad);
	// Each bank as high as it wants: seen from afar they make no straight line.
	float swell = textureLod(shape_texture, blown * 0.23 + 0.57, 0.0).r;
	float top = height * mix(0.15, 1.0, bank) * mix(0.35, 1.3, smoothstep(0.25, 0.75, swell));
	// Thinner and thinner with no edge to be seen: at `top` there is a tenth left.
	float body = exp(-2.3 * max(up, 0.0) / top) * smoothstep(height * 2.0, height * 1.2, up);
	// Veils: they tear the bank, little at the ground and more and more higher up.
	float veil = slices(at.xz * 0.13 - noise_drift * 0.16, at.y * 0.75, evolved * 0.03) * 0.7 + slices(at.xz * 0.37 - noise_drift * 0.43 + 0.17, at.y * 1.6, -evolved * 0.06) * 0.3;
	float high = smoothstep(0.0, 0.5, up / height);
	float hole = mix(0.3, 0.6, high);
	float left = mix(1.0, smoothstep(hole - 0.07, hole + 0.07, veil) * mix(1.2, 3.2, high), torn * smoothstep(0.0, 0.15, up / height));
	// What a body opened down there is open here too, up to its waist.
	float open = mix(clamp(textureLod(mist_sim, uv, 0.0).r * 2.0, 0.0, 1.0), 1.0, smoothstep(0.3, 1.3, up));
	float near = smoothstep(clear_near * 0.5, clear_near * 1.5 + 0.01, distance(at, eye));
	float edge = smoothstep(0.0, max(edge_fade, 0.01), inside_m);
	DENSITY = density * body * mix(0.25, 1.0, bank) * left * open * near * edge * mask_at(at.xz) * step(-0.6, up);
	ALBEDO = mist_color;
}
