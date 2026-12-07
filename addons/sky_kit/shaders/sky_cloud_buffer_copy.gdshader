// A SkyCloudBuffer's history: a copy of its buffer, which the buffer reads the next frame.
shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source : filter_nearest, repeat_disable;

void fragment() {
	COLOR = texture(source, UV);
}
