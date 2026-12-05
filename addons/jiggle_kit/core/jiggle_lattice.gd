class_name JiggleLattice
extends RefCounted

## A soft thing's lattice, without nodes: a small grid of particles over a box in the thing's own
## space (the lattice space; its -Y side is the held one). Each particle chases its place with a
## spring and pulls on its neighbours. The held layer (the bottom) is stiff; the rest is softer, and
## softest at the top's middle (the tip). Gravity and air drag pull the soft part, more the higher a
## particle sits. Spheres keep it out of a head or a body. It steps in fixed steps of 1 / rate
## seconds (rate: step_hz, or more when the pull between neighbours needs them), carrying what is
## left of a frame to the next, so the same motion gives the same result at any frame rate. Each
## particle's own spring is solved implicitly, so any stiffness stays stable. Once still, it sleeps
## until its place moves, it is pushed or its profile changes. Jiggle3D is the node side; this class
## only does the math, so it runs in a test with no scene.
##
## Every frame: step(delta, to_world) with the lattice space's transform in the world; then
## offsets() says how far each particle is from its place, in lattice space (what the shader reads).

## Particles in all at most (the size of the shader's offsets array).
const MAX_PARTICLES := 64
## Particles along one axis at most.
const MAX_PER_AXIS := 8
## Spheres at most (the size of the shader's spheres array).
const MAX_SPHERES := 4
## How far an explicit spring may turn in one step (radians, or damping x step) and stay stable,
## with room to spare (the limit is 2).
const STABLE_PER_STEP := 1.5
## Steps a second at least, unless set otherwise.
const DEFAULT_STEP_HZ := 120.0
## Most steps in one frame, unless set otherwise.
const DEFAULT_MAX_STEPS := 8
## How far a push at a point reaches, unless told otherwise (m).
const DEFAULT_REACH_M := 0.25
## Slower than this (m/s, against its place) for SLEEP_S while its place stays put, it sleeps.
const SLEEP_SPEED_M_S := 0.002
## Seconds still before it sleeps.
const SLEEP_S := 0.5

## How it moves. Read every step: a change shows at once (and wakes it).
var profile: JiggleProfile:
	set(value):
		if profile != null and profile.changed.is_connected(wake):
			profile.changed.disconnect(wake)
		profile = value if value != null else JiggleProfile.new()
		profile.changed.connect(wake)
		wake()
## Simulation steps a second at least (more are taken when a stiff pull between neighbours needs
## them). The step's length is part of the feel: change it and retune.
var step_hz := DEFAULT_STEP_HZ
## Most steps in one frame (past it, that frame is simulated shorter: slow motion, never unstable).
var max_steps_per_frame := DEFAULT_MAX_STEPS

var _dims := Vector3i.ZERO
var _box := AABB()
var _rest := PackedVector3Array()
var _height := PackedFloat32Array()
var _radial := PackedFloat32Array()
var _edge_a := PackedInt32Array()
var _edge_b := PackedInt32Array()
# Most neighbours a particle has.
var _max_neighbours := 0
var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
# Where each particle rests this frame (world), and where it rested the frame before.
var _goal := PackedVector3Array()
var _goal_prev := PackedVector3Array()
# Where each particle rested at the end of the last step (world): what offsets() measures from.
var _goal_sim := PackedVector3Array()
var _goal_vel := PackedVector3Array()
var _acc := PackedVector3Array()
var _off := PackedVector3Array()
var _k := PackedFloat32Array()
var _c := PackedFloat32Array()
var _drag := PackedFloat32Array()
var _sphere_center := PackedVector3Array()
# Where the spheres were the frame before (each step meets them where they were at its time).
var _sphere_prev := PackedVector3Array()
var _sphere_radius := PackedFloat32Array()
var _to_world := Transform3D.IDENTITY
var _started := false
# Seconds of this frame's motion not simulated yet (less than one step).
var _lag_s := 0.0
var _still_s := 0.0
var _sleeping := false
# Pushes given before the first step: velocity, point (INF: all), reach.
var _pending_velocity := PackedVector3Array()
var _pending_at := PackedVector3Array()
var _pending_reach := PackedFloat32Array()


func _init() -> void:
	profile = JiggleProfile.new()


