// One step of a MistField3D's mist, drawn into its own texture (a SubViewport). Each texel is a
// spot of the field's window: r how much mist lies there (about 0.5 as it rests in a bank; 0 none, 1
// a heap), g how far it is lifted (0 to 1), b and a its velocity (0.5 still, MistPatch.MAX_SPEED
// metres a second at 0 and 1). It reads the step before (the other texture of the pair: a texture
// cannot read itself), shifted by the cells the window moved, carries everything along its velocity
// and the wind, lets the mist settle back toward its banks (a shape texture the wind carries and that
// changes as it goes, inside the mask) and calm down, and applies this step's pushes, each a MistPush
// (see mist_push.gd): it clears, thickens, lifts, drags, pushes out and turns the mist, and while it
// moves heaps the mist it pushed aside and leaves a pair of eddies behind.
shader_type canvas_item;
render_mode blend_disabled;

const int MAX_PUSHES = 16;
const float MAX_SPEED = 8.0;

// The step before, and how far (in its uv) the window moved since: this step reads it shifted.
uniform sampler2D previous : filter_linear, repeat_disable;
uniform vec2 shift = vec2(0.0);
// The window's size in metres (x, z), its middle in the field's space, and the seconds since the
// step before.
uniform vec2 size = vec2(24.0);
uniform vec2 center = vec2(0.0);
uniform float dt = 0.016;
// The wind, metres a second on x and z, and where it has carried the banks (metres).
uniform vec2 wind = vec2(0.0);
uniform vec2 noise_drift = vec2(0.0);
// The banks: a tiling texture (r) the mist gathers where it is light, how big it is in metres, how
// much of the ground the banks cover (1: all of it, a carpet), how far they have changed (metres of
// the second layer's own drift), and how patchy the mist is inside them (0: even).
uniform sampler2D shape_texture : filter_linear_mipmap, repeat_enable;
uniform float shape_size = 6.0;
uniform float coverage = 1.0;
uniform vec2 evolved = vec2(0.0);
uniform float breakup = 0.3;
// Where the mist can lie (r, 0 to 1) over mask_area (x, z of its corner, width, depth: the field's
// space); off the area, mask_outside. use_mask 0: everywhere.
uniform sampler2D mist_mask : filter_linear, repeat_disable;
uniform vec4 mask_area = vec4(-12.0, -12.0, 24.0, 24.0);
uniform float mask_outside = 1.0;
uniform float use_mask = 0.0;
// Seconds for a furrow to fill back in (about two thirds of the way).
uniform float refill_seconds = 3.0;
// Seconds for a lifted cloud to settle, and for a push to calm down.
uniform float settle_seconds = 2.5;
uniform float calm_seconds = 1.2;
// Pushes (MistPush.packed): where (x, y 0 to 1 on the patch, radius in metres, strength 0 to 1),
// motion (its velocity x, y in metres a second, outward, swirl), change (clear, thicken, lift,
// drag), trail (heap, wake).
uniform vec4 push_at[MAX_PUSHES];
uniform vec4 push_motion[MAX_PUSHES];
uniform vec4 push_change[MAX_PUSHES];
uniform vec4 push_trail[MAX_PUSHES];
uniform int pushes = 0;
// 1: start over, the mist at rest everywhere.
uniform float reset = 0.0;
// 1 where the texture keeps 8 bits a channel: the rounding dithers (see the end).
uniform float dither = 0.0;
// A number that changes each step, so the dither differs each time.
uniform float frame = 0.0;

// Seconds for the mist to take a push's outward and turning speed and its drag at full strength.
const float PUSH_SECONDS = 0.15;
const float DRAG_SECONDS = 0.033;
// While a push moves through the mist (its own motion less the wind's: a body standing in the wind
// moves through it too): how fast the mist it pushes aside piles up (a second, a share of its speed),
// how hard it moves away, and how hard the eddies behind it turn.
const float HEAP_RATE = 2.4;
const float ASIDE = 1.5;
const float EDDY = 0.5;

// The texture's mip for a texel of this simulation, so it does not shimmer in stripes.
float shape_lod(float scale) {
	float per_texel = float(textureSize(shape_texture, 0).x) * size.x / max(shape_size * scale, 0.1) / float(textureSize(previous, 0).x);
	return log2(max(per_texel, 1.0));
}

// The mist as it rests at `uv` of the window: in banks that the wind carries and that change shape
// (two layers of the texture sliding past each other), patchy inside, and only inside the mask.
float rest_density(vec2 uv) {
	vec2 world = (uv - 0.5) * size + center;
	vec2 near = (world - noise_drift) / max(shape_size, 0.1);
	// The second layer is larger, turned, drifts slower and on its own, so the banks change.
	vec2 far = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * (world - noise_drift * 0.6 - evolved) / max(shape_size * 2.37, 0.1) + vec2(0.31, 0.67);
	float shape = textureLod(shape_texture, near, shape_lod(1.0)).r * 0.55 + textureLod(shape_texture, far, shape_lod(2.37)).r * 0.45;
	// The kit's noise spans about 0.03 to 0.9: near 0 no bank is left, near 1 they close into a carpet
	// (smoothly, no jump at the end).
	float middle = 0.82 - coverage * 0.64;
	float banks = smoothstep(middle - 0.1, middle + 0.1, shape);
	banks = mix(banks, 1.0, smoothstep(0.9, 1.0, coverage)) * smoothstep(0.0, 0.1, coverage);
	float patches = mix(1.0, 0.35 + shape * 1.3, breakup);
	float mask = 1.0;
	if (use_mask > 0.5) {
		vec2 in_mask = (world - mask_area.xy) / max(mask_area.zw, vec2(1e-3));
		bool inside = in_mask.x >= 0.0 && in_mask.y >= 0.0 && in_mask.x <= 1.0 && in_mask.y <= 1.0;
		mask = inside ? textureLod(mist_mask, in_mask, 0.0).r : mask_outside;
	}
	return 0.5 * banks * patches * mask;
}

