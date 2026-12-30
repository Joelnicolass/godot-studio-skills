@tool
@icon("res://addons/mist_kit/icons/mist_field_3d.svg")
class_name MistField3D
extends Node3D
## Low mist over the ground that reacts to what moves through it and to the effects the game plays
## on it. It lies in banks that the wind carries and that change shape as they go, like clouds on the
## ground ([member coverage], [member shape_texture]), and only where its [member mask] lets it (a
## MistMap you paint in the 3D view). Each effect is a MistPush (a resource: it clears, thickens,
## lifts, drags, pushes out or turns the mist, and while it moves heaps the mist aside and leaves
## eddies): a MistStirrer3D under a body or on a sword's blade applies its own while it moves, and
## [method stir] and [method play] apply one from code. A furrow fills back in
## ([member refill_seconds]).
##
## The field simulates and draws a window of [member size] around itself, or around [member follow]
## (the camera, the player) as it moves, in whole cells: the mist stays where it is in the world, the
## cost stays the same over a terrain of any size, and the window fades
## out at its edge (let the scene's fog take over farther away). The mist lies on the ground under it,
## read from the colliders on [member ground_mask], and Godot lights it like any material: the sun
## with its shadows, the ambient light and the fog, so it takes the scene's light and the day's
## colours by itself. Its simulation runs on the GPU in a small texture (two SubViewports that take
## turns), in Compatibility (WebGL 2), Forward+ and Mobile; off screen it does not step. Its
## [member patch] (the core) keeps the window, the ground and the effects waiting.
##
## Keep the field unscaled and upright (set [member size] and [member height] instead).

## How the field finds the ground the mist lies on.
enum GroundFrom {
	COLLIDERS,  ## Rays down onto the colliders on ground_mask.
	FLAT,  ## Flat, at the field's height.
}

## The group every MistField3D in the tree is in.
const GROUP := &"mist_kit_fields"
## The group every MistStirrer3D in the tree is in ([constant MistStirrer3D.GROUP]).
const STIRRERS := &"mist_kit_stirrers"
## The effect of [method stir] when none is given: a body walking through.
const WALK := preload("res://addons/mist_kit/presets/walk.tres")
## The kit's tiling noise: the banks' shape by default, and the wisps.
const NOISE := preload("res://addons/mist_kit/textures/mist_noise.png")
## One step of the simulation, drawn into a SubViewport.
const SIM_SHADER := preload("res://addons/mist_kit/shaders/mist_sim.gdshader")
## The mist itself, marched inside a box around the window, the lights' shadows falling on it.
const DRAW_SHADER := preload("res://addons/mist_kit/shaders/mist_draw.gdshader")
## The same with no shadows on it ([member receive_shadows] off).
const DRAW_UNSHADOWED_SHADER := preload("res://addons/mist_kit/shaders/mist_draw_unshadowed.gdshader")
## How far above and below the ground is looked for, in metres: around the followed node's height,
## or the field's.
const GROUND_REACH := 200.0
## How many colliders are looked through for the lowest, under each cell.
const GROUND_HITS := 6
## Ground cells read a frame while the window follows (the rest wait for the next frames).
const GROUND_READS_PER_FRAME := 256

## The window's width (x) and depth (z), in metres: the mist lies in the ellipse that fits in it.
@export var size := Vector2(24.0, 24.0):
	set(value):
		patch.size = value
		size = patch.size
		_shape_changed()
		_queue_read()
## How high the carpet of mist lies over the ground as it rests, in metres (thick up to two fifths of
## it, then thinning). Where the mist heaps up it rises, in a furrow it sinks.
@export_range(0.05, 20.0, 0.01, "or_greater", "suffix:m") var height := 0.6:
	set(value):
		height = maxf(value, 0.05)
		_shape_changed()
## How thick the mist is as it rests: the share of light it takes per metre.
@export_range(0.0, 10.0, 0.01, "or_greater") var density := 1.8:
	set(value):
		density = maxf(value, 0.0)
		_set_draw(&"density", density)
## The mist's own colour; the scene's lights and fog light it.
@export var color := Color(0.95, 0.96, 0.98):
	set(value):
		color = value
		_set_draw(&"mist_color", color)
## The wind, in metres a second along x and z (the world's): it carries the mist and its banks. The
## game sets it (from its own wind).
@export var wind := Vector2.ZERO
## The node the window follows (the camera, the player): it moves in whole cells to stay around it.
## None: the window lies around the field.
@export var follow: Node3D

