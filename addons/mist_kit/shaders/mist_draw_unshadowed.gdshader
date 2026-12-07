// A MistField3D's mist with no shadows falling on it (MistField3D.receive_shadows off): none are
// looked up, so its light costs less. The code is in mist_draw.gdshaderinc.
shader_type spatial;
// The inside of the box, with no depth test: the march stops at the scene's depth itself.
render_mode blend_mix, depth_draw_never, depth_test_disabled, cull_front, specular_disabled, shadows_disabled;

#include "res://addons/mist_kit/shaders/mist_draw.gdshaderinc"
