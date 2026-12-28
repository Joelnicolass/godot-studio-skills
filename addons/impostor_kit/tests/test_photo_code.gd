extends "res://addons/impostor_kit/tests/impostor_test.gd"

## The copy of a shader that is used for the photos.

const OWN := """shader_type spatial;
render_mode cull_disabled; // not unshaded
uniform vec3 color;
/* void fragment() { an old one } */
void vertex() { VERTEX.x += 0.0; }
void fragment() {
	if (UV.x > 0.5) {
		ALBEDO = color;
		return;
	}
	ALBEDO = vec3(1.0);
}
void light() { if (true) { DIFFUSE_LIGHT += vec3(1.0); } }
"""


func test_an_own_shader_becomes_a_photo() -> void:
	var code := ImpostorPhotoMaterial.photo_code(OWN)
	check(code.begins_with("#define IMPOSTOR_SHOT\n"), "a shader can tell that it is a photo")
	check(code.contains("render_mode unshaded, cull_disabled;"), "without light, and still seen from behind")
	check(not code.contains("DIFFUSE_LIGHT") and not code.contains("void light"), "its light() is gone")
	check(code.count("uint shot =") == 2, "it shows what it has before every return and at the end")
	check(not code.contains("an old one"), "what is commented does not count")
	check(code.contains("VERTEX.x += 0.0;"), "vertices still move")


func test_an_unshaded_shader_glows() -> void:
	var code := ImpostorPhotoMaterial.photo_code(OWN.replace("cull_disabled", "unshaded"))
	check(code.contains("vec3 shot_glow = ALBEDO;"), "what has no light has its own")


func test_a_shader_without_fragment_is_told_apart() -> void:
	check(ImpostorPhotoMaterial.photo_code("shader_type spatial;\nvoid vertex() {}") == "", "nothing to photograph")
	check(ImpostorPhotoMaterial.photo_code("") == "", "nor here")


func test_includes_are_written_in_place() -> void:
	var folder := "res://addons/impostor_kit/examples/minimal"
	var code := ImpostorPhotoMaterial.with_includes(
		FileAccess.get_file_as_string(folder + "/toy_leaves.gdshader"), folder
	)
	check(not code.contains("#include"), "no include is left")
	check(code.contains("bool is_impostor_pixel("), "what they had is there")
	var near := ImpostorPhotoMaterial.with_includes(
		'#include "impostor_fade.gdshaderinc"', "res://addons/impostor_kit/shaders"
	)
	check(near.contains("bool is_impostor_pixel("), "also from a path next to it")
