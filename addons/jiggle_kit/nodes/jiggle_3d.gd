@tool
@icon("res://addons/jiggle_kit/icons/jiggle_3d.svg")
class_name Jiggle3D
extends Node3D

## Makes meshes soft: as they move they lag behind, wobble, sag and settle (a hat, an ear, a belly,
## a jelly, a plant, an antenna). In 3 steps:
## 1. Add a Jiggle3D above the meshes (or next to them, listed in `meshes`) and pick its
##    `held_side`, the side that stays put.
## 2. Give the meshes the jiggle shader: jiggle_standard.gdshader, or your own shader with
##    jiggle.gdshaderinc and jiggle_bend() first in vertex().
## 3. Run: it follows its parent on its own. push() for a hit, reset() after a teleport, and a
##    JiggleSphere3D in `colliders` keeps it out of a head or a body.
## Its particles span the meshes' box (the lattice, drawn in the editor: the held layer orange). Each
## Jiggle3D bends its own copy of each material (own_material() gives the same copy to the game).
## The meshes must move with this node. Wobble shakes it in the editor for a few seconds, nothing
## saved. Hidden, or still, it costs next to nothing; shown again, or moved into another parent, it
## starts from rest. Scaled to nothing, it waits until it has a size.

## The side of the meshes' box that stays put, in this node's axes (Godot's front is -Z).
enum HeldSide { BOTTOM, TOP, BACK, FRONT, LEFT, RIGHT }

## Seconds Wobble shakes it in the editor.
const PREVIEW_S := 4.0
## Smallest change of an offset (m, in the world) that writes the materials again.
const WRITE_EPSILON_M := 0.0005
## Meta on a material copy: the instance id of the mesh it belongs to.
const OWN_META := &"jiggle_kit_mesh"
## Meta on a material copy a Jiggle3D bends: that Jiggle3D's instance id (to warn when two do).
const BENT_BY_META := &"jiggle_kit_bent_by"
## Frame rate the slow-motion warning assumes.
const WARN_FPS := 60.0
## Below this, a basis has no size (scale 0.001 on every axis).
const MIN_DETERMINANT := 1e-9

const PARAM_MESH_TO_LATTICE := &"jiggle_mesh_to_lattice"
const PARAM_LATTICE_TO_MESH := &"jiggle_lattice_to_mesh"
const PARAM_MIN := &"jiggle_min"
const PARAM_SIZE := &"jiggle_size"
const PARAM_DIMS := &"jiggle_dims"
const PARAM_OFFSETS := &"jiggle_offsets"
const PARAM_SPHERES := &"jiggle_spheres"
const PARAM_SPHERE_COUNT := &"jiggle_sphere_count"

## How it moves (the kit's presets/ has a few). Changing it, or a number in it, shows at once.
@export var profile: JiggleProfile = JiggleProfile.new():
	set(value):
		if profile != null and profile.changed.is_connected(_on_profile_changed):
			profile.changed.disconnect(_on_profile_changed)
		profile = value
		if profile != null:
			profile.changed.connect(_on_profile_changed)
		_lattice.profile = value
		_on_profile_changed()
## The meshes that bend. Empty: every MeshInstance3D under this node (not those under another
## Jiggle3D).
@export var meshes: Array[MeshInstance3D] = []:
	set(value):
		meshes = value
		_changed_in_editor()
## The side of the meshes' box that stays put (a hat's band: BOTTOM; a hanging lamp: TOP).
@export var held_side := HeldSide.BOTTOM:
	set(value):
		held_side = value
		_changed_in_editor()
## Balls it never goes into (a head, a body): JiggleSphere3D nodes.
@export var colliders: Array[JiggleSphere3D] = []:
	set(value):
		colliders = value
		update_configuration_warnings()

@export_group("Lattice")
## Particles across the held side (x and z) and from the held side to the far side (y), 2 to 8
## each, 64 in all at most. More along a long part (an ear or a tail: 2, 4, 2); 3 each is plenty
## for a hat or a jelly.
@export var particles_per_axis := Vector3i(3, 3, 3):
	set(value):
		particles_per_axis = value
		_changed_in_editor()