@export_group("Banks")
## How much of the ground the banks cover: 1 a carpet everywhere, less leaves clear ground between
## banks.
@export_range(0.0, 1.0, 0.01) var coverage := 1.0
## The banks' shape: a tiling texture whose light parts gather the mist (its red channel). The kit's
## noise by default; draw your own for other shapes.
@export var shape_texture: Texture2D = NOISE:
	set(value):
		shape_texture = value
		for material in _sim:
			material.set_shader_parameter(&"shape_texture", _shape())
## How big the banks are, in metres (the shape texture once across). The wisps are a third of it.
@export_range(0.5, 200.0, 0.1, "or_greater", "suffix:m") var bank_size := 6.0:
	set(value):
		bank_size = maxf(value, 0.5)
		_set_draw(&"noise_size", bank_size)
## How fast the banks change shape on their own, in metres a second (with the wind they change too).
@export_range(0.0, 5.0, 0.01, "or_greater", "suffix:m/s") var evolve := 0.3
## How patchy the mist is inside a bank, and how much it breaks into wisps (0: even).
@export_range(0.0, 1.0, 0.01) var breakup := 0.3:
	set(value):
		breakup = value
		_set_draw(&"breakup", breakup)

@export_group("Billows")
## How much the carpet's top rolls: it rises to so much more than `height` on a crest and sinks as much between two, as
## a low sea of mist does. 0: flat.
@export_range(0.0, 1.0, 0.01) var billows := 0.0:
	set(value):
		billows = clampf(value, 0.0, 1.0)
		_set_draw(&"billows", billows)
		# The box it is drawn in has to reach the crests.
		_shape_changed()
## From one crest to the next, in metres.
@export_range(0.5, 100.0, 0.1, "or_greater", "suffix:m") var billow_size := 5.0:
	set(value):
		billow_size = maxf(value, 0.5)
		_set_draw(&"billow_size", billow_size)
## How many times as long as wide they are: 1 is round heaps, more is tongues drawn out by the wind.
@export_range(1.0, 10.0, 0.1) var billow_stretch := 3.0:
	set(value):
		billow_stretch = maxf(value, 1.0)
		_set_draw(&"billow_stretch", billow_stretch)
## Which way they run, around the field's up. 0: along its x.
@export_range(-180.0, 180.0, 1.0, "radians_as_degrees") var billow_turn := 0.0:
	set(value):
		billow_turn = value
		_set_draw(&"billow_along", Vector2.from_angle(billow_turn))
## How much thinner and darker the mist is between two of them: 0 as thick everywhere, 1 almost clear.
@export_range(0.0, 1.0, 0.01) var hollow := 0.0:
	set(value):
		hollow = value
		_set_draw(&"hollow", hollow)

@export_group("Mask")
## Where the mist can lie: a MistMap over the ground (paint it with the field selected, or make one
## from an image). None: everywhere.
@export var mask: MistMap:
	set(value):
		if mask != null and mask.changed.is_connected(_mask_changed):
			mask.changed.disconnect(_mask_changed)
		mask = value
		if mask != null:
			mask.changed.connect(_mask_changed)
		_mask_changed()
		notify_property_list_changed()
## How much mist lies off the mask's area (0: none, 1: as much as the banks say). Only with a mask.
@export_range(0.0, 1.0, 0.01) var mask_outside := 1.0:
	set(value):
		mask_outside = value
		_mask_changed()

@export_group("Motion")
## Seconds a furrow takes to fill back in (about two thirds of the way).
@export_range(0.1, 30.0, 0.1, "or_greater", "suffix:s") var refill_seconds := 3.0
## Seconds the mist takes to calm down after a push.
@export_range(0.1, 30.0, 0.1, "or_greater", "suffix:s") var calm_seconds := 1.2
## How much higher than its top an effect's lift raises the mist, in metres.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:m") var lift_height := 1.5:
	set(value):
		lift_height = maxf(value, 0.0)
		_shape_changed()
## Seconds lifted mist takes to settle.
@export_range(0.1, 30.0, 0.1, "or_greater", "suffix:s") var settle_seconds := 2.5

@export_group("Look")
## Metres over which the mist fades out at the window's edge (an ellipse), frayed inward by the
## noise. At most half the window's shorter side.
@export_range(0.0, 100.0, 0.1, "or_greater", "suffix:m") var edge_fade := 6.0:
	set(value):
		edge_fade = maxf(value, 0.0)
		_set_draw(&"edge_fade", edge_fade)
## How much brighter the mist is looking toward a light. At 1 it can reach twice a white wall's
## light: a tonemapper (Filmic, ACES, AgX) keeps it from clipping.
@export_range(0.0, 4.0, 0.01) var glow := 1.0:
	set(value):
		glow = value
		_set_draw(&"glow", glow)
