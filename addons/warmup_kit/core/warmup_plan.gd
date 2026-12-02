class_name WarmupPlan
extends RefCounted

## What to warm, in order, and how far it got: scenes, loose materials, environments and nodes that start hidden,
## each one once. `scan(root)` finds them for you: the scenes, materials and environments your game's exports point
## to (a spawner's `@export var bullet: PackedScene`, an `EnemyType` .tres with its scene, an `Array[PackedScene]` of
## waves, the environments of a day cycle), followed into the scenes and resources they hold, and the nodes of `root`
## that draw but start hidden. It leaves out WarmupKit's own nodes (a Warmup, its screen) and a scene that has its
## own Warmup (another level).
## Plain data: it builds no node and draws nothing (WarmupGhost copies, Warmup draws).

## How deep `scan` follows a scene inside a scene, or a resource inside a resource.
const MAX_DEPTH := 6
## Scripts whose nodes `scan` skips, and whose scenes it does not warm: the kit's own.
const KIT_CLASSES: Array[StringName] = [&"Warmup", &"WarmupScreen"]

## The property names of each engine class, read once.
static var _native_names: Dictionary[StringName, Dictionary] = {}

## Every item, oldest first: a PackedScene, a Material, an Environment or a Node (one that starts hidden).
var _items: Array[Object] = []
var _keys: Dictionary[int, bool] = {}
var _taken := 0


## Adds a scene to warm (once: a second add is ignored).
func add_scene(scene: PackedScene) -> void:
	_add(scene)


## Adds a material to warm on its own (a material your code swaps in, a material_override set at run time).
func add_material(material: Material) -> void:
	if WarmupGhost.kind_of(material) != -1:
		_add(material)


## Adds an environment to show for a moment (a day cycle's, a cave's): its sky and its effects compile.
func add_environment(environment: Environment) -> void:
	_add(environment)


## Adds a node of the level that draws but starts hidden (or particles that do not emit yet).
func add_hidden(node: Node) -> void:
	_add(node)


## Finds what `root` and the nodes under it will show later, and adds it:
## - the scenes, materials and environments in your scripts' exported values (not the meshes and materials already
##   on screen), followed into the resources of your own types and into the scenes they name;
## - the nodes that draw but start hidden or do not emit yet.
## WarmupKit's own nodes are skipped, with what is under them.
func scan(root: Node) -> void:
	if root == null:
		return
	var seen: Dictionary[int, bool] = {}
	_scan_node(root, seen)


## How many items it has.
func size() -> int:
	return _items.size()


## How many `next` already gave.
func taken() -> int:
	return _taken


## 0 to 1: how much of it `next` already gave (1 when it is empty).
func progress() -> float:
	return 1.0 if _items.is_empty() else float(_taken) / float(_items.size())


## True when `next` gave everything.
func is_done() -> bool:
	return _taken >= _items.size()


## The next `count` items (fewer at the end, none when done). A hidden node freed meanwhile is skipped.
func next(count: int) -> Array[Object]:
	var out: Array[Object] = []
	while out.size() < count and _taken < _items.size():
		# A hidden node the level freed before its turn is skipped (it counts as given): a freed object pushed into a
		# typed array is an engine error, and on the web it can stop the load.
		var item: Variant = _items[_taken]
		_taken += 1
		if is_instance_valid(item):
			out.append(item)
	return out


## Starts giving from the first item again (the items stay).
func rewind() -> void:
	_taken = 0


## Forgets every item.
func clear() -> void:
	_items.clear()
	_keys.clear()
	_taken = 0


## Every item, oldest first (not a hidden node freed meanwhile).
func items() -> Array[Object]:
	var out: Array[Object] = []
	for item: Variant in _items:
		if is_instance_valid(item):
			out.append(item)
	return out


func _add(item: Object) -> void:
	if item == null or _keys.has(item.get_instance_id()):
		return
	_keys[item.get_instance_id()] = true
	_items.append(item)


func _scan_node(node: Node, seen: Dictionary[int, bool]) -> void:
	if _is_kit_script(node.get_script()):
		return
	if _starts_hidden(node):
		add_hidden(node)
	_follow_script_values(node, StringName(node.get_class()), seen, 0)
	for child in node.get_children():
		_scan_node(child, seen)