## Room between the meshes' sides and the lattice's, in this node's own space (as modeled, before
## any scale); none at the held side or the far one.
@export_range(0.0, 0.5, 0.005, "or_greater", "suffix:m") var margin_m := 0.04:
	set(value):
		margin_m = value
		_changed_in_editor()
## Simulation steps a second at least (a stiff pull between neighbours takes more on its own). Part
## of the feel: change it and retune.
@export_range(30.0, 480.0, 1.0, "suffix:Hz") var step_hz := JiggleLattice.DEFAULT_STEP_HZ:
	set(value):
		step_hz = value
		_lattice.step_hz = value
		update_configuration_warnings()
## Most steps in one frame (past it, that frame is simulated shorter: slow motion, never unstable).
@export_range(1, 32, 1) var max_steps_per_frame := JiggleLattice.DEFAULT_MAX_STEPS:
	set(value):
		max_steps_per_frame = value
		_lattice.max_steps_per_frame = value
		update_configuration_warnings()

@export_group("Editor")
## Shakes it for a few seconds in the editor, as it would in the game; drag it meanwhile to see it
## follow. Nothing is saved.
@export_tool_button("Wobble", "Play") var wobble_button := _wobble_in_editor

## The particles and their springs (the math; plain data). Read its positions and offsets, or push
## it, from the game.
var lattice: JiggleLattice:
	get:
		return _lattice

var _lattice := JiggleLattice.new()
var _targets: Array[_Target] = []
var _grown: Array[_Grown] = []
var _written := PackedVector3Array()
var _spheres_written := PackedVector4Array()
var _built := false
var _waiting_for_size := false
var _previewing := false
var _preview_left_s := 0.0
# True while _targets are the editor preview's copies (drawn through the RenderingServer only).
var _preview_built := false


# One material this node bends, the mesh that draws it and how it draws it there.
class _Target:
	var mesh: MeshInstance3D
	var material: ShaderMaterial
	## -1: the mesh's material_override; else the surface.
	var surface := -1


# A mesh whose cull margin this node grew, by how much it was, and at what scale.
class _Grown:
	var mesh: MeshInstance3D
	var before := 0.0
	var scale := 1.0


func _init() -> void:
	# Connects the default profile as a set one is.
	profile = profile


func _ready() -> void:
	set_process(false)
	if Engine.is_editor_hint():
		child_entered_tree.connect(_on_child_changed)
		child_exiting_tree.connect(_on_child_changed)
		return
	rebuild()


func _enter_tree() -> void:
	# Back in a tree (a pool, another parent): start from rest where it is now.
	_lattice.reset()


func _exit_tree() -> void:
	if _previewing:
		_stop_preview()
	elif not Engine.is_editor_hint():
		_rest_meshes()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and not Engine.is_editor_hint():
		_release()


func _process(delta: float) -> void:
	if _previewing:
		_preview_left_s -= delta
		if _preview_left_s <= 0.0:
			_stop_preview()
			return
	if _waiting_for_size:
		if not _has_size():
			return
		rebuild()
		if not _built:
			return
	if not _drawn():
		_lattice.reset()
		return
	var to_world := lattice_to_world()
	if absf(to_world.basis.determinant()) < MIN_DETERMINANT:
		_lattice.reset()
		return
	_update_spheres(to_world)
	var was_sleeping := _lattice.is_sleeping()
	_lattice.step(delta, to_world)
	if was_sleeping and _lattice.is_sleeping():
		return
	_write_offsets(to_world)
	_follow_scale()


## Adds [param velocity_m_s] (world) to the particles: with no [param at], to all of them, more the
## farther from the held side; with [param at] (world), to those within [param reach_m] of it.
## A hit, a slap, a landing. Right after reset(), it waits for the next frame's first step.
func push(velocity_m_s: Vector3, at := Vector3.INF, reach_m := JiggleLattice.DEFAULT_REACH_M) -> void:
	_lattice.push(velocity_m_s, at, reach_m)


## Back to rest at once: every part in its place (after a teleport or a respawn).
func reset() -> void:
	_lattice.reset()


