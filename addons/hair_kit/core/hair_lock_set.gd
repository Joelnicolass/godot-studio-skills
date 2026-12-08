class_name HairLockSet
extends RefCounted

## The locks of a head of hair, as plain data: chains of bones that swing on their own, found in a
## skeleton's bone names and parents, and the numbers of each lock. A lock starts at a bone whose name
## begins with the prefix while its parent's does not (a bone of the head), and runs down through the
## child whose name also begins with it; where a lock forks, each other child starts a lock of its
## own. Any naming works: Hair07.0, Hair07.1… from the kit's Blender script, hair_L_01, hair_L_02…
## from another app, or bones made in Godot. Each lock strays a little from the others (stiffer or
## looser, lighter or heavier), drawn once from the RandomNumberGenerator it is given, so tuning the
## numbers never draws again.

## What each lock's stray scales.
enum Stray { STIFFNESS, DRAG, GRAVITY }

## Each lock's bones, from its root to its tip.
var chains: Array[PackedInt32Array] = []
## Each lock's name: its root bone's.
var names := PackedStringArray()
# Each lock's strays, one for each Stray, between -1 and 1.
var _strays := PackedFloat32Array()


## Finds the locks among `bone_names` (whose parents are `bone_parents`, -1 for none) that begin with
## `prefix`, sorted by name, and draws each one's strays from `rng` (none: every lock alike). Returns
## how many it found.
func find(
	bone_names: PackedStringArray, bone_parents: PackedInt32Array, prefix: String, rng: RandomNumberGenerator
) -> int:
	chains.clear()
	names = PackedStringArray()
	_strays = PackedFloat32Array()
	if prefix.is_empty():
		return 0
	# Each bone's children (typed arrays: appended to in place, not copied).
	var children: Dictionary[int, Array] = {}
	for bone in bone_names.size():
		var parent := bone_parents[bone] if bone < bone_parents.size() else -1
		if not children.has(parent):
			children[parent] = [] as Array[int]
		children[parent].append(bone)
	var hair := func(bone: int) -> bool: return bone >= 0 and bone_names[bone].begins_with(prefix)
	var roots: Array[int] = []
	for bone in bone_names.size():
		var parent := bone_parents[bone] if bone < bone_parents.size() else -1
		if hair.call(bone) and not hair.call(parent):
			roots.append(bone)
	var found: Array[PackedInt32Array] = []
	while not roots.is_empty():
		var bone: int = roots.pop_front()
		var chain := PackedInt32Array([bone])
		while true:
			var next := -1
			var hairy: Array[int] = []
			for child: int in children.get(bone, []):
				if hair.call(child):
					hairy.append(child)
			hairy.sort_custom(func(a: int, b: int) -> bool: return bone_names[a].naturalnocasecmp_to(bone_names[b]) < 0)
			for child in hairy:
				if next < 0:
					next = child
				else:
					roots.append(child)
			if next < 0:
				break
			chain.append(next)
			bone = next
		found.append(chain)
	found.sort_custom(
		func(a: PackedInt32Array, b: PackedInt32Array) -> bool:
			return bone_names[a[0]].naturalnocasecmp_to(bone_names[b[0]]) < 0
	)
	chains = found
	for chain in chains:
		names.append(bone_names[chain[0]])
		for what in Stray.size():
			_strays.append(rng.randf_range(-1.0, 1.0) if rng != null else 0.0)
	return chains.size()


## Finds the locks in `skeleton` (see `find`).
func find_in(skeleton: Skeleton3D, prefix: String, rng: RandomNumberGenerator) -> int:
	if skeleton == null:
		return find(PackedStringArray(), PackedInt32Array(), prefix, rng)
	var bone_names := PackedStringArray()
	var bone_parents := PackedInt32Array()
	for bone in skeleton.get_bone_count():
		bone_names.append(skeleton.get_bone_name(bone))
		bone_parents.append(skeleton.get_bone_parent(bone))
	return find(bone_names, bone_parents, prefix, rng)


## How many locks it found.
func count() -> int:
	return chains.size()


## `base` for lock `lock`, strayed by up to `variation` of itself (0: as base; 0.5: half again or half
## as much) the way the lock strays in `what` (a Stray).
func number(lock: int, what: Stray, base: float, variation: float) -> float:
	var index := lock * Stray.size() + what
	if index < 0 or index >= _strays.size():
		return base
	return base * (1.0 + variation * _strays[index])