## Follows the saved values of `object` that its script adds (not its class's): the game's exports. Told apart by
## name, not by usage flags: in the editor a script that is not @tool is a placeholder whose values carry no flag.
func _follow_script_values(object: Object, type: StringName, seen: Dictionary[int, bool], depth: int) -> void:
	if object.get_script() == null:
		return
	for property in object.get_property_list():
		var usage: int = property["usage"]
		var property_name := StringName(property["name"])
		if usage & PROPERTY_USAGE_STORAGE == 0 or property_name == &"script" or _is_native(type, property_name):
			continue
		_follow(object.get(property_name), seen, depth)


## A value from an export: a scene, a material, a resource of the game's own type, or a list of them.
func _follow(value: Variant, seen: Dictionary[int, bool], depth: int) -> void:
	if depth >= MAX_DEPTH:
		return
	if value is Array:
		for each: Variant in value as Array:
			_follow(each, seen, depth)
		return
	if value is Dictionary:
		for each: Variant in (value as Dictionary).values():
			_follow(each, seen, depth)
		return
	if not value is Resource:
		return
	var resource := value as Resource
	if seen.has(resource.get_instance_id()):
		return
	seen[resource.get_instance_id()] = true
	if resource is PackedScene:
		if _is_kit_scene(resource as PackedScene):
			return
		add_scene(resource as PackedScene)
		_scan_scene(resource as PackedScene, seen, depth + 1)
	elif resource is Material:
		add_material(resource as Material)
	elif resource is Environment:
		add_environment(resource as Environment)
	elif resource.get_script() != null:
		_follow_script_values(resource, StringName(resource.get_class()), seen, depth + 1)


## The scenes and materials a scene's own nodes point to in values their class does not have (their script's).
func _scan_scene(scene: PackedScene, seen: Dictionary[int, bool], depth: int) -> void:
	var state := scene.get_state()
	if state == null:
		return
	for i in state.get_node_count():
		var type := state.get_node_type(i)
		for p in state.get_node_property_count(i):
			var property_name := state.get_node_property_name(i, p)
			if property_name == &"script":
				continue
			var value: Variant = state.get_node_property_value(i, p)
			if value is Material and _is_native(type, property_name):
				continue  # drawn by the scene's own ghost
			_follow(value, seen, depth)
		var instance := state.get_node_instance(i)
		if instance != null and not seen.has(instance.get_instance_id()) and not _is_kit_scene(instance):
			seen[instance.get_instance_id()] = true
			_scan_scene(instance, seen, depth + 1)


## True when `property_name` belongs to the class `type` itself (not to a script): a material there is drawn by the
## scene's ghost. Engine properties with a slash (`surface_material_override/0`) are the class's too.
static func _is_native(type: StringName, property_name: StringName) -> bool:
	if type.is_empty():
		return true  # a node of a scene placed above: the value is an override of what that scene draws
	if String(property_name).contains("/"):
		return true
	if not _native_names.has(type):
		var names: Dictionary[StringName, bool] = {}
		if ClassDB.class_exists(type):
			for property in ClassDB.class_get_property_list(type):
				names[StringName(property["name"])] = true
		_native_names[type] = names
	return _native_names[type].has(property_name)


## True for a scene of WarmupKit itself (a loading screen) or one with its own Warmup (another level).
static func _is_kit_scene(scene: PackedScene) -> bool:
	var state := scene.get_state()
	while state != null:
		for i in state.get_node_count():
			for p in state.get_node_property_count(i):
				if state.get_node_property_name(i, p) == &"script":
					if _is_kit_script(state.get_node_property_value(i, p)):
						return true
		state = state.get_base_scene_state()
	return false


static func _is_kit_script(script: Variant) -> bool:
	return script is Script and KIT_CLASSES.has((script as Script).get_global_name())


## A node that draws but is not drawn now: hidden, or particles that do not emit.
static func _starts_hidden(node: Node) -> bool:
	if not WarmupGhost.paints(StringName(node.get_class())):
		return false
	if node is GPUParticles3D and not (node as GPUParticles3D).emitting:
		return true
	if node is GPUParticles2D and not (node as GPUParticles2D).emitting:
		return true
	if node is CPUParticles3D and not (node as CPUParticles3D).emitting:
		return true
	if node is CPUParticles2D and not (node as CPUParticles2D).emitting:
		return true
	if node is Node3D:
		return not (node as Node3D).is_visible_in_tree()
	if node is CanvasItem:
		return not (node as CanvasItem).is_visible_in_tree()
	return false