## How much of the lights' own light the mist takes, next to the ambient light, that it always takes
## whole. Under a strong sun or moon, less keeps it from being a white sheet over the ground.
@export_range(0.0, 2.0, 0.01) var direct_light := 1.0:
	set(value):
		direct_light = value
		_set_draw(&"direct_light", direct_light)
## How dark the sun's shadows fall on the mist: 1 as on a solid, which on a thick carpet looks like snow; less, as light
## spreads inside the mist and gets into the shadow. Omni and spot lights keep theirs whole.
@export_range(0.0, 1.0, 0.01) var shadow_depth := 1.0:
	set(value):
		shadow_depth = value
		_set_draw(&"shadow_depth", shadow_depth)
## The lights' shadows (the sun's) fall on the mist. Off: it is lit everywhere and costs less (no
## shadow is looked up).
@export var receive_shadows := true:
	set(value):
		receive_shadows = value
		if _draw != null:
			_draw.shader = _draw_shader()
## How global illumination (SDFGI, VoxelGI, LightmapGI) takes the box the mist is drawn in, as a
## GeometryInstance3D's. Disabled keeps the box out of it: the mist's own light is the Environment's
## ambient light (what shows through it still takes the GI's). Static lets SDFGI take the box's faces
## as surfaces: a lid over what lies under the mist. Dynamic lights the mist with SDFGI's light
## without that lid (a cave, under trees), but a VoxelGI takes the box every frame; with a LightmapGI,
## Dynamic lights it from its probes.
@export var gi_mode: GeometryInstance3D.GIMode = GeometryInstance3D.GI_MODE_DISABLED:
	set(value):
		gi_mode = value
		if _mesh != null:
			_mesh.gi_mode = gi_mode

@export_group("Ground")
## Where the ground under the mist comes from.
@export var ground_from := GroundFrom.COLLIDERS:
	set(value):
		ground_from = value
		_queue_read()
		notify_property_list_changed()
## The collision layers the ground is looked for on. The mist lies on the lowest one under each
## point, so what stands on the ground (a post, a rock, a house) pokes out of it: keep the ground on
## a layer of its own. Only with COLLIDERS.
@export_flags_3d_physics var ground_mask := 1
## Reads the ground under the window again.
@export_tool_button("Read ground", "Reload") var read_ground_button: Callable = read_ground

@export_group("Cost")
## Texels across the simulation (the longer side): more makes finer furrows and costs more.
@export_range(16, 512, 2) var resolution := 128:
	set(value):
		resolution = clampi(value, 16, 512)
		_shape_changed()
		_queue_read()
## Steps of the simulation a second (at most one a frame).
@export_range(5.0, 120.0, 1.0) var sim_hz := 60.0
## Samples along each pixel's ray through the mist.
@export_range(1, 32, 1) var steps := 8:
	set(value):
		steps = clampi(value, 1, 32)
		_set_draw(&"steps", steps)
## Draws and moves the mist in the editor's 3D view.
@export var preview_in_editor := true:
	set(value):
		preview_in_editor = value
		_update_shown()

@export_group("Try")
## The effect the Try button plays.
@export var try_push: MistPush = WALK
## How the effect the Try button plays moves, in metres a second (the world's x and z).
@export var try_velocity := Vector2(3.0, 0.0)
## Plays try_push across the middle of the window, moving with try_velocity, for at least a second
## (in the editor too).
@export_tool_button("Try", "Play") var try_button: Callable = _try

## The mist as data (the core): the window, the ground under it and the effects waiting. Read its
## window and ground; set the field's [member size] and [member resolution], not the patch's.
var patch: MistPatch:
	get:
		if _patch == null:
			_patch = MistPatch.new()
		return _patch

var _patch: MistPatch
var _viewports: Array[SubViewport] = []
var _sim: Array[ShaderMaterial] = []
var _draw: ShaderMaterial
var _mesh: MeshInstance3D
var _seen: VisibleOnScreenNotifier3D
var _ground_texture: ImageTexture
var _next := 0
var _steps := 0
var _drift := Vector2.ZERO
var _evolved := Vector2.ZERO
var _shift := Vector2.ZERO
var _ground_found := -1
# How high the mist is lifted somewhere now (0 to 1, settling), and the top of the ground under it:
# the draw marches up to the mist's top, not the box's.
var _lift := 0.0
# Whether the view smooths over frames (TAA, FSR 2): the march's dither then changes every frame.
var _temporal := false
var _ground_top := 0.0
# Whether the simulation's texture keeps 8 bits a channel (-1: not looked yet).
var _eight_bits := -1
# A whole read of the ground is waiting for the end of the frame; the ground changed this frame and
# its texture waits for the frame's last change; the texture holds a flat ground already.
var _read_queued := false
var _ground_dirty := false
var _flat_uploaded := false


