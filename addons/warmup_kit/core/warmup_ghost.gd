class_name WarmupGhost
extends RefCounted

## A copy of what a scene, a material or a node draws, without its code: the nodes that draw (meshes, sprites,
## particles, lights, labels, decals, controls) with the values saved in the scene, under plain nodes that keep the
## layout. Only the classes listed here are copied; anything else (a script, physics, sound, video, a timer, a
## camera, an animation player, a ray) becomes a plain node, so building a ghost never runs the game: it only draws,
## and drawing it once is what compiles its shaders. It is built from what the scene saved, without instancing it.
## Not: where a ghost goes or for how long (Warmup), what to copy (WarmupPlan).

## How deep scenes inside scenes are followed.
const MAX_DEPTH := 8
## The mesh a loose 3D material is drawn on.
const MATERIAL_MESH_RADIUS_M := 0.25
## The rectangle a loose 2D material is drawn on, in pixels.
const MATERIAL_RECT_PX := 64.0
## Particles a ghost emits: the shader is the same for 1 or 10000, and fewer cost less.
const GHOST_PARTICLES := 4

## 3D classes copied as they are (and the ones that inherit them).
const COPIED_3D: Array[StringName] = [&"GeometryInstance3D", &"Light3D", &"Decal", &"FogVolume", &"Skeleton3D"]
## 2D classes copied as they are (and the ones that inherit them). Node2D itself only lays out.
const COPIED_2D: Array[StringName] = [
	&"Sprite2D",
	&"AnimatedSprite2D",
	&"GPUParticles2D",
	&"CPUParticles2D",
	&"Polygon2D",
	&"Line2D",
	&"MeshInstance2D",
	&"MultiMeshInstance2D",
	&"Light2D",
	&"LightOccluder2D",
	&"CanvasGroup",
	&"BackBufferCopy",
	&"Control",
]
## Classes under those that are left out all the same: they collide, simulate or play something.
const LEFT_OUT: Array[StringName] = [&"CSGShape3D", &"SoftBody3D", &"VideoStreamPlayer"]
## Copied classes that draw nothing themselves: they only hold or lay out what draws.
const LAYOUT_ONLY: Array[StringName] = [
	&"Node2D",
	&"Control",
	&"Skeleton3D",
	&"Container",
	&"BoxContainer",
	&"HBoxContainer",
	&"VBoxContainer",
	&"GridContainer",
	&"CenterContainer",
	&"MarginContainer",
	&"AspectRatioContainer",
	&"FlowContainer",
	&"HFlowContainer",
	&"VFlowContainer",
]
## What a plain stand-in keeps, so the nodes that draw under it stay where they were.
const LAYOUT: Array[StringName] = [
	&"transform",
	&"position",
	&"rotation",
	&"rotation_degrees",
	&"quaternion",
	&"basis",
	&"scale",
	&"skew",
	&"rotation_edit_mode",
	&"rotation_order",
	&"top_level",
]


## True when a node of class `type` is copied as it is (with its saved values); false when it becomes a plain node.
static func copies(type: StringName) -> bool:
	if not ClassDB.class_exists(type) or not ClassDB.can_instantiate(type):
		return false
	for out in LEFT_OUT:
		if _is_a(type, out):
			return false
	if type == &"Node2D":
		return true
	for kind in COPIED_3D:
		if _is_a(type, kind):
			return true
	for kind in COPIED_2D:
		if _is_a(type, kind):
			return true
	return false


## True when a node of class `type` draws something itself (not only holds or lays out what draws).
static func paints(type: StringName) -> bool:
	return copies(type) and not LAYOUT_ONLY.has(type)


## A ghost of `scene`, or null when it draws nothing. Scenes inside it are followed `MAX_DEPTH` deep.
static func of_scene(scene: PackedScene) -> Node:
	if scene == null:
		return null
	var ghost := _build(scene, 0)
	if ghost != null and not _has_drawing(ghost):
		ghost.free()
		return null
	return ghost