## True when [param dims] particles per axis fit: 2 to MAX_PER_AXIS each, MAX_PARTICLES in all.
static func dims_ok(dims: Vector3i) -> bool:
	return (
		dims.x >= 2
		and dims.y >= 2
		and dims.z >= 2
		and dims.x <= MAX_PER_AXIS
		and dims.y <= MAX_PER_AXIS
		and dims.z <= MAX_PER_AXIS
		and dims.x * dims.y * dims.z <= MAX_PARTICLES
	)


## Most neighbours a particle has in a lattice of [param dims]: two along an axis with 3 particles
## or more, one along an axis with 2.
static func most_neighbours(dims: Vector3i) -> int:
	var total := 0
	for axis in 3:
		total += 2 if dims[axis] > 2 else 1
	return total


## Steps a second the pull between neighbours needs to stay stable with [param with_profile] in a
## lattice of [param dims] (each particle's own spring needs none: it is solved implicitly).
static func stable_step_hz(with_profile: JiggleProfile, dims: Vector3i) -> float:
	# Gershgorin: the stiffest way the lattice can bend is at most 2 x neighbours x the edge spring.
	var neighbours := 2.0 * most_neighbours(dims)
	var omega := TAU * with_profile.shape_hz * sqrt(neighbours)
	var damping := 2.0 * with_profile.shape_damping * TAU * with_profile.shape_hz * neighbours
	return maxf(omega, damping) / STABLE_PER_STEP


## Lays [param dims] particles per axis over [param box] (lattice space), at rest. False (and
## nothing laid) when the dims don't fit or the box is empty.
func build(box: AABB, dims: Vector3i) -> bool:
	if not dims_ok(dims) or box.size.x <= 0.0 or box.size.y <= 0.0 or box.size.z <= 0.0:
		return false
	_dims = dims
	_box = box
	var n := dims.x * dims.y * dims.z
	_rest.resize(n)
	_pos.resize(n)
	_vel.resize(n)
	_goal.resize(n)
	_goal_prev.resize(n)
	_goal_sim.resize(n)
	_goal_vel.resize(n)
	_acc.resize(n)
	_off.resize(n)
	_vel.fill(Vector3.ZERO)
	_height.resize(n)
	_radial.resize(n)
	_k.resize(n)
	_c.resize(n)
	_drag.resize(n)
	_edge_a.clear()
	_edge_b.clear()
	var cells := Vector3(dims - Vector3i.ONE)
	for z in dims.z:
		for y in dims.y:
			for x in dims.x:
				var i := index(x, y, z)
				var t := Vector3(x, y, z) / cells
				_rest[i] = box.position + box.size * t
				_height[i] = t.y
				_radial[i] = maxf(absf(t.x * 2.0 - 1.0), absf(t.z * 2.0 - 1.0))
				if x > 0:
					_add_edge(i, i - 1)
				if y > 0:
					_add_edge(i, i - dims.x)
				if z > 0:
					_add_edge(i, i - dims.x * dims.y)
	_max_neighbours = most_neighbours(dims)
	reset()
	return true


## Particles in all (0 before build()).
func count() -> int:
	return _rest.size()


## Particles per axis, as built.
func dims() -> Vector3i:
	return _dims


## The box the particles span, in lattice space.
func box() -> AABB:
	return _box


## Index of the particle at [param x], [param y], [param z] (x runs fastest, then y, then z).
func index(x: int, y: int, z: int) -> int:
	return x + y * _dims.x + z * _dims.x * _dims.y


## Where particle [param i] rests, in lattice space.
func rest_of(i: int) -> Vector3:
	return _rest[i]


## How high particle [param i] sits: 0 on the held layer, 1 on the top layer.
func height_of(i: int) -> float:
	return _height[i]


## Where particle [param i] is now, in the world, as drawn: its place at the end of the frame plus its
## offset. Before the first step: where it rests in the last transform step() got (lattice space if
## it never got one).
func position_of(i: int) -> Vector3:
	return _pos[i] + _goal[i] - _goal_sim[i] if _started else _to_world * _rest[i]


