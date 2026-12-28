extends "res://addons/impostor_kit/tests/impostor_test.gd"

## Which photos are mixed, and how much of each one. `_pick` is `impostor_pick()` of the shader written again, to try it
## without a window; with one, both are compared.

const TRIES := 64
const SHADER := """shader_type spatial;
render_mode unshaded;
uniform float from_height;
uniform int what = 0;
#include "res://addons/impostor_kit/shaders/impostor.gdshaderinc"
void fragment() {
	float side = (floor(UV.x * 64.0) + 0.5) / 64.0 * TAU;
	vec3 eye = vec3(sin(side) * cos(from_height), sin(from_height), cos(side) * cos(from_height)) * 9.0;
	ImpostorPick pick = impostor_pick(eye);
	ALBEDO = what == 0 ? pick.photos / 255.0 : pick.parts;
}
"""


func test_from_the_place_of_a_photo_there_is_only_that_one() -> void:
	var plan := _plan()
	for photo in plan.count():
		var pick := _pick(plan, plan.turn_of(photo).z)
		if absf(pick.get(photo, 0.0) - 1.0) > 0.01:
			check(false, "photo %d: %s" % [photo, pick])
	check(true, "all of them")


func test_the_mix_changes_little_by_little() -> void:
	var plan := _plan()
	var last := {}
	var most := 0.0
	var is_whole := true
	for i in 2000:
		var side := TAU * i / 1000.0
		var height := lerpf(plan.lowest - 0.1, plan.highest + 0.1, i / 2000.0)
		var pick := _pick(plan, Vector3(sin(side) * cos(height), sin(height), cos(side) * cos(height)))
		is_whole = (
			is_whole and absf(pick.values().reduce(func(a: float, b: float) -> float: return a + b) - 1.0) < 0.001
		)
		if i > 0:
			for photo: int in pick.merged(last):
				most = maxf(most, absf(pick.get(photo, 0.0) - last.get(photo, 0.0)))
		last = pick
	check(is_whole, "the parts add up to one")
	check(most < 0.12, "no photo comes or goes at once: %.2f in a step of a third of a degree" % most)


func test_the_shader_picks_the_same() -> void:
	if is_blind():
		return
	var plan := _plan()
	var view := SubViewport.new()
	# Its own scale: with the one of the project, the pixels it reads are not the ones it drew.
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = 1.0
	view.use_taa = false
	view.size = Vector2i(TRIES, 2)
	view.own_world_3d = true
	view.use_hdr_2d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 2.0
	eye.position.z = 1.0
	view.add_child(eye)
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	quad.mesh.size = Vector2(TRIES, 2.0)
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = SHADER
	material.set_shader_parameter(&"impostor_turns", Vector4(plan.sides, plan.heights, plan.lowest, plan.highest))
	quad.material_override = material
	view.add_child(quad)
	tree.root.add_child(view)
	var worst := 0.0
	for height: float in [-0.2, 0.3, 0.77]:
		material.set_shader_parameter(&"from_height", height)
		var seen: Array[Image] = []
		for what in 2:
			material.set_shader_parameter(&"what", what)
			for i in 4:
				await tree.process_frame
				RenderingServer.force_draw(false)
			seen.append(view.get_texture().get_image())
		for x in TRIES:
			var side := (x + 0.5) / TRIES * TAU
			var pick := _pick(plan, Vector3(sin(side) * cos(height), sin(height), cos(side) * cos(height)))
			var drawn := {}
			for i in 3:
				var photo := roundi(seen[0].get_pixel(x, 0)[i] * 255.0)
				drawn[photo] = drawn.get(photo, 0.0) + seen[1].get_pixel(x, 0)[i]
			for photo: int in pick:
				worst = maxf(worst, absf(pick[photo] - drawn.get(photo, 0.0)))
	check(worst < 0.02, "shader and test agree: %.3f apart" % worst)
	view.free()


func _plan() -> ImpostorStudio.Plan:
	var photos := ImpostorSet.new()
	photos.sides = 12
	photos.heights = 4
	return photos.plan_photos()


# Photo -> part of it.
func _pick(plan: ImpostorStudio.Plan, way: Vector3) -> Dictionary:
	var side := fposmod(atan2(way.x, way.z) / TAU, 1.0) * plan.sides
	var height := clampf((asin(way.y) - plan.lowest) / (plan.highest - plan.lowest), 0.0, 1.0) * (plan.heights - 1)
	var from := Vector2(floorf(side), minf(floorf(height), plan.heights - 2))
	var next := Vector2(side, height) - from
	var is_far := next.x + next.y > 1.0
	var corners := [Vector2.ONE if is_far else Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN]
	var parts := [1.0 - next.x - next.y, next.x, next.y]
	if is_far:
		parts = [next.x + next.y - 1.0, 1.0 - next.y, 1.0 - next.x]
	var sum := 0.0
	for i in 3:
		parts[i] = pow(maxf(parts[i] - 0.05, 0.0), 2.0)
		sum += parts[i]
	var pick := {}
	for i in 3:
		var at: Vector2 = from + corners[i]
		var photo := int(at.x) % plan.sides + mini(int(at.y), plan.heights - 1) * plan.sides
		pick[photo] = pick.get(photo, 0.0) + parts[i] / sum
	return pick