## A ghost of one node as it is now (one that starts hidden, particles that do not emit yet), without its children.
## Null when it is not a node that paints. A skinned mesh comes without its skeleton (it is not under the copy).
static func of_node(node: Node) -> Node:
	if node == null or not paints(StringName(node.get_class())):
		return null
	var ghost := ClassDB.instantiate(node.get_class()) as Node
	for property in node.get_property_list():
		var usage: int = property["usage"]
		var property_name: StringName = property["name"]
		if usage & PROPERTY_USAGE_STORAGE == 0 or property_name == &"script" or property_name == &"owner":
			continue
		var value: Variant = node.get(property_name)
		if _copyable(value):
			ghost.set(property_name, value)
	if ghost is MeshInstance3D:
		(ghost as MeshInstance3D).skeleton = NodePath()
	if not node.name.is_empty():
		ghost.name = node.name
	_draw_now(ghost)
	return ghost


## A ghost that draws `material` alone: a sphere for a 3D one, a rectangle for a 2D one, particles for a particle
## process material. Null for a sky or fog material (an Environment draws those: Warmup.environments).
static func of_material(material: Material) -> Node:
	match kind_of(material):
		Shader.MODE_SPATIAL:
			var mesh := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = MATERIAL_MESH_RADIUS_M
			sphere.height = MATERIAL_MESH_RADIUS_M * 2.0
			mesh.mesh = sphere
			mesh.material_override = material
			return mesh
		Shader.MODE_CANVAS_ITEM:
			var rect := ColorRect.new()
			rect.size = Vector2.ONE * MATERIAL_RECT_PX
			rect.material = material
			_draw_now(rect)
			return rect
		Shader.MODE_PARTICLES:
			var particles := GPUParticles3D.new()
			particles.process_material = material
			var quad := QuadMesh.new()
			quad.size = Vector2.ONE * MATERIAL_MESH_RADIUS_M
			particles.draw_pass_1 = quad
			_draw_now(particles)
			return particles
	return null


## What draws `material`: Shader.MODE_SPATIAL, MODE_CANVAS_ITEM or MODE_PARTICLES, or -1 (a sky, fog, nothing).
static func kind_of(material: Material) -> int:
	if material is BaseMaterial3D:
		return Shader.MODE_SPATIAL
	if material is CanvasItemMaterial:
		return Shader.MODE_CANVAS_ITEM
	if material is ParticleProcessMaterial:
		return Shader.MODE_PARTICLES
	var shader_material := material as ShaderMaterial
	if shader_material != null and shader_material.shader != null:
		var mode := shader_material.shader.get_mode()
		if mode in [Shader.MODE_SPATIAL, Shader.MODE_CANVAS_ITEM, Shader.MODE_PARTICLES]:
			return mode
	return -1


## True when the ghost is 2D (it goes on a canvas); false when it is 3D (in front of the camera).
static func is_2d(ghost: Node) -> bool:
	return ghost is CanvasItem


static func _build(scene: PackedScene, depth: int) -> Node:
	var state := scene.get_state()
	if state == null or state.get_node_count() == 0:
		return null
	var is_3d := _is_3d(state, 0)
	var root: Node = null
	for i in state.get_node_count():
		var node: Node = null
		var parent: Node = null
		if i > 0:
			if root == null:
				return null
			parent = root.get_node_or_null(state.get_node_path(i, true))
			if parent == null:
				continue  # under a node that was left out
		var instance := state.get_node_instance(i)
		var type := state.get_node_type(i)
		if state.is_node_instance_placeholder(i):
			node = _stand_in(&"Node", is_3d)
		elif instance != null:
			node = _build(instance, depth + 1) if depth < MAX_DEPTH else null
			if node == null:
				node = _stand_in(&"Node", is_3d)
		elif not type.is_empty():
			node = ClassDB.instantiate(type) as Node if copies(type) else _stand_in(type, is_3d)
		else:
			# A node of a scene placed above (or of the base of an inherited scene), saved here for what changed.
			var existing := root.get_node_or_null(state.get_node_path(i)) if root != null else null
			if existing != null:
				_apply(existing, state, i)
			continue
		if node == null:
			continue
		if not state.get_node_name(i).is_empty():
			node.name = state.get_node_name(i)
		_apply(node, state, i)
		if parent == null:
			root = node
		else:
			parent.add_child(node)
	return root