## Lays the lattice over the meshes again (after changing `meshes`, `held_side` or the lattice
## numbers in the game). A mesh no longer listed draws as modeled again. Starts from rest.
func rebuild() -> void:
	if Engine.is_editor_hint():
		return
	_release()
	_built = false
	_waiting_for_size = false
	if not is_inside_tree():
		return
	if not _has_size():
		_waiting_for_size = true
		set_process(true)
		return
	_built = _build(false)
	set_process(_built)


## The lattice space in the world this frame (with physics interpolation, the interpolated one): this
## node's, turned so its -Y is the held side.
func lattice_to_world() -> Transform3D:
	return get_global_transform_interpolated() * Transform3D(held_basis(held_side), Vector3.ZERO)


## The meshes that bend: `meshes`, or every MeshInstance3D under this node when it is empty (not
## those under another Jiggle3D).
func mesh_list() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if not meshes.is_empty():
		for mesh in meshes:
			if mesh != null and not out.has(mesh):
				out.append(mesh)
		return out
	_collect(self, out)
	return out


## The box the lattice spans over the meshes as they are now, in lattice space: their boxes merged,
## with `margin_m` on the sides. Empty when no mesh has a size or this node is not in a tree.
func rest_box() -> AABB:
	if not is_inside_tree():
		return AABB()
	var from_world := _rest_to_world().affine_inverse()
	var box := AABB()
	var first := true
	for mesh in mesh_list():
		if mesh.mesh == null or not mesh.is_inside_tree():
			continue
		var mesh_box := (from_world * mesh.global_transform) * mesh.get_aabb()
		box = mesh_box if first else box.merge(mesh_box)
		first = false
	if first:
		return AABB()
	box.position -= Vector3(margin_m, 0.0, margin_m)
	box.size += Vector3(margin_m, 0.0, margin_m) * 2.0
	return box


## The turn from lattice space to this node's: the lattice's -Y goes to [param side].
static func held_basis(side: HeldSide) -> Basis:
	match side:
		HeldSide.TOP:
			return Basis(Vector3.RIGHT, PI)
		HeldSide.BACK:
			return Basis(Vector3.RIGHT, -PI / 2.0)
		HeldSide.FRONT:
			return Basis(Vector3.RIGHT, PI / 2.0)
		HeldSide.LEFT:
			return Basis(Vector3.BACK, -PI / 2.0)
		HeldSide.RIGHT:
			return Basis(Vector3.BACK, PI / 2.0)
	return Basis.IDENTITY


## The copy of the material [param mesh] draws [param surface] with that only this mesh uses (made
## once: its material_override if it has one, else the surface's override, with its next_pass
## materials that use the jiggle shader), or null when that material is not a ShaderMaterial. A
## Jiggle3D bends this copy; paint the same one from the game.
static func own_material(mesh: MeshInstance3D, surface := 0) -> ShaderMaterial:
	if mesh.material_override != null:
		var override := mesh.material_override as ShaderMaterial
		if override == null:
			return null
		if _owns(override, mesh):
			return override
		var copy := _copy_for(override, mesh)
		mesh.material_override = copy
		return copy
	if mesh.mesh == null or surface < 0 or surface >= mesh.mesh.get_surface_count():
		return null
	var current := mesh.get_surface_override_material(surface) as ShaderMaterial
	if current != null and _owns(current, mesh):
		return current
	var source := current
	if source == null and mesh.get_surface_override_material(surface) == null:
		source = mesh.mesh.surface_get_material(surface) as ShaderMaterial
	if source == null:
		return null
	var copy := _copy_for(source, mesh)
	mesh.set_surface_override_material(surface, copy)
	return copy


## True when [param material] is a ShaderMaterial whose shader has the jiggle uniforms.
static func uses_jiggle(material: Material) -> bool:
	var shader_material := material as ShaderMaterial
	if shader_material == null or shader_material.shader == null:
		return false
	for uniform in shader_material.shader.get_shader_uniform_list():
		if uniform["name"] == String(PARAM_OFFSETS):
			return true
	# A renderer that doesn't list uniforms (headless): the source says.
	var code := shader_material.shader.code
	return code.contains("jiggle.gdshaderinc") or code.contains(String(PARAM_OFFSETS))


