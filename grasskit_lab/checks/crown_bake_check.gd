extends SceneTree

## A baked crown in each renderer: a card that shows its front and one that shows its back, both with
## the normal of their clump, are lit the same by the two leaf shaders, on the side of the clump that
## has the light and on the other. Prints CROWN BAKE CHECK PASS.
##   godot --rendering-method mobile --path grasskit_lab --script res://checks/crown_bake_check.gd

var shaders := PackedStringArray(
	[
		"res://addons/grass_kit/wind/sway_leaves.gdshader",
		"res://addons/grass_kit/wind/sway_leaves_backlit.gdshader",
	]
)
var _fails := 0


func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	await check_shaders()
	print("CROWN BAKE CHECK PASS" if _fails == 0 else "CROWN BAKE CHECK FAIL: %d" % _fails)
	quit(0 if _fails == 0 else 1)


## Draws in a SubViewport, so the window can be anywhere, covered too.
func check_shaders() -> void:
	await process_frame
	GrassField3D.draw_anywhere = true
	var view := SubViewport.new()
	view.size = Vector2i(256, 128)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.0
	camera.position.z = 5.0
	view.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.basis = Basis.looking_at(Vector3(-1, -0.3, -0.4))
	view.add_child(sun)
	for shader in shaders:
		for baked in [true, false]:
			var got: Array[float] = []
			for normal: Vector3 in [Vector3(0.9, 0.3, -0.3), Vector3(-0.9, 0.3, 0.3)]:
				var cards: Array[MeshInstance3D] = []
				for back in 2:
					var card := _card(normal.normalized(), back == 1, load(shader), baked)
					card.position.x = -1.0 if back == 0 else 1.0
					view.add_child(card)
					cards.append(card)
				await process_frame
				for i in 3:
					RenderingServer.force_draw(false, 0.02)
				var shot := view.get_texture().get_image()
				got.append(shot.get_pixel(64, 64).get_luminance())
				got.append(shot.get_pixel(192, 64).get_luminance())
				for card in cards:
					card.free()
			var line := (
				"%s, crown_baked %s: lit side front %.3f back %.3f, other side %.3f %.3f"
				% ([shader.get_file(), baked] + got)
			)
			if baked:
				_check(absf(got[0] - got[1]) < 0.01 and absf(got[2] - got[3]) < 0.01 and got[0] > got[2] + 0.05, line)
			else:
				_check(absf(got[0] - got[1]) > 0.05, line + " (as Godot does it: not the same)")
	view.free()


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	_fails += 0 if ok else 1


func _card(normal: Vector3, back: bool, shader: Shader, baked: bool) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(
		[Vector3(-0.8, -0.8, 0), Vector3(-0.8, 0.8, 0), Vector3(0.8, 0.8, 0), Vector3(0.8, -0.8, 0)]
	)
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([normal, normal, normal, normal])
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2] if back else [0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"crown_baked", baked)
	material.set_shader_parameter(&"shade_variation", 0.0)
	material.set_shader_parameter(&"leaf_through", 0.0)
	material.set_shader_parameter(&"tint", Color(0.6, 0.6, 0.6))
	var card := MeshInstance3D.new()
	card.mesh = mesh
	card.material_override = material
	return card
