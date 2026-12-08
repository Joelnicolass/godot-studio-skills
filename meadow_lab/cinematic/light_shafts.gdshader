shader_type spatial;
// God rays on the screen, as games draw them (light scattering as a post-process): a glow round
// where the light is on the screen, let through only where the scene lies as far as the light or
// beyond (the sky and the fog between the trees, not the trunks, the branches or the doll), smeared
// from each pixel toward the light, so it streams out between whatever stands in front of it. Drawn
// over the whole screen by a quad (LightShafts), added to the picture.
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
// Where the light is, in the world (LightShafts writes it each frame).
uniform vec3 light_world = vec3(0.0, 5.0, -30.0);
uniform vec4 color : source_color = vec4(0.85, 0.9, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 10.0, 0.01) = 1.2;
// How big the glow round the light is, as a share of the screen's height.
uniform float glow_size : hint_range(0.01, 2.0, 0.01) = 0.4;
// How far each pixel looks toward the light (a share of the way): longer shafts.
uniform float reach : hint_range(0.1, 1.0, 0.01) = 0.85;
// How fast a shaft fades away from what lets it through (each of the 64 steps).
uniform float decay : hint_range(0.9, 1.0, 0.001) = 0.975;
// What lets the light through: what lies at least this share of the light's distance away.
uniform float open_from : hint_range(0.1, 1.5, 0.01) = 0.8;

const int SAMPLES = 64;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

float view_depth(vec2 uv, mat4 inv_projection) {
	float z = textureLod(depth_tex, uv, 0.0).r;
	vec4 view = inv_projection * vec4(uv * 2.0 - 1.0, z, 1.0);
	return -view.z / view.w;
}

void fragment() {
	vec4 light_view = VIEW_MATRIX * vec4(light_world, 1.0);
	vec4 clip = PROJECTION_MATRIX * light_view;
	float sum = 0.0;
	if (clip.w > 0.0) {
		vec2 light_uv = clip.xy / clip.w * 0.5 + 0.5;
		float light_depth = -light_view.z;
		float aspect = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
		vec2 step = (light_uv - SCREEN_UV) * reach / float(SAMPLES);
		vec2 uv = SCREEN_UV;
		float weight = 1.0;
		for (int i = 0; i < SAMPLES; i++) {
			uv += step;
			if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
				break;
			}
			float open = smoothstep(open_from * 0.9, open_from, view_depth(uv, INV_PROJECTION_MATRIX) / light_depth);
			vec2 off = (uv - light_uv) * vec2(aspect, 1.0);
			sum += open * exp(-dot(off, off) / (glow_size * glow_size)) * weight;
			weight *= decay;
		}
	}
	ALBEDO = color.rgb * intensity * sum / float(SAMPLES);
}