# The material `mesh` draws `surface` with now (its override, the surface's, or the mesh's own).
static func _drawn_material(mesh: MeshInstance3D, surface: int) -> Material:
	if mesh.material_override != null:
		return mesh.material_override
	var current := mesh.get_surface_override_material(surface)
	if current != null:
		return current
	if mesh.mesh == null or surface >= mesh.mesh.get_surface_count():
		return null
	return mesh.mesh.surface_get_material(surface)


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	var list := mesh_list()
	if list.is_empty():
		out.append("No mesh to bend: list them in 'meshes' or put MeshInstance3D nodes under this one.")
	for mesh in list:
		for surface in _surfaces(mesh):
			if not uses_jiggle(_drawn_material(mesh, maxi(surface, 0))):
				var hint := "Use jiggle_standard.gdshader or include jiggle.gdshaderinc."
				out.append(
					"%s (surface %d) has no jiggle shader: it won't bend. %s" % [mesh.name, maxi(surface, 0), hint]
				)
		if _skinned(mesh):
			var skinned := "%s is skinned: it bends in a pose the lattice does not know." % mesh.name
			out.append(skinned + " Make the soft part a mesh of its own on a BoneAttachment3D.")
		var other := _other_bender(mesh)
		if other != null:
			out.append("%s is bent by %s too: only one Jiggle3D should bend a mesh." % [mesh.name, other.name])
	if not JiggleLattice.dims_ok(particles_per_axis):
		out.append(
			(
				"'particles_per_axis' needs 2 to %d per axis and %d in all at most."
				% [JiggleLattice.MAX_PER_AXIS, JiggleLattice.MAX_PARTICLES]
			)
		)
	elif not list.is_empty() and is_inside_tree():
		var box := rest_box()
		if box.size.y <= 0.0:
			out.append("The meshes are flat from the held side to the far one: pick another 'held_side'.")
		elif box.size.x <= 0.0 or box.size.z <= 0.0:
			out.append("The meshes are flat across the held side: give the lattice some 'margin_m'.")
	if is_inside_tree() and not _scaled_evenly():
		out.append(
			"Scaled differently along its axes: the bend and the colliders stretch. Scale it the same on every axis."
		)
	if profile != null and JiggleLattice.dims_ok(particles_per_axis):
		var needed := JiggleLattice.stable_step_hz(profile, particles_per_axis)
		if needed > max_steps_per_frame * WARN_FPS:
			var slow := "shape_hz and shape_damping need %d steps a second: past %d a frame at %d fps it runs in slow motion."
			slow = slow % [ceili(needed), max_steps_per_frame, int(WARN_FPS)]
			out.append(slow + " Lower them or raise 'max_steps_per_frame'.")
	if colliders.has(null):
		out.append("'colliders' has an empty slot.")
	if colliders.size() > JiggleLattice.MAX_SPHERES:
		out.append("Only the first %d colliders count." % JiggleLattice.MAX_SPHERES)
	return out