## The spheres it can't go into, in the world: centers and radii (MAX_SPHERES at most; more are
## ignored). A particle that rests inside a sphere may stay as deep as it rests, no deeper. New
## spheres wake it.
func set_spheres(centers: PackedVector3Array, radii: PackedFloat32Array) -> void:
	var n := mini(mini(centers.size(), radii.size()), MAX_SPHERES)
	var new_centers := centers.slice(0, n)
	var new_radii := radii.slice(0, n)
	if new_centers == _sphere_center and new_radii == _sphere_radius:
		return
	if new_centers.size() != _sphere_center.size() or not _started:
		_sphere_prev = new_centers
	_sphere_center = new_centers
	_sphere_radius = new_radii
	wake()


## Follows the lattice space to [param to_world] over [param delta] seconds. The first step after
## build() or reset() starts at rest there.
func step(delta: float, to_world: Transform3D) -> void:
	var n := count()
	if n == 0 or delta <= 0.0:
		return
	if not _started:
		_start_at(to_world)
		return
	var moved := not to_world.is_equal_approx(_to_world)
	if _sleeping and not moved:
		return
	_sleeping = false
	_to_world = to_world
	for i in n:
		_goal[i] = to_world * _rest[i]
	var rate := maxf(step_hz, needed_step_hz())
	var h := 1.0 / rate
	var available := _lag_s + delta
	var steps := floori(available * rate + 0.0001)
	var motion_s := delta
	# Where this frame's first step ends, in seconds from the frame's start.
	var first_end_s := h - _lag_s
	if steps > max_steps_per_frame:
		# Too long a frame: simulate only max_steps_per_frame steps and sweep the whole motion over
		# them (slow motion, never unstable).
		steps = max_steps_per_frame
		motion_s = steps * h
		first_end_s = h
		_lag_s = 0.0
	else:
		_lag_s = maxf(available - steps * h, 0.0)
	for i in n:
		_goal_vel[i] = (_goal[i] - _goal_prev[i]) / motion_s
	if steps > 0:
		_prepare_springs()
		for s in steps:
			_step(h, clampf((first_end_s + s * h) / motion_s, 0.0, 1.0))
	for i in n:
		_goal_prev[i] = _goal[i]
	_sphere_prev = _sphere_center
	if not moved and max_speed() < SLEEP_SPEED_M_S:
		_still_s += delta
		_sleeping = _still_s >= SLEEP_S
	else:
		_still_s = 0.0


## Back to rest: the next step starts with every particle in its place (after a teleport). Pushes
## given before that step are dropped.
func reset() -> void:
	_started = false
	_lag_s = 0.0
	_pending_velocity.clear()
	_pending_at.clear()
	_pending_reach.clear()
	wake()


## True once a step has run since build() or reset().
func is_started() -> bool:
	return _started


## True while it sleeps: still, with its place still. step() does nothing until something changes.
func is_sleeping() -> bool:
	return _sleeping


## Makes it step again on the next frame (a change it can't see on its own).
func wake() -> void:
	_sleeping = false
	_still_s = 0.0


## Adds [param velocity_m_s] (world) to the particles: with no [param at], to all of them, more the
## higher they sit (the held layer none); with [param at] (world), to those within [param reach_m]
## of it, less the farther they are. A hit, a slap, a gust. Before the first step (right after
## reset()), it waits for that step.
func push(velocity_m_s: Vector3, at := Vector3.INF, reach_m := DEFAULT_REACH_M) -> void:
	if not _started:
		_pending_velocity.append(velocity_m_s)
		_pending_at.append(at)
		_pending_reach.append(reach_m)
		return
	var local := at.is_finite()
	for i in count():
		var weight := _height[i]
		if local:
			weight = clampf(1.0 - position_of(i).distance_to(at) / maxf(reach_m, 0.0001), 0.0, 1.0)
		_vel[i] += velocity_m_s * weight
	wake()


## Steps a second the pull between neighbours needs to stay stable with this profile.
func needed_step_hz() -> float:
	if _max_neighbours == 0:
		return 0.0
	return stable_step_hz(profile, _dims)


## How far each particle is from its place, in lattice space (zero at rest, and while the lattice
## space has no size).
func offsets() -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(count())
	if not _started or absf(_to_world.basis.determinant()) < 1e-12:
		return out
	var from_world := _to_world.basis.inverse()
	for i in count():
		out[i] = from_world * (_pos[i] - _goal_sim[i])
	return out


