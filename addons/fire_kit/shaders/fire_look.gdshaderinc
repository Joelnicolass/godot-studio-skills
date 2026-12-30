// What a fire looks like: the heat of the fluid, with its fine detail and its colours, over the ember of what burns.

#include "res://addons/fire_kit/shaders/fire_shape.gdshaderinc"

// Cold until the first step is drawn.
uniform sampler2D fire : hint_default_black, filter_linear, repeat_disable;
// The colours, from the coolest to the hottest; the alpha is how much they hide what is behind.
uniform sampler2D colors : source_color, filter_linear, repeat_disable;
uniform float energy = 1.4;
uniform float frays = 1.0;
uniform float bands = 0.0;
uniform float halo = 0.1;
uniform vec3 halo_color : source_color = vec3(1.0, 0.35, 0.08);
uniform float ember = 0.0;
uniform float ember_width = 0.25;
uniform float strength = 1.0;
// How much the flames hide the image or the bodies they come from.
uniform float covers = 0.5;

float heat_at(vec2 at) {
	return textureLod(fire, clamp(at, vec2(0.004), vec2(0.996)), 0.0).r * FIRE_HOTTEST;
}

vec2 breeze(vec2 at) {
	return vec2(textureLod(noise, at, 0.0).r, textureLod(noise, at + vec2(0.43, 0.0), 0.0).r) - 0.5;
}

vec4 color_of(float heat) {
	vec4 color = textureLod(colors, vec2(clamp(heat / 1.2, 0.002, 0.998), 0.5), 0.0);
	// Out where there is no heat, whatever the first colour is.
	float there = smoothstep(0.0, 0.05, heat);
	return vec4(color.rgb * energy * there, color.a * there);
}

// The light a fire gives at `uv` of its window (rgb) and how much it hides what is behind (a).
vec4 fire_look(vec2 uv) {
	vec2 at = place_at(uv);
	vec2 slow = breeze(vec2(at.x * 0.4, at.y * 0.26 + time * 0.5));
	vec2 fast = breeze(vec2(at.x * 1.04, at.y * 0.65 + time * 1.3));
	float heat = heat_at(uv + (slow * vec2(0.09, 0.08) + fast * vec2(0.04, 0.04)) * frays / window.zw);
	heat = max(heat * (1.0 + fast.x * 0.6 * frays), 0.0);
	float inside = shape >= IMAGE ? image_at(at) : 0.0;
	heat *= mix(1.0 - smoothstep(0.2, 0.7, inside), 1.0, covers);
	if (bands > 0.5) {
		float steps = heat * bands / 1.2;
		float soft = clamp(fwidth(steps), 0.001, 1.0);
		heat = (floor(steps) + smoothstep(1.0 - soft, 1.0, fract(steps))) * 1.2 / bands;
	}
	vec4 flames = color_of(heat);
	if (halo > 0.0) {
		float around = 0.0;
		for (int i = 0; i < 8; i++) {
			float turn = float(i) * 0.7854 + 0.4;
			around += heat_at(uv + vec2(cos(turn), sin(turn)) * (i % 2 == 0 ? 0.2 : 0.42) / window.zw);
		}
		around /= 8.0;
		flames.rgb += halo_color * around * around * halo;
	}
	if (ember > 0.0 && shape != BODIES && strength > 0.0) {
		float order = order_at(at);
		float on = caught(order) * unbroken(order, gaps.y);
		float tipped = tip_at(order);
		float pixel = max(fwidth(at.x) + fwidth(at.y), 0.0001) * 0.5;
		float there;
		if (shape == IMAGE) {
			float edge = max(fwidth(inside), 0.02);
			there = smoothstep(0.5 - edge, 0.5 + edge, inside);
		} else {
			float bites = air(at / max(thickness, 0.01) * 0.3 + vec2(0.0, time * 0.11));
			float strays = (air(at / max(thickness, 0.01) * 0.11 + vec2(0.0, time * 0.13)) - 0.5) * uneven * thickness;
			// Never thinner than a pixel and a half: it would break into dots.
			float wide = max(thickness * ember_width * mix(0.4, 1.5, bites) * (1.0 + tipped), pixel * 1.5) * 0.5;
			there = 1.0 - smoothstep(wide - pixel, wide + pixel, off_line(at) + strays);
		}
		float veins = air(at * 0.9 + vec2(0.0, time * 0.06));
		float glow = mix(0.6, 1.1, tipped) * (0.7 + 0.6 * smoothstep(0.2, 0.8, veins));
		vec4 color = textureLod(colors, vec2(clamp(glow, 0.002, 0.998), 0.5), 0.0);
		there *= on * min(strength, 1.0);
		flames += vec4(color.rgb * ember * there, there) * (1.0 - flames.a);
	}
	return flames;
}
