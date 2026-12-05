extends RefCounted

## Base of every JiggleKit test file: `check(cond, what)` records one result. The runner calls each `test_*` method.
## The builders make what a game has: a box mesh with the jiggle shader, under a Jiggle3D, in the tree.

const STANDARD := preload("res://addons/jiggle_kit/shaders/jiggle_standard.gdshader")

var fails: int = 0
var passes: int = 0
var tree: SceneTree


func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("  FAIL %s" % what)


## A ShaderMaterial with the kit's ready shader.
func jiggle_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = STANDARD
	return material


## A box mesh of `size` with `material` on its surface, named `mesh_name`.
func box_mesh(size: Vector3, material: Material, mesh_name := "Box") -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = mesh_name
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	mesh.mesh = box
	return mesh


## A Jiggle3D with a 0.4 x 0.3 x 0.4 m box (`material` on its surface, the ready shader when null) under it, the box's
## bottom at the node; in the tree under a fresh Node3D (the jiggle's parent), its `_ready` run. `setup(jiggle)` runs
## before it enters the tree.
func jiggle_in_tree(material: Material = null, setup := Callable()) -> Jiggle3D:
	var root := Node3D.new()
	root.name = "Holder"
	var jiggle := Jiggle3D.new()
	jiggle.name = "Jiggle3D"
	var mesh := box_mesh(Vector3(0.4, 0.3, 0.4), material if material != null else jiggle_material())
	mesh.position = Vector3(0.0, 0.15, 0.0)
	jiggle.add_child(mesh)
	root.add_child(jiggle)
	if setup.is_valid():
		setup.call(jiggle)
	tree.root.add_child(root)
	return jiggle


## The jiggle's first mesh.
func mesh_of(jiggle: Jiggle3D) -> MeshInstance3D:
	return jiggle.mesh_list()[0]


## The largest of the offsets written to `material` (0 when none were written).
func written_offset(material: ShaderMaterial) -> float:
	var offsets: Variant = material.get_shader_parameter(&"jiggle_offsets")
	var largest := 0.0
	if offsets is PackedVector3Array:
		for offset in offsets as PackedVector3Array:
			largest = maxf(largest, offset.length())
	return largest


## A profile with no gravity: at rest, every offset is zero.
func calm_profile() -> JiggleProfile:
	var profile := JiggleProfile.new()
	profile.gravity_m_s2 = 0.0
	return profile


## The copy of its material `mesh` draws its first surface with.
func copy_of(mesh: MeshInstance3D) -> ShaderMaterial:
	return mesh.get_surface_override_material(0) as ShaderMaterial


## Moves the jiggle's holder `step_m` along x each frame, `count` frames.
func moving(jiggle: Jiggle3D, step_m: float, count: int) -> void:
	var holder := jiggle.get_parent() as Node3D
	for i in count:
		holder.position.x += step_m
		await tree.process_frame


## Frees the node's top holder (what jiggle_in_tree() added).
func drop(jiggle: Jiggle3D) -> void:
	var holder := jiggle.get_parent()
	holder.get_parent().remove_child(holder)
	holder.free()


func frames(count: int) -> void:
	for i in count:
		await tree.process_frame