## Lays the lattice and hands each material its place in it. [param preview]: editor copies drawn
## through the RenderingServer only, so nothing is saved.
func _build(preview: bool) -> bool:
	_targets.clear()
	_preview_built = preview
	_written = PackedVector3Array()
	_spheres_written = PackedVector4Array()
	var list := mesh_list()
	if list.is_empty():
		push_warning("Jiggle3D %s: no mesh to bend." % name)
		return false
	_lattice.profile = profile
	_lattice.step_hz = step_hz
	_lattice.max_steps_per_frame = max_steps_per_frame
	_lattice.set_spheres(PackedVector3Array(), PackedFloat32Array())
	var box := rest_box()
	if not _lattice.build(box, particles_per_axis):
		push_error("Jiggle3D %s: 'particles_per_axis' out of range or the meshes have no size." % name)
		return false
	var from_world := _rest_to_world().affine_inverse()
	for mesh in list:
		if not mesh.is_inside_tree():
			continue
		var bent := false
		for surface in _surfaces(mesh):
			var material := _material_for(mesh, surface, preview)
			if material == null:
				push_warning("Jiggle3D %s: %s has no jiggle shader; it won't bend." % [name, mesh.name])
				continue
			var to_lattice := from_world * mesh.global_transform
			for pass_material in _jiggle_passes(material):
				pass_material.set_shader_parameter(PARAM_MESH_TO_LATTICE, to_lattice)
				pass_material.set_shader_parameter(PARAM_LATTICE_TO_MESH, to_lattice.affine_inverse())
				pass_material.set_shader_parameter(PARAM_MIN, box.position)
				pass_material.set_shader_parameter(PARAM_SIZE, box.size)
				pass_material.set_shader_parameter(PARAM_DIMS, particles_per_axis)
				pass_material.set_shader_parameter(PARAM_SPHERE_COUNT, 0)
				var target := _Target.new()
				target.mesh = mesh
				target.material = pass_material
				target.surface = surface
				_targets.append(target)
				if not preview:
					_claim(pass_material, mesh)
			bent = true
		if bent and not preview:
			_grow_cull_margin(mesh)
	if _targets.is_empty():
		push_warning("Jiggle3D %s: no mesh has the jiggle shader; nothing to bend." % name)
		return false
	return true


# The material to bend on `mesh`'s `surface`: its own copy in the game, a preview copy in the
# editor; null when the material drawn there has no jiggle shader (then nothing is copied).
func _material_for(mesh: MeshInstance3D, surface: int, preview: bool) -> ShaderMaterial:
	var drawn := _drawn_material(mesh, maxi(surface, 0))
	if not uses_jiggle(drawn):
		return null
	if not preview:
		return own_material(mesh, maxi(surface, 0))
	var copy := _copy_chain(drawn as ShaderMaterial)
	if surface < 0:
		RenderingServer.instance_geometry_set_material_override(mesh.get_instance(), copy.get_rid())
	else:
		RenderingServer.instance_set_surface_override_material(mesh.get_instance(), surface, copy.get_rid())
	return copy


## The surfaces to bend: -1 alone when the mesh has a material_override, else each surface.
func _surfaces(mesh: MeshInstance3D) -> Array[int]:
	var out: Array[int] = []
	if mesh.material_override != null:
		out.append(-1)
		return out
	if mesh.mesh != null:
		out.assign(range(mesh.mesh.get_surface_count()))
	return out


# The lattice space in the world as it is now, not interpolated (what the meshes' places are
# measured in).
func _rest_to_world() -> Transform3D:
	return global_transform * Transform3D(held_basis(held_side), Vector3.ZERO)


# True when this node and every mesh have a size (a pop-in may start at scale 0).
func _has_size() -> bool:
	if absf(global_basis.determinant()) < MIN_DETERMINANT:
		return false
	for mesh in mesh_list():
		if mesh.is_inside_tree() and absf(mesh.global_basis.determinant()) < MIN_DETERMINANT:
			return false
	return true


# True when it is shown and at least one of its meshes is.
func _drawn() -> bool:
	if not is_visible_in_tree():
		return false
	for target in _targets:
		if is_instance_valid(target.mesh) and target.mesh.is_visible_in_tree():
			return true
	return false


func _update_spheres(to_world: Transform3D) -> void:
	if colliders.is_empty() and _spheres_written.is_empty():
		return
	var centers := PackedVector3Array()
	var radii := PackedFloat32Array()
	for sphere in colliders:
		if not is_instance_valid(sphere) or not sphere.is_inside_tree():
			continue
		centers.append(sphere.world_center())
		radii.append(sphere.world_radius())
		if centers.size() == JiggleLattice.MAX_SPHERES:
			break
	_lattice.set_spheres(centers, radii)
	# The same spheres in lattice space, for the shader's per-vertex check.
	var from_world := to_world.affine_inverse()
	var scale := maxf(JiggleSphere3D.mean_scale(to_world.basis), 0.0001)
	var local := PackedVector4Array()
	for s in centers.size():
		var center := from_world * centers[s]
		local.append(Vector4(center.x, center.y, center.z, radii[s] / scale))
	if not _spheres_differ(local, WRITE_EPSILON_M / scale):
		return
	_spheres_written = local
	var padded := local.duplicate()
	padded.resize(JiggleLattice.MAX_SPHERES)
	for target in _targets:
		target.material.set_shader_parameter(PARAM_SPHERES, padded)
		target.material.set_shader_parameter(PARAM_SPHERE_COUNT, local.size())