func _init() -> void:
	set_notify_transform(true)


func _enter_tree() -> void:
	add_to_group(GROUP)
	_update_shown()
	_queue_read()


func _exit_tree() -> void:
	remove_from_group(GROUP)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_place()
		# The ground is kept in the field's space: a field dragged in the editor reads it again.
		if Engine.is_editor_hint():
			_queue_read()


func _validate_property(property: Dictionary) -> void:
	var inert := false
	match property["name"]:
		"ground_mask":
			inert = ground_from != GroundFrom.COLLIDERS
		"mask_outside":
			inert = mask == null
	if inert:
		property["usage"] = int(property["usage"]) | PROPERTY_USAGE_READ_ONLY


func _process(delta: float) -> void:
	_drift += wind * delta
	_evolved += Vector2(0.8, 0.6) * evolve * delta
	_read_some_ground()
	if _draw == null:
		# Nothing drawn: the played effects age, the pushes are dropped.
		_follow()
		patch.advance(delta)
		patch.clear_pushes()
		_flush_ground()
		return
	_draw.set_shader_parameter(&"noise_drift", _local(_drift))
	var shown := is_visible_in_tree() and (Engine.is_editor_hint() or _seen == null or _seen.is_on_screen())
	if shown:
		_match_temporal()
	var seconds := patch.due(delta, sim_hz)
	if seconds <= 0.0:
		# Back on screen after the window moved off it: a step now, or the old mist is drawn at the new
		# place until the next one.
		if not (shown and _shift != Vector2.ZERO):
			_flush_ground()
			return
		seconds = minf(delta, 0.1)
	_follow()
	if not shown and _steps >= 2:
		patch.advance(seconds)
		patch.clear_pushes()
		_flush_ground()
		return
	_gather_stirrers()
	patch.advance(seconds)
	_flush_ground()
	_step(seconds)


## Applies `effect` (null: a body walking through, [constant WALK]) at `at` (the world) for this
## frame, moving with `velocity` (metres a second), at `strength` 0 to 1. Something that moves calls
## it every frame; a MistStirrer3D does it by itself. Its heaps and eddies follow how it moves through
## the mist: something standing still in the [member wind] parts the mist around it. Away from the
## mist (more than the effect's
## radius over its top) or off the window it does nothing.
func stir(at: Vector3, velocity: Vector3, effect: MistPush = null, strength := 1.0) -> void:
	# This call stands for one frame (a physics frame from _physics_process): a step that holds several
	# weighs each by its share, so the effect is as strong at any frame rate.
	var frame := get_physics_process_delta_time() if Engine.is_in_physics_frame() else get_process_delta_time()
	_stir(at, velocity, effect, strength, frame)


## Plays `effect` once at `at` (the world), for its [member MistPush.seconds], fading out (a gust, a
## spin attack, a blast); it travels with `velocity` meanwhile (metres a second). `strength` 0 to 1.
## Away from the mist or off the window it does nothing.
func play(effect: MistPush, at: Vector3, velocity := Vector3.ZERO, strength := 1.0) -> void:
	var local := to_local(at)
	if effect != null and _in_layer(local, effect.radius):
		patch.play(effect, local, global_basis.inverse() * velocity, strength)


## Reads the ground under the whole window again, from the colliders on [member ground_mask] (or lays
## it flat, with [member ground_from] FLAT). Returns how many of its cells found ground.
func read_ground() -> int:
	if not is_inside_tree():
		return 0
	_follow()
	var found := 0
	if ground_from == GroundFrom.FLAT:
		patch.flat()
	else:
		var space := get_world_3d().direct_space_state
		var query := _ground_query()
		var heights := PackedFloat32Array()
		var cells := patch.ground_cells
		var ray_y := _ray_height()
		heights.resize(cells.x * cells.y)
		for z in cells.y:
			for x in cells.x:
				var lowest := _lowest_hit(space, query, global_transform * patch.ground_point(x, z), ray_y)
				if not is_nan(lowest):
					found += 1
				heights[z * cells.x + x] = lowest
		_fill_missing(heights, cells)
		patch.set_ground(heights)
	_ground_found = found
	_ground_dirty = false
	_ground_changed()
	update_configuration_warnings()
	return found


