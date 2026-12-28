shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Puts one photo in its place of the sheet, several times smaller. Everything is multiplied by how solid it is, which is
// what an average needs.

uniform sampler2D color : filter_nearest;
uniform sampler2D normal : filter_nearest;
uniform sampler2D matter : filter_nearest;
uniform sampler2D depth : filter_nearest;
// 0: color and what is solid. 1: normal and depth. 2: occlusion, roughness, metallic and emission.
uniform int sheet = 0;
// The size of its place, and how many times per side each pixel of it looks at the photo.
uniform vec2 photo_px;
uniform int many = 4;

// Whether it can be added. One pixel that is not a number would spread over the whole sheet.
bool is_number(vec4 value) {
	return !any(equal(floatBitsToUint(value) & uvec4(0x7f800000u), uvec4(0x7f800000u)));
}

void fragment() {
	vec2 step_px = vec2(textureSize(color, 0)) / photo_px / float(many);
	vec2 from = floor(UV * photo_px) * float(many) + 0.5;
	vec4 sum = vec4(0.0);
	for (int y = 0; y < many; y++) {
		for (int x = 0; x < many; x++) {
			ivec2 at = ivec2((from + vec2(float(x), float(y))) * step_px);
			vec4 seen = texelFetch(color, at, 0);
			vec4 deep = texelFetch(depth, at, 0);
			vec4 one = vec4(seen.rgb, 1.0);
			if (sheet == 1) {
				one = vec4(texelFetch(normal, at, 0).rgb, deep.r);
			} else if (sheet == 2) {
				one = vec4(texelFetch(matter, at, 0).rgb, deep.g);
			}
			if (seen.a >= 0.5) {
				sum += is_number(one) ? one : vec4(0.0, 0.0, 0.0, 1.0);
			}
		}
	}
	COLOR = sum / float(many * many);
}