func _spheres_differ(local: PackedVector4Array, epsilon: float) -> bool:
	if local.size() != _spheres_written.size():
		return true
	for s in local.size():
		var diff := (local[s] - _spheres_written[s]).abs()
		if maxf(maxf(diff.x, diff.y), maxf(diff.z, diff.w)) > epsilon:
			return true
	return false


## Offsets to the materials, only when one changed by more than WRITE_EPSILON_M in the world.
func _write_offsets(to_world: Transform3D) -> void:
	if _targets.is_empty():
		return
	var offsets := _lattice.offsets()
	if _written.size() == offsets.size():
		var epsilon := WRITE_EPSILON_M / maxf(JiggleSphere3D.mean_scale(to_world.basis), 0.0001)
		var change := 0.0
		for i in offsets.size():
			var diff := (offsets[i] - _written[i]).abs()
			change = maxf(change, maxf(diff.x, maxf(diff.y, diff.z)))
		if change <= epsilon:
			return
	_written = offsets
	for target in _targets:
		target.material.set_shader_parameter(PARAM_OFFSETS, offsets)


# A mesh's cull margin grows by the farthest a part strays, so the camera does not cull a mesh whose
# bent part is still on screen.
func _grow_cull_margin(mesh: MeshInstance3D) -> void:
	for grown in _grown:
		if grown.mesh == mesh:
			return
	var grown := _Grown.new()
	grown.mesh = mesh
	grown.before = mesh.extra_cull_margin
	grown.scale = maxf(JiggleSphere3D.mean_scale(mesh.global_basis), 0.0001)
	mesh.extra_cull_margin = maxf(grown.before, _lattice.profile.max_offset_m / grown.scale)
	_grown.append(grown)


# The cull margin follows a mesh's scale (it is in the mesh's own units).
func _follow_scale() -> void:
	for grown in _grown:
		if not is_instance_valid(grown.mesh):
			continue
		var scale := JiggleSphere3D.mean_scale(grown.mesh.global_basis)
		if scale > 0.0001 and absf(scale / grown.scale - 1.0) > 0.25:
			grown.scale = scale
			grown.mesh.extra_cull_margin = maxf(grown.before, _lattice.profile.max_offset_m / scale)


# Marks the copy this node bends, and warns when another Jiggle3D bends it too.
func _claim(material: ShaderMaterial, mesh: MeshInstance3D) -> void:
	var by: int = material.get_meta(BENT_BY_META, 0)
	var other := instance_from_id(by) as Jiggle3D if by != 0 and by != get_instance_id() else null
	if other != null and other.is_inside_tree():
		push_warning(
			"Jiggle3D %s: %s is bent by %s too; only one Jiggle3D should bend a mesh." % [name, mesh.name, other.name]
		)
	material.set_meta(BENT_BY_META, get_instance_id())


# Each mesh draws as modeled (until the next frame writes again).
func _rest_meshes() -> void:
	for target in _targets:
		if is_instance_valid(target.material):
			target.material.set_shader_parameter(PARAM_OFFSETS, null)
			target.material.set_shader_parameter(PARAM_SPHERE_COUNT, 0)
	_written = PackedVector3Array()
	_spheres_written = PackedVector4Array()


# Lets go of every mesh: drawn as modeled, unmarked, its cull margin back.
func _release() -> void:
	_rest_meshes()
	for target in _targets:
		if is_instance_valid(target.material) and target.material.get_meta(BENT_BY_META, 0) == get_instance_id():
			target.material.remove_meta(BENT_BY_META)
	for grown in _grown:
		if is_instance_valid(grown.mesh):
			grown.mesh.extra_cull_margin = grown.before
	_targets.clear()
	_grown.clear()