## Fastest particle relative to its place (m/s): near 0 once it settled.
func max_speed() -> float:
	var fastest := 0.0
	for i in count():
		fastest = maxf(fastest, (_vel[i] - _goal_vel[i]).length_squared())
	return sqrt(fastest)


func _start_at(to_world: Transform3D) -> void:
	_to_world = to_world
	for i in count():
		var goal := to_world * _rest[i]
		_goal[i] = goal
		_goal_prev[i] = goal
		_goal_sim[i] = goal
		_pos[i] = goal
		_vel[i] = Vector3.ZERO
		_goal_vel[i] = Vector3.ZERO
	_started = true
	_lag_s = 0.0
	_sphere_prev = _sphere_center
	wake()
	for p in _pending_velocity.size():
		push(_pending_velocity[p], _pending_at[p], _pending_reach[p])
	_pending_velocity.clear()
	_pending_at.clear()
	_pending_reach.clear()


func _add_edge(a: int, b: int) -> void:
	_edge_a.append(a)
	_edge_b.append(b)


## Spring, damping and drag of each particle (held, soft or tip).
func _prepare_springs() -> void:
	for i in count():
		var hz := profile.held_hz
		var damping := profile.held_damping
		if _height[i] > 0.0:
			hz = lerpf(profile.soft_hz, profile.tip_hz, _height[i] * (1.0 - _radial[i]))
			damping = profile.soft_damping
		var omega := TAU * hz
		_k[i] = omega * omega
		_c[i] = 2.0 * damping * omega
		_drag[i] = profile.air_drag_per_s * _height[i]


## One step of [param h] seconds, ending at share [param t] of this frame's motion. The pull between
## neighbours is explicit and damps only how they move against their places (a rigid turn is not
## damped); each particle's own spring, damping and drag are implicit (backward Euler), so a stiff
## held layer never blows up:
## v' = (v + h (-k (x - goal) + c goal_vel + gravity + pull)) / (1 + h c + h drag + h^2 k)
func _step(h: float, t: float) -> void:
	var n := count()
	var gravity := Vector3.DOWN * profile.gravity_m_s2
	var omega := TAU * profile.shape_hz
	var ks := omega * omega
	var cs := 2.0 * profile.shape_damping * omega
	for i in n:
		var goal := _goal_prev[i].lerp(_goal[i], t)
		_goal_sim[i] = goal
		_off[i] = _pos[i] - goal
		_acc[i] = gravity * _height[i]
	for e in _edge_a.size():
		var a := _edge_a[e]
		var b := _edge_b[e]
		var relative_vel := (_vel[b] - _goal_vel[b]) - (_vel[a] - _goal_vel[a])
		var pull := (_off[b] - _off[a]) * ks + relative_vel * cs
		_acc[a] += pull
		_acc[b] -= pull
	var max_offset := profile.max_offset_m
	var spheres := _sphere_center.size()
	for i in n:
		var force := _acc[i] - _k[i] * _off[i] + _c[i] * _goal_vel[i]
		var vel := (_vel[i] + force * h) / (1.0 + h * (_c[i] + _drag[i]) + h * h * _k[i])
		var pos := _pos[i] + vel * h
		var goal := _goal_sim[i]
		var off := pos - goal
		if off.length_squared() > max_offset * max_offset:
			# Back onto the cap, without the speed that took it out.
			var direction := off.normalized()
			pos = goal + direction * max_offset
			var outward := (vel - _goal_vel[i]).dot(direction)
			if outward > 0.0:
				vel -= direction * outward
		for s in spheres:
			var center := _sphere_prev[s].lerp(_sphere_center[s], t)
			var least := minf(goal.distance_to(center), _sphere_radius[s])
			var out := pos - center
			var distance := out.length()
			if distance < least and distance > 0.0001:
				# Back onto the sphere, without the speed that pushed it in.
				var normal := out / distance
				pos = center + normal * least
				var inward := (vel - _goal_vel[i]).dot(normal)
				if inward < 0.0:
					vel -= normal * inward
		_pos[i] = pos
		_vel[i] = vel