## Copies the saved values of node `index` onto `node`: all of them when it is copied, only its layout when it
## stands in.
static func _apply(node: Node, state: SceneState, index: int) -> void:
	var copies_all := copies(StringName(node.get_class()))
	for p in state.get_node_property_count(index):
		var property_name := state.get_node_property_name(index, p)
		if property_name == &"script":
			continue
		if not copies_all and not LAYOUT.has(property_name):
			continue
		var value: Variant = state.get_node_property_value(index, p)
		if _copyable(value):
			node.set(property_name, value)
	if copies_all:
		_draw_now(node)


## False for a value that points at a node the copy does not have (a ViewportTexture's viewport stands in).
static func _copyable(value: Variant) -> bool:
	return not value is ViewportTexture


## Shown at full alpha, taking no input, emitting if it is particles: what starts hidden or faded in draws.
static func _draw_now(node: Node) -> void:
	if node is Node3D:
		(node as Node3D).visible = true
	if node is GeometryInstance3D:
		var geometry := node as GeometryInstance3D
		geometry.transparency = 0.0
		geometry.visibility_range_begin = 0.0
		geometry.visibility_range_end = 0.0
	if node is CanvasItem:
		var item := node as CanvasItem
		item.visible = true
		item.modulate.a = 1.0
		item.self_modulate.a = 1.0
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		(node as Control).focus_mode = Control.FOCUS_NONE
	if node is GPUParticles3D:
		var particles := node as GPUParticles3D
		particles.amount = mini(particles.amount, GHOST_PARTICLES)
		_emit(node)
	elif node is GPUParticles2D:
		var particles_2d := node as GPUParticles2D
		particles_2d.amount = mini(particles_2d.amount, GHOST_PARTICLES)
		_emit(node)
	elif node is CPUParticles3D or node is CPUParticles2D:
		_emit(node)


## Particles emitting: now when the copy is in the tree, else as it enters it (a CPUParticles3D turned on
## outside the tree asks for its global transform and Godot prints an error each time).
static func _emit(node: Node) -> void:
	if node.is_inside_tree():
		node.set(&"emitting", true)
		return
	var turn_on := Callable(node, &"set").bind(&"emitting", true)
	if not node.tree_entered.is_connected(turn_on):
		node.tree_entered.connect(turn_on, CONNECT_ONE_SHOT)


## A node with no code that only keeps the layout: a Node3D in a 3D scene, a Node2D in a 2D one.
static func _stand_in(type: StringName, is_3d: bool) -> Node:
	if _is_a(type, &"Node3D"):
		return Node3D.new()
	if _is_a(type, &"Node2D"):
		return Node2D.new()
	if _is_a(type, &"Control"):
		var control := Control.new()
		_draw_now(control)
		return control
	return Node3D.new() if is_3d else Node2D.new()


## True when the scene (with the scenes it places and the one it inherits) has a 3D node.
static func _is_3d(state: SceneState, depth: int) -> bool:
	if state == null or depth > MAX_DEPTH:
		return false
	for i in state.get_node_count():
		var type := state.get_node_type(i)
		if not type.is_empty() and _is_a(type, &"Node3D"):
			return true
		var instance := state.get_node_instance(i)
		if instance != null and _is_3d(instance.get_state(), depth + 1):
			return true
	return _is_3d(state.get_base_scene_state(), depth + 1)


static func _is_a(type: StringName, kind: StringName) -> bool:
	return type == kind or ClassDB.is_parent_class(type, kind)


static func _has_drawing(node: Node) -> bool:
	if paints(StringName(node.get_class())):
		return true
	for child in node.get_children():
		if _has_drawing(child):
			return true
	return false
