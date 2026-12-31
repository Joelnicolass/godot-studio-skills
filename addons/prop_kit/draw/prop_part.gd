extends RefCounted

## One mesh of a model, and how far it is drawn: what PropTree3D and PropField3D share. The name of a mesh is its level
## (see PropTreeLevels).

# Between which levels each mesh is drawn, as the models have it written for the shaders: 0 is right here, 1 is `near_m`
# and 2 is `far_m`. Any other mesh is there from 0 to 2.
const _SPANS: Dictionary[String, Vector2i] = {"Near": Vector2i(0, 1), "Middle": Vector2i(1, 2), "Far": Vector2i(2, 3)}

# The parts of each prop, by its scenes: thousands of props open theirs once.
static var _known: Dictionary[Array, Array] = {}

var mesh: Mesh
## Draws over the materials of the mesh, if there is one.
var material: Material
## Where the mesh is in its model.
var place: Transform3D
var layers: int

var _span: Vector2i
var _is_shadow: bool
var _casts: GeometryInstance3D.ShadowCastingSetting
# What its scene says of it, for when nobody gives any levels.
var _own_levels: PropTreeLevels
var _own_reach: Vector2


## The parts of a scene. A PropTree3D has the ones of its models.
static func of(scene: PackedScene) -> Array:
	return of_all([scene])


## The parts of a prop made of several scenes, like a tree and what climbs it. With a `Shadow` in any of them, that one
## is the shadow of the whole prop.
static func of_all(scenes: Array[PackedScene]) -> Array:
	if scenes not in _known:
		var found := []
		for scene in scenes:
			found.append_array(_read(scene))
		if found.any(func(part: Variant) -> bool: return part._is_shadow):
			for part: Variant in found:
				if not part._is_shadow:
					part._casts = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_known[scenes] = found
	return _known[scenes]


static func _read(scene: PackedScene) -> Array:
	var found := []
	var open := scene.instantiate()
	if open.has_method(&"models"):
		# With none, a PropTree3D uses the plain ones.
		var own_levels: PropTreeLevels = open.levels if open.levels else PropTreeLevels.new()
		for model: PackedScene in open.models():
			for part: Variant in _read(model):
				part._own_levels = own_levels
				found.append(part)
	else:
		var meshes := open.find_children("*", "MeshInstance3D", true, false)
		if open is MeshInstance3D:
			meshes.append(open)
		for each: MeshInstance3D in meshes:
			if each.mesh:
				found.append(new(each, open))
	open.free()
	return found


## Where `node` is in the scene that starts at `top`.
static func place_in(top: Node, node: Node) -> Transform3D:
	var there := Transform3D.IDENTITY
	while node is Node3D and node != top:
		there = (node as Node3D).transform * there
		node = node.get_parent()
	return there


func _init(from: MeshInstance3D, top: Node) -> void:
	mesh = from.mesh
	material = from.material_override
	layers = from.layers
	place = place_in(top, from)
	_span = _SPANS.get(String(from.name), Vector2i(0, 2))
	_is_shadow = from.name == "Shadow"
	_casts = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if _is_shadow else from.cast_shadow
	_own_reach = Vector2(from.visibility_range_begin, from.visibility_range_end)


## Whether it casts a shadow: with no reach for the shadows, nothing does.
func casts_with(levels: PropTreeLevels) -> GeometryInstance3D.ShadowCastingSetting:
	levels = levels if levels else _own_levels
	if levels and levels.shadow_m <= 0.0 and not _is_shadow:
		return GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return _casts


## From how far to how far it is drawn, measured to the foot of the prop. It never ends if `y` is 0.
func reach(levels: PropTreeLevels) -> Vector2:
	levels = levels if levels else _own_levels
	if not levels:
		return _own_reach
	if _is_shadow:
		return Vector2(0.0, maxf(levels.shadow_m, 0.01))
	var limits: Array[float] = [0.0, levels.near_m, levels.end_m()]
	var from := limits[_span.x] - levels.melt_m * 0.5 if _span.x > 0 else 0.0
	var ends := _span.y == 1 or (_span.y == 2 and levels.far_m > 0.0)
	return Vector2(maxf(from, 0.0), limits[_span.y] + levels.melt_m * 0.5 if ends else 0.0)


## The box that the engine takes it for. The engine measures the distance to the middle of the box, and the shaders to
## the foot: with the foot in the middle, both leave a level at the same step, and nothing is drawn after it has melted.
## An empty one is the box of the mesh, for what does not follow any levels.
func box(levels: PropTreeLevels) -> AABB:
	if _is_shadow or not (levels or _own_levels):
		return AABB()
	var own := mesh.get_aabb()
	var foot := place.affine_inverse() * Vector3.ZERO
	return own.merge(AABB(foot * 2.0 - own.end, own.size))


## Tells the levels to its materials, which melt one mesh into the next one.
func tell(levels: PropTreeLevels) -> void:
	levels = levels if levels else _own_levels
	if not levels:
		return
	for each in materials():
		if each is ShaderMaterial:
			each.set_shader_parameter(&"levels_m", Vector2(levels.near_m, levels.end_m()))
			each.set_shader_parameter(&"overlap_m", levels.melt_m)


func materials() -> Array[Material]:
	var found: Array[Material] = []
	if material:
		found.append(material)
		return found
	for i in mesh.get_surface_count():
		var each := mesh.surface_get_material(i)
		if each:
			found.append(each)
	return found