## The simulation's newest step, a texture (null while it does not draw): r how much mist lies there
## (0.5 as it rests in a bank), g how far it is lifted, b and a its velocity. Over the window
## ([member MistPatch.center], [member size]). For a shader of the game's that wants to know where the
## mist is (wet grass, a decal); the field's own draw reads it.
func sim_texture() -> Texture2D:
	if _draw == null:
		return null
	return _viewports[1 - _next].get_texture()


## The ground's height under the window, in the field's space (r), as the draw reads it (null while it
## does not draw).
func ground_texture() -> Texture2D:
	return _ground_texture if _draw != null else null


## How far the wind has carried the banks, in the field's space.
func drift() -> Vector2:
	return _local(_drift)


## True while the field draws its mist (in the tree, with a display, shown in the editor).
func is_drawing() -> bool:
	return _draw != null


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if not scale.is_equal_approx(Vector3.ONE):
		out.append("The field is scaled: keep it at scale 1 and set size and height instead.")
	if is_inside_tree() and not global_basis.y.normalized().is_equal_approx(Vector3.UP):
		out.append("The field is tilted: the mist lies on the ground under it, so keep it upright (turn it only around Y).")
	if ground_from == GroundFrom.COLLIDERS and _ground_found == 0:
		out.append("No collider on ground_mask under the window: the mist lies flat at the field's height.")
	if mask != null and mask.image == null:
		out.append("The mask has no image: paint it (select the field, MistKit's brush) or make it from an image.")
	return out


# --- the window and the ground -------------------------------------------------------------------


# Moves the window toward `follow` (or back around the field), in whole cells: the simulation reads
# its last step shifted by as much, and the cells that came in are read over the next frames.
func _follow() -> void:
	if not is_inside_tree():
		return
	var to := Vector2.ZERO
	if follow != null and is_instance_valid(follow) and follow.is_inside_tree():
		var at := to_local(follow.global_position)
		to = Vector2(at.x, at.z)
	var moved := patch.move_to(to)
	if moved == Vector2i.ZERO:
		return
	_shift += Vector2(moved) / Vector2(patch.ground_cells)
	if ground_from == GroundFrom.FLAT:
		for index in patch.unread():
			patch.set_height(index, 0.0)
	elif absi(moved.x) >= patch.ground_cells.x or absi(moved.y) >= patch.ground_cells.y:
		# A jump past the whole window (a teleport, follow set now): none of the ground is known.
		read_ground()
		return
	_ground_dirty = true


# Reads some of the cells a move brought in (GROUND_READS_PER_FRAME a frame). A cell with no ground
# under it keeps the height it took from its neighbour.
func _read_some_ground() -> void:
	if patch.unread_count() == 0 or not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	var query := _ground_query()
	var cells := patch.ground_cells
	var ray_y := _ray_height()
	for index in patch.unread(GROUND_READS_PER_FRAME):
		patch.set_height(
			index, _lowest_hit(space, query, global_transform * patch.ground_point(index % cells.x, index / cells.x), ray_y)
		)
	_ground_dirty = true


# A whole read of the ground at the end of the frame, however many things asked for one.
func _queue_read() -> void:
	if _read_queued or not is_inside_tree():
		return
	_read_queued = true
	_read_queued_now.call_deferred()


func _read_queued_now() -> void:
	if _read_queued:
		_read_queued = false
		read_ground()


# The ground's texture and the box, once a frame however many cells changed.
func _flush_ground() -> void:
	if _ground_dirty:
		_ground_dirty = false
		_ground_changed()


# The height (the world's) the rays down are centred on: the followed node's, or the field's.
func _ray_height() -> float:
	if follow != null and is_instance_valid(follow) and follow.is_inside_tree():
		return follow.global_position.y
	return global_position.y


# Cells with no ground under them (NAN) take the nearest found cell's height along their row, then
# along their column; with none found at all, the field's height (0).
static func _fill_missing(heights: PackedFloat32Array, cells: Vector2i) -> void:
	for z in cells.y:
		_fill_line(heights, z * cells.x, 1, cells.x)
	for x in cells.x:
		_fill_line(heights, x, cells.x, cells.y)
	for index in heights.size():
		if is_nan(heights[index]):
			heights[index] = 0.0


# Fills the NANs of the line of `count` cells from `start`, `stride` apart, with the nearest value
# in it (none found: they stay NAN).
static func _fill_line(heights: PackedFloat32Array, start: int, stride: int, count: int) -> void:
	var nearest := PackedFloat32Array()
	var away := PackedInt32Array()
	nearest.resize(count)
	away.resize(count)
	var last := NAN
	var since := 0
	for i in count:
		var value := heights[start + i * stride]
		if not is_nan(value):
			last = value
			since = 0
		else:
			since += 1
		nearest[i] = last
		away[i] = since if not is_nan(last) else 1 << 30
	last = NAN
	since = 0
	for i in range(count - 1, -1, -1):
		var value := heights[start + i * stride]
		if not is_nan(value):
			last = value
			since = 0
			continue
		since += 1
		if not is_nan(last) and since < away[i]:
			nearest[i] = last
		heights[start + i * stride] = nearest[i]