func _wobble_in_editor() -> void:
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and not _previewing:
		if not _build(true):
			return
		_previewing = true
		set_process(true)
	if not _previewing and not _built:
		return
	_preview_left_s = PREVIEW_S
	if not _lattice.is_started():
		_lattice.step(1.0 / 60.0, lattice_to_world())
	var to_world := lattice_to_world()
	var height := (to_world.basis * Vector3(0.0, _lattice.box().size.y, 0.0)).length()
	_lattice.push(to_world.basis.x.normalized() * height * 6.0)


func _stop_preview() -> void:
	_previewing = false
	if _preview_built:
		# Back to what each mesh draws with: its own material properties, untouched.
		for target in _targets:
			if not is_instance_valid(target.mesh) or not target.mesh.is_inside_tree():
				continue
			var instance := target.mesh.get_instance()
			if target.surface < 0:
				var override := target.mesh.material_override
				RenderingServer.instance_geometry_set_material_override(
					instance, override.get_rid() if override != null else RID()
				)
			else:
				var own := target.mesh.get_surface_override_material(target.surface)
				RenderingServer.instance_set_surface_override_material(
					instance, target.surface, own.get_rid() if own != null else RID()
				)
		_targets.clear()
		_preview_built = false
		_lattice.reset()
	set_process(not Engine.is_editor_hint() and (_built or _waiting_for_size))


func _changed_in_editor() -> void:
	if not Engine.is_editor_hint():
		return
	if _previewing:
		_stop_preview()
	update_configuration_warnings()
	update_gizmos()


func _on_profile_changed() -> void:
	if Engine.is_editor_hint():
		update_configuration_warnings()


func _on_child_changed(_node: Node) -> void:
	_changed_in_editor.call_deferred()


func _scaled_evenly() -> bool:
	var scale := global_basis.get_scale().abs()
	var least := minf(scale.x, minf(scale.y, scale.z))
	return least <= 0.0 or maxf(scale.x, maxf(scale.y, scale.z)) / least < 1.01


# Another Jiggle3D in the same scene that bends `mesh` too, or null.
func _other_bender(mesh: MeshInstance3D) -> Jiggle3D:
	if not is_inside_tree():
		return null
	var root := get_tree().edited_scene_root if Engine.is_editor_hint() else get_tree().current_scene
	if root == null:
		return null
	for node in root.find_children("*", "Jiggle3D", true, false):
		if node != self and (node as Jiggle3D).mesh_list().has(mesh):
			return node as Jiggle3D
	return null


static func _skinned(mesh: MeshInstance3D) -> bool:
	if mesh.skin != null:
		return true
	var array_mesh := mesh.mesh as ArrayMesh
	if array_mesh == null:
		return false
	for surface in array_mesh.get_surface_count():
		if array_mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_BONES:
			return true
	return false


func _collect(node: Node, out: Array[MeshInstance3D]) -> void:
	for child in node.get_children():
		if child is Jiggle3D:
			continue
		if child is MeshInstance3D:
			out.append(child)
		_collect(child, out)


static func _owns(material: Material, mesh: MeshInstance3D) -> bool:
	return material.get_meta(OWN_META, 0) == mesh.get_instance_id()


static func _copy_for(source: ShaderMaterial, mesh: MeshInstance3D) -> ShaderMaterial:
	var copy := _copy_chain(source)
	copy.set_meta(OWN_META, mesh.get_instance_id())
	copy.remove_meta(BENT_BY_META)
	return copy


# A copy of `source`, with a copy of each next_pass material after it that uses the jiggle shader
# (up to the first that does not).
static func _copy_chain(source: ShaderMaterial) -> ShaderMaterial:
	var copy := source.duplicate() as ShaderMaterial
	var last: Material = copy
	while last.next_pass != null and uses_jiggle(last.next_pass):
		last.next_pass = last.next_pass.duplicate()
		last.next_pass.remove_meta(OWN_META)
		last = last.next_pass
	return copy


# `material` and the next_pass materials after it that use the jiggle shader.
static func _jiggle_passes(material: ShaderMaterial) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = [material]
	var next := material.next_pass as ShaderMaterial
	while next != null and uses_jiggle(next):
		out.append(next)
		next = next.next_pass as ShaderMaterial
	return out
