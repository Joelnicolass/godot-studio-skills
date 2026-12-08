extends "res://addons/hair_kit/tests/hair_test.gd"

## HairLockSet, the core: the locks are the chains of bones whose names begin with the prefix, each from a bone whose
## parent's does not, down through its children (a fork starts another lock), sorted by name, whatever order the
## bones come in; each lock's strays are drawn once from the rng it is given and scale its numbers by `variation`.

# Bone names and their parents, in a scrambled order: locks Hair2 (forking at Hair2.1) and Hair10, a loose one at the
# top, and a body whose names hold "Hair" without beginning with it.
const NAMES := [
	"Root",  # 0
	"Head",  # 1
	"Hair10.0",  # 2
	"Hair2.0",  # 3
	"Hair2.1",  # 4
	"Arm",  # 5
	"Hair10.1",  # 6
	"Hair2.2",  # 7
	"ArmHair.0",  # 8
	"Hair10.2",  # 9
	"Hand",  # 10
	"Hair2.2b",  # 11
	"HairLoose",  # 12
]
const PARENTS := [-1, 0, 1, 1, 3, 0, 2, 4, 5, 6, 5, 4, -1]


func _names() -> PackedStringArray:
	return PackedStringArray(NAMES)


func _parents() -> PackedInt32Array:
	return PackedInt32Array(PARENTS)


func test_finds_the_chains() -> void:
	var locks := HairLockSet.new()
	var found := locks.find(_names(), _parents(), "Hair", null)
	check(found == 4 and locks.count() == 4, "4 locks: %d" % found)
	var chains: Array[PackedInt32Array] = [
		PackedInt32Array([3, 4, 7]),
		PackedInt32Array([11]),
		PackedInt32Array([2, 6, 9]),
		PackedInt32Array([12]),
	]
	check(locks.chains == chains, "each from its root to its tip, a fork its own lock, by name: %s" % [locks.chains])
	check(
		locks.names == PackedStringArray(["Hair2.0", "Hair2.2b", "Hair10.0", "HairLoose"]),
		"named by their roots, in natural order: %s" % locks.names
	)
	check(locks.find(_names(), _parents(), "Arm", null) == 1, "another prefix, other locks")
	check(
		locks.chains == ([PackedInt32Array([5, 8])] as Array[PackedInt32Array]),
		"Arm and ArmHair.0: %s" % [locks.chains]
	)
	check(locks.find(_names(), _parents(), "", null) == 0 and locks.names.is_empty(), "no prefix: no lock")
	check(locks.find(_names(), _parents(), "Tail", null) == 0 and locks.chains.is_empty(), "none begins so: none")
	check(locks.find(_names(), PackedInt32Array(), "Hair", null) == 8, "no parents: every hair bone its own lock")


func test_finds_in_a_skeleton() -> void:
	var skeleton := skeleton_with()
	var locks := HairLockSet.new()
	check(locks.find_in(skeleton, "Hair", null) == 2, "the skeleton's two locks")
	check(
		locks.chains == ([PackedInt32Array([3, 4, 5, 6]), PackedInt32Array([7, 8, 9])] as Array[PackedInt32Array]),
		"%s" % [locks.chains]
	)
	check(locks.find_in(null, "Hair", null) == 0 and locks.count() == 0, "no skeleton: none")
	skeleton.free()


func test_strays() -> void:
	var locks := HairLockSet.new()
	locks.find(_names(), _parents(), "Hair", null)
	var alike := true
	for lock in locks.count():
		for what: int in HairLockSet.Stray.values():
			alike = alike and locks.number(lock, what as HairLockSet.Stray, 0.8, 0.5) == 0.8
	check(alike, "no rng: every lock as the base")
	var rng := rng_of(21)
	locks.find(_names(), _parents(), "Hair", rng)
	var numbers: Array[float] = []
	var inside := true
	for lock in locks.count():
		for what: int in HairLockSet.Stray.values():
			check(
				locks.number(lock, what as HairLockSet.Stray, 0.8, 0.0) == 0.8,
				"variation 0: lock %d as the base" % lock
			)
			var strayed := locks.number(lock, what as HairLockSet.Stray, 0.8, 0.5)
			numbers.append(strayed)
			inside = inside and strayed >= 0.4 - 1e-6 and strayed <= 1.2 + 1e-6
	check(inside, "variation 0.5: half again or half as much at most: %s" % [numbers])
	var kinds := {}
	for value in numbers:
		kinds[snappedf(value, 1e-5)] = true
	check(
		kinds.size() == numbers.size(), "each lock and each number its own: %d of %d" % [kinds.size(), numbers.size()]
	)
	var state := rng.state
	locks.number(0, HairLockSet.Stray.DRAG, 1.0, 0.9)
	check(rng.state == state, "the numbers draw nothing more")
	var drawn := rng_of(21)
	for i in locks.count() * HairLockSet.Stray.size():
		drawn.randf_range(-1.0, 1.0)
	check(drawn.state == state, "the strays: drawn once, %d a lock" % HairLockSet.Stray.size())
	check(locks.number(99, HairLockSet.Stray.GRAVITY, 0.4, 0.5) == 0.4, "a lock it does not have: the base")
	check(locks.number(-1, HairLockSet.Stray.STIFFNESS, 0.4, 0.5) == 0.4, "nor a negative one")


func test_same_seed_same_strays() -> void:
	var one := HairLockSet.new()
	var again := HairLockSet.new()
	var other := HairLockSet.new()
	one.find(_names(), _parents(), "Hair", rng_of(5))
	again.find(_names(), _parents(), "Hair", rng_of(5))
	other.find(_names(), _parents(), "Hair", rng_of(6))
	var same := true
	var differ := false
	for lock in one.count():
		var mine := one.number(lock, HairLockSet.Stray.STIFFNESS, 1.0, 0.5)
		same = same and mine == again.number(lock, HairLockSet.Stray.STIFFNESS, 1.0, 0.5)
		differ = differ or mine != other.number(lock, HairLockSet.Stray.STIFFNESS, 1.0, 0.5)
	check(same, "the same seed, the same strays")
	check(differ, "another seed, others")
