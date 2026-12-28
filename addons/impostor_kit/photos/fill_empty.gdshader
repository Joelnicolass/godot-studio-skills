shader_type canvas_item;
render_mode unshaded, blend_disabled;

// The last step of a sheet: undoes the multiplication by how solid it is, and gives to what is empty the closest value
// there is. Otherwise the edges would turn dark, and flat, when the photos get smaller.

uniform sampler2D sheet : filter_linear_mipmap, repeat_disable;
uniform sampler2D solid : filter_linear_mipmap, repeat_disable;
// Columns and rows of photos.
uniform vec2 grid = vec2(1.0);
// 0: any sheet. 1: color, that keeps in alpha what is solid. 2: shadow, only what is solid and the depth.
uniform int kind = 0;
// How many mipmaps of `solid` it takes to get to the size of `sheet`.
uniform float solid_blur = 0.0;

void fragment() {
	vec2 size = vec2(textureSize(sheet, 0));
	vec2 photo = size / grid;
	vec2 cell = floor(UV * grid);
	vec4 best;
	float last = floor(log2(min(photo.x, photo.y)));
	for (float blur = last; blur >= 0.0; blur -= 1.0) {
		vec2 margin = min(0.5 * exp2(blur) / photo, 0.5);
		vec2 at = (cell + clamp(UV * grid - cell, margin, 1.0 - margin)) / grid;
		float weight = textureLod(solid, at, blur + solid_blur).a;
		vec4 found = textureLod(sheet, at, blur) / max(weight, 0.0001);
		best = blur == last ? found : mix(best, found, clamp(weight * 4.0, 0.0, 1.0));
	}
	if (kind == 1) {
		best.rgb = mix(best.rgb * 12.92, 1.055 * pow(best.rgb, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, best.rgb));
		best.a = textureLod(solid, UV, 0.0).a;
	} else if (kind == 2) {
		best.rgb = vec3(textureLod(solid, UV, solid_blur).a);
	}
	if (kind != 1) {
		// Images lose the color of what is transparent, and in these alpha is something else.
		best.a = max(best.a, 1.0 / 255.0);
	}
	COLOR = clamp(best, 0.0, 1.0);
}