vec4 read(vec2 uv) {
	// Past the edge of the step before (or a cell the window just moved onto): mist at rest, so the
	// wind brings it in.
	vec2 at = uv + shift;
	if (at.x < 0.0 || at.y < 0.0 || at.x > 1.0 || at.y > 1.0) {
		return vec4(rest_density(uv), 0.0, 0.5, 0.5);
	}
	return texture(previous, at);
}

vec2 speed_of(vec4 texel) {
	return (texel.ba - 0.5) * 2.0 * MAX_SPEED;
}

// A number from 0 to 1 for this texel and step.
float hash(vec2 texel, float step_index) {
	vec3 p = fract(vec3(texel, step_index) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	float resting = rest_density(UV);
	if (reset > 0.5) {
		COLOR = vec4(resting, 0.0, 0.5, 0.5);
	} else {
		vec4 here = read(UV);
		vec2 moving = speed_of(here);
		// Where this spot's mist was a step ago (semi-Lagrangian advection).
		vec4 was = read(UV - (moving + wind) * dt / size);
		float density = was.r;
		float lifted = was.g;
		vec2 velocity = speed_of(was);
		density = mix(density, resting, 1.0 - exp(-dt / max(refill_seconds, 0.05)));
		lifted *= exp(-dt / max(settle_seconds, 0.05));
		velocity *= exp(-dt / max(calm_seconds, 0.05));
		vec2 at = UV * size;
		for (int i = 0; i < MAX_PUSHES; i++) {
			if (i >= pushes) {
				break;
			}
			vec4 where = push_at[i];
			vec2 middle = where.xy * size;
			float radius = max(where.z, 0.01);
			vec2 offset = at - middle;
			float away = length(offset);
			// Its pushes reach twice the radius, and the eddies behind it further (fainter than 1/2000
			// past four radii).
			if (away > radius * 4.0) {
				continue;
			}
			float strength = where.w;
			vec4 motion = push_motion[i];
			vec4 change = push_change[i];
			vec4 trail = push_trail[i];
			// Full up to half the radius, none past it; its pushes reach twice as far.
			float inside = (1.0 - smoothstep(radius * 0.5, radius, away)) * strength;
			float reach = (1.0 - smoothstep(radius, radius * 2.0, away)) * strength;
			vec2 out_dir = away > 1e-4 ? offset / away : vec2(0.0);
			// How it moves through the mist: the wind carries the mist past a body standing still.
			vec2 through = motion.xy - wind;
			vec2 round_dir = vec2(-out_dir.y, out_dir.x);
			// The mist where it is: cleared, thickened, lifted, dragged along.
			density = mix(density, 0.0, inside * (1.0 - exp(-change.x * dt)));
			density = min(density + inside * change.y * dt, 1.0);
			lifted = min(lifted + inside * change.z * dt, 1.0);
			// Dragged: the mist there moves with it, the wind included.
			velocity = mix(velocity, through, inside * change.w * (1.0 - exp(-dt / DRAG_SECONDS)));
			// Pushed out and turned, up to that speed (never slowed down).
			float take = reach * (1.0 - exp(-dt / PUSH_SECONDS));
			float gap = motion.z - dot(velocity, out_dir);
			if (gap * motion.z > 0.0) {
				velocity += out_dir * gap * take;
			}
			gap = motion.w - dot(velocity, round_dir);
			if (gap * motion.w > 0.0) {
				velocity += round_dir * gap * take;
			}
			float speed = length(through);
			if (speed > 0.05) {
				vec2 along = through / speed;
				vec2 across = vec2(-along.y, along.x);
				// The mist it pushes aside piles up at its sides and ahead (not behind: that is its
				// furrow), and moves away: around a body standing in the wind.
				float ahead = smoothstep(-radius, radius * 0.5, dot(offset, along));
				float rim = smoothstep(radius * 2.0, radius * 1.1, away) * smoothstep(radius * 0.5, radius, away) * ahead * strength;
				density = min(density + rim * trail.x * min(speed, 1.0) * HEAP_RATE * dt, 1.0);
				velocity += out_dir * speed * rim * trail.x * ASIDE * dt;
				// Behind it, a pair of eddies, one each side, turning toward its wake.
				for (int k = 0; k < 2; k++) {
					float s = float(k) * 2.0 - 1.0;
					vec2 eddy = middle - along * radius * 1.2 + across * s * radius * 0.9;
					vec2 round_it = at - eddy;
					float near = length(round_it);
					float fall = exp(-near * near / (radius * radius * 0.8));
					velocity += vec2(-round_it.y, round_it.x) * s / max(near, 0.05) * speed * trail.y * fall * strength * EDDY * dt;
				}
			}
		}
		// Capped by its length, so a fast drag keeps its direction.
		velocity *= min(1.0, MAX_SPEED / max(length(velocity), 1e-4));
		COLOR = vec4(density, lifted, velocity / (2.0 * MAX_SPEED) + 0.5);
	}
	// Where the texture keeps 8 bits a channel (a browser without float targets), a slow fill (less
	// than half a step a frame) would round away: dithered rounding keeps it on average. With half
	// floats it would only add noise.
	COLOR += dither * (vec4(hash(FRAGCOORD.xy, frame), hash(FRAGCOORD.yx, frame + 7.0), hash(FRAGCOORD.xy + 17.0, frame), hash(FRAGCOORD.yx + 29.0, frame)) - 0.5) / 255.0;
	COLOR = clamp(COLOR, 0.0, 1.0);
}