func _ground_query() -> PhysicsRayQueryParameters3D:
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = ground_mask
	return query


# The height, in the field's space, of the lowest collider on ground_mask under `point` (the world),
# looked for GROUND_REACH around `ray_y`, or NAN: what stands on the ground (a post, a rock, a house)
# pokes out of the mist instead of carrying it on top.
func _lowest_hit(
	space: PhysicsDirectSpaceState3D, query: PhysicsRayQueryParameters3D, point: Vector3, ray_y: float
) -> float:
	point.y = ray_y
	query.from = point + Vector3.UP * GROUND_REACH
	query.to = point - Vector3.UP * GROUND_REACH
	query.exclude = []
	var lowest := NAN
	var skip: Array[RID] = []
	for i in GROUND_HITS:
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			break
		lowest = to_local(hit["position"] as Vector3).y
		skip.append(hit["rid"] as RID)
		query.exclude = skip
	return lowest


# --- drawing ------------------------------------------------------------------------------------


func _can_draw() -> bool:
	if not is_inside_tree() or DisplayServer.get_name() == "headless" or OS.has_feature("dedicated_server"):
		return false
	return not Engine.is_editor_hint() or preview_in_editor


func _update_shown() -> void:
	if not is_inside_tree():
		return
	if _can_draw():
		_build()
	else:
		_unbuild()


func _build() -> void:
	if _draw != null:
		return
	_draw = ShaderMaterial.new()
	_draw.shader = _draw_shader()
	_temporal = false
	_draw.set_shader_parameter(&"mist_noise", NOISE)
	for i in 2:
		var material := ShaderMaterial.new()
		material.shader = SIM_SHADER
		material.set_shader_parameter(&"shape_texture", _shape())
		var viewport := SubViewport.new()
		viewport.name = "Mist%d" % i
		viewport.disable_3d = true
		viewport.transparent_bg = true
		viewport.use_hdr_2d = true
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var rect := ColorRect.new()
		rect.material = material
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		viewport.add_child(rect)
		add_child(viewport, false, Node.INTERNAL_MODE_BACK)
		_viewports.append(viewport)
		_sim.append(material)
	_mesh = MeshInstance3D.new()
	_mesh.name = "Mist"
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.gi_mode = gi_mode
	_mesh.mesh = BoxMesh.new()
	_mesh.material_override = _draw
	add_child(_mesh, false, Node.INTERNAL_MODE_BACK)
	_seen = VisibleOnScreenNotifier3D.new()
	add_child(_seen, false, Node.INTERNAL_MODE_BACK)
	_steps = 0
	_eight_bits = -1
	_shift = Vector2.ZERO
	_ground_texture = null
	_flat_uploaded = false
	_set_draw(&"density", density)
	_set_draw(&"mist_color", color)
	_set_draw(&"breakup", breakup)
	_set_draw(&"billows", billows)
	_set_draw(&"billow_size", billow_size)
	_set_draw(&"billow_stretch", billow_stretch)
	_set_draw(&"billow_along", Vector2.from_angle(billow_turn))
	_set_draw(&"hollow", hollow)
	_set_draw(&"noise_size", bank_size)
	_set_draw(&"edge_fade", edge_fade)
	_set_draw(&"glow", glow)
	_set_draw(&"direct_light", direct_light)
	_set_draw(&"shadow_depth", shadow_depth)
	_set_draw(&"steps", steps)
	_mask_changed()
	_shape_changed()
	_place()


func _unbuild() -> void:
	if _draw == null:
		return
	for viewport in _viewports:
		viewport.queue_free()
	_viewports.clear()
	_sim.clear()
	_mesh.queue_free()
	_seen.queue_free()
	_mesh = null
	_seen = null
	_draw = null
	_ground_texture = null


# The size, the height or the resolution changed: the simulation's texture, the ground's cells (half
# as many, so the window moves in whole texels), the box.
func _shape_changed() -> void:
	update_gizmos()
	var longest := maxf(size.x, size.y)
	var texels := Vector2i(maxi(int(resolution * size.x / longest), 4), maxi(int(resolution * size.y / longest), 4))
	texels = Vector2i(texels.x - texels.x % 2, texels.y - texels.y % 2)
	if patch.ground_cells != texels / 2:
		patch.ground_cells = texels / 2
	for viewport in _viewports:
		if viewport.size != texels:
			viewport.size = texels
			_steps = 0
	_ground_changed()


# The ground or the window moved: the ground's texture, the box around the window, where the draw
# and the simulation think the window is.
func _ground_changed() -> void:
	update_gizmos()
	if _draw == null:
		return
	var ground := patch.ground_range()
	var middle := patch.center
	var low := Vector3(middle.x - size.x * 0.5, ground.x - 0.25, middle.y - size.y * 0.5)
	var high := Vector3(middle.x + size.x * 0.5, ground.y + _crest() + lift_height + 0.25, middle.y + size.y * 0.5)
	# About a vertex a metre (the draw raises the faces under the carpet onto the ground). A BoxMesh
	# builds itself again on every set, so only what changed is set.
	var box := _mesh.mesh as BoxMesh
	if box.size != high - low:
		box.size = high - low
	var across := Vector2i(clampi(ceili(size.x), 8, 128), clampi(ceili(size.y), 8, 128))
	if box.subdivide_width != across.x or box.subdivide_depth != across.y:
		box.subdivide_width = across.x
		box.subdivide_depth = across.y
	_mesh.position = (low + high) * 0.5
	_seen.aabb = AABB(low - _mesh.position, high - low)
	_seen.position = _mesh.position
	_ground_top = ground.y
	_draw.set_shader_parameter(&"box_low", low)
	_clip_box()
	_draw.set_shader_parameter(&"size", size)
	_draw.set_shader_parameter(&"center", middle)
	_draw.set_shader_parameter(&"height", height)
	_draw.set_shader_parameter(&"lift_height", lift_height)
	# A flat ground is all zeros: the texture already holding it is not built again on every move.
	var flat := ground_from == GroundFrom.FLAT
	if flat and _flat_uploaded and _ground_texture != null and Vector2i(_ground_texture.get_size()) == patch.ground_cells:
		return
	var image := patch.ground_image()
	if _ground_texture == null or Vector2i(_ground_texture.get_size()) != image.get_size():
		_ground_texture = ImageTexture.create_from_image(image)
	else:
		_ground_texture.update(image)
	_flat_uploaded = flat
	_draw.set_shader_parameter(&"mist_ground", _ground_texture)


func _mask_changed() -> void:
	update_configuration_warnings()
	update_gizmos()
	var on := mask != null and mask.image != null
	for material in _sim:
		material.set_shader_parameter(&"use_mask", 1.0 if on else 0.0)
		material.set_shader_parameter(&"mask_outside", mask_outside)
		if on:
			material.set_shader_parameter(&"mist_mask", mask.texture())
			material.set_shader_parameter(
				&"mask_area", Vector4(mask.area.position.x, mask.area.position.y, mask.area.size.x, mask.area.size.y)
			)


func _place() -> void:
	if _draw == null or not is_inside_tree():
		return
	_draw.set_shader_parameter(&"local_from_world", Projection(global_transform.affine_inverse()))
	_draw.set_shader_parameter(&"world_from_local", Projection(global_transform))


func _step(seconds: float) -> void:
	if _eight_bits < 0 and _steps == 3:
		# Once, after the first steps drew: half floats need no dithering, 8 bits do.
		var image := _viewports[1 - _next].get_texture().get_image()
		_eight_bits = 1 if image != null and image.get_format() == Image.FORMAT_RGBA8 else 0
	var target := _viewports[_next]
	var material := _sim[_next]
	var pushes := patch.take_pushes(seconds)
	material.set_shader_parameter(&"previous", _viewports[1 - _next].get_texture())
	material.set_shader_parameter(&"shift", _shift)
	_shift = Vector2.ZERO
	material.set_shader_parameter(&"reset", 1.0 if _steps < 2 else 0.0)
	material.set_shader_parameter(&"frame", float(_steps % 251))
	material.set_shader_parameter(&"dither", 1.0 if _eight_bits == 1 else 0.0)
	material.set_shader_parameter(&"dt", seconds)
	material.set_shader_parameter(&"size", size)
	material.set_shader_parameter(&"center", patch.center)
	material.set_shader_parameter(&"wind", _local(wind))
	material.set_shader_parameter(&"noise_drift", _local(_drift))
	material.set_shader_parameter(&"evolved", _evolved)
	material.set_shader_parameter(&"coverage", coverage)
	material.set_shader_parameter(&"shape_size", bank_size)
	material.set_shader_parameter(&"breakup", breakup)
	material.set_shader_parameter(&"refill_seconds", refill_seconds)
	material.set_shader_parameter(&"settle_seconds", settle_seconds)
	material.set_shader_parameter(&"calm_seconds", calm_seconds)
	material.set_shader_parameter(&"pushes", pushes[0].size())
	material.set_shader_parameter(&"push_at", _padded(pushes[0]))
	material.set_shader_parameter(&"push_motion", _padded(pushes[1]))
	material.set_shader_parameter(&"push_change", _padded(pushes[2]))
	material.set_shader_parameter(&"push_trail", _padded(pushes[3]))
	for change in pushes[2]:
		if change.z > 0.0:
			_lift = 1.0
	_lift *= exp(-seconds / maxf(settle_seconds, 0.05))
	_clip_box()
	target.render_target_update_mode = SubViewport.UPDATE_ONCE
	_draw.set_shader_parameter(&"mist_sim", target.get_texture())
	_next = 1 - _next
	_steps += 1


func _draw_shader() -> Shader:
	return DRAW_SHADER if receive_shadows else DRAW_UNSHADOWED_SHADER


# With TAA or FSR 2 the march's dither changes every frame, so they smooth it; without, it stays
# still (a dither that changes every frame would crawl).
func _match_temporal() -> void:
	var view := get_viewport()
	var temporal := (
		view != null
		and (
			view.use_taa
			or view.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2
			or view.scaling_3d_mode == Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
		)
	)
	if temporal != _temporal:
		_temporal = temporal
		_draw.set_shader_parameter(&"temporal_dither", temporal)


# The top of the box the draw marches through: the mist's highest top now.
func _clip_box() -> void:
	var top := _ground_top + _crest() + _lift * lift_height + 0.25
	_draw.set_shader_parameter(&"box_high", Vector3(patch.center.x + size.x * 0.5, top, patch.center.y + size.y * 0.5))


# How high over the ground the thickest mist stands on the highest billow, before anything lifts it.
func _crest() -> float:
	return height * 2.0 * (1.0 + billows)


# A world direction or offset on x and z, in the field's space.
func _local(world: Vector2) -> Vector2:
	var local := global_basis.inverse() * Vector3(world.x, 0.0, world.y)
	return Vector2(local.x, local.z)


func _shape() -> Texture2D:
	return shape_texture if shape_texture != null else NOISE


static func _padded(values: PackedVector4Array) -> PackedVector4Array:
	var out := values.duplicate()
	out.resize(MistPatch.MAX_PUSHES)
	return out


# The stirrers are read by their properties, not as MistStirrer3D: two scripts that name each other
# stay loaded at exit in Godot 4.7, and with other plugins on they keep those plugins' scripts from
# being freed (leaks at exit).
func _gather_stirrers() -> void:
	for stirrer: Node3D in get_tree().get_nodes_in_group(STIRRERS):
		if not stirrer.get(&"stir_while_moving") or not stirrer.is_visible_in_tree():
			continue
		var moving: Vector3 = stirrer.get(&"velocity")
		var through := moving
		if stirrer.get(&"stir_in_wind"):
			through -= Vector3(wind.x, 0.0, wind.y)
		if through.length() < float(stirrer.get(&"min_speed")):
			continue
		# Gathered once a step: a whole step's push.
		var effect := stirrer.get(&"effect") as MistPush
		_stir(stirrer.global_position, moving, effect, float(stirrer.get(&"strength")), 0.0)


func _stir(at: Vector3, velocity: Vector3, effect: MistPush, strength: float, seconds: float) -> void:
	var used := effect if effect != null else WALK
	var local := to_local(at)
	if _in_layer(local, used.radius):
		patch.stir(used, local, global_basis.inverse() * velocity, strength, seconds)


# True when `local` is over the window and an effect `reach` metres wide there touches the mist: from
# a little under the ground to the top of a heap.
func _in_layer(local: Vector3, reach: float) -> bool:
	if not patch.covers(local):
		return false
	var above := local.y - patch.ground_at(local)
	return above > -0.5 - reach and above < height * 1.5 + reach


func _try() -> void:
	var effect := try_push if try_push != null else WALK
	var seconds := maxf(effect.seconds, 1.0)
	var moving := Vector3(try_velocity.x, 0.0, try_velocity.y)
	var middle := patch.local_of(Vector2(0.5, 0.5))
	var local := middle - global_basis.inverse() * moving * seconds * 0.5
	local.y = patch.ground_at(local)
	patch.play(effect, local, global_basis.inverse() * moving, 1.0, seconds)


func _set_draw(key: StringName, value: Variant) -> void:
	if _draw != null:
		_draw.set_shader_parameter(key, value)
