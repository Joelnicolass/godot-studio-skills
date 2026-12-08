extends "res://addons/hair_kit/tests/hair_test.gd"

## HairLocks3D under a skeleton built here: it finds exactly the chains named with its prefix (again when the bones
## change or it moves under another skeleton), makes one setting for each from its numbers, strays them as its seed
## says (an rng you give it is yours), blows its wind with gusts and tosses the locks with shake(), says what it
## found, warns when it cannot work, and keeps its settings and its external force out of the scene the editor
## saves (a scene packed some other way loads with no error).


## Each setting's stiffness, drag and gravity, in order.
func numbers_of(locks: HairLocks3D) -> Array[float]:
	var found: Array[float] = []
	for i in locks.get_setting_count():
		found.append_array([locks.get_stiffness(i), locks.get_drag(i), locks.get_gravity(i)])
	return found


## A setup that gives a HairLocks3D `seed_value` as its rng_seed.
func seeded(seed_value: int) -> Callable:
	return func(locks: HairLocks3D) -> void: locks.rng_seed = seed_value


func test_finds_the_chains() -> void:
	var locks := locks_in_tree()
	check(locks.get_setting_count() == 2, "a setting for each of the 2 locks: %d" % locks.get_setting_count())
	check(locks.get_root_bone(0) == 3 and locks.get_end_bone(0) == 6, "Hair00: Hair00.0 to Hair00.3")
	check(locks.get_root_bone(1) == 7 and locks.get_end_bone(1) == 9, "Hair01: Hair01.0 to Hair01.2")
	check(locks.found == "2 locks, 7 bones: Hair00.0 … Hair01.0", "it says so: %s" % locks.found)
	check(locks.describe() == locks.found, "describe() is what it shows")
	check(locks._get_configuration_warnings().is_empty(), "no warning: %s" % locks._get_configuration_warnings())
	var tips := true
	for i in 2:
		tips = tips and locks.is_end_bone_extended(i) and locks.get_end_bone_direction(i) == locks.tip_direction
		tips = (
			tips and near(locks.get_end_bone_length(i), HAIR_STEP, 1e-6) and locks.are_all_child_collisions_enabled(i)
		)
		tips = tips and near(locks.get_radius(i), locks.thickness_m, 1e-6)
	check(
		tips, "each tip swings past its last bone, as far as that bone from its parent; every collision; its thickness"
	)
	var curve := locks.get_stiffness_damping_curve(0)
	check(
		curve != null and near(curve.sample(0.0), 1.0) and near(curve.sample(1.0), locks.loose_tip), "loose at the tip"
	)
	locks.tip_length_m = 0.1
	locks.thickness_m = 0.03
	check(
		near(locks.get_end_bone_length(1), 0.1, 1e-6) and near(locks.get_radius(1), 0.03, 1e-6),
		"tip_length_m, thickness_m"
	)
	locks.prefix = "Tail"
	check(
		locks.get_setting_count() == 1 and locks.get_root_bone(0) == 13 and locks.get_end_bone(0) == 14,
		"Tail: its chain"
	)
	check(locks.found == "1 lock, 2 bones: Tail.0", "%s" % locks.found)
	locks.prefix = "Nope"
	check(locks.get_setting_count() == 0 and locks.found == "No locks found.", "a prefix no bone has: no lock")
	drop(locks)


func test_finds_new_bones() -> void:
	var locks := locks_in_tree()
	var skeleton := locks.get_skeleton()
	var bone := skeleton.add_bone("Hair02.0")
	skeleton.set_bone_parent(bone, skeleton.find_bone("Head"))
	locks.find_button.call()
	check(locks.get_setting_count() == 3 and locks.get_root_bone(2) == bone, "Find locks: the new lock too")
	check(locks.found.begins_with("3 locks, 8 bones"), "%s" % locks.found)
	drop(locks)


func test_moves_to_another_skeleton() -> void:
	# It finds the locks when it enters the tree: also under another skeleton.
	var locks := locks_in_tree()
	var other := locks_in_tree(
		Callable(), [["Root", ""], ["Head", "Root"], ["HairA.0", "Head"], ["HairB.0", "Head"], ["HairC.0", "Head"]]
	)
	var there := other.get_skeleton()
	var first_holder := locks.get_skeleton().get_parent()
	logged_errors()
	locks.reparent(there)
	check(locks.get_setting_count() == 3, "it found the other skeleton's 3 locks: %d" % locks.get_setting_count())
	await frames(2)
	check(locks.get_skeleton() == there, "it moved")
	check(locks.found.begins_with("3 locks"), "and says so: %s" % locks.found)
	check(logged_errors() <= 0, "no old bone, no one-bone lock, logs an error on the way")
	var before := numbers_of(locks)
	there.remove_child(locks)
	check(locks.get_setting_count() == 0, "out of the tree, no settings")
	there.add_child(locks)
	check(numbers_of(locks) == before, "back under the same skeleton, the same settings")
	drop(other)
	first_holder.free()


func test_numbers_per_lock() -> void:
	var even := locks_in_tree(func(locks: HairLocks3D) -> void: locks.variation = 0.0)
	var same := true
	for i in even.get_setting_count():
		# Kept as 32-bit floats.
		same = same and near(even.get_stiffness(i), even.stiffness, 1e-6) and near(even.get_drag(i), even.drag, 1e-6)
		same = same and near(even.get_gravity(i), even.gravity, 1e-6)
	check(same, "variation 0: every lock as the numbers")
	drop(even)
	var strayed := locks_in_tree(
		func(locks: HairLocks3D) -> void:
			locks.variation = 0.5
			locks.rng_seed = 3
	)
	var inside := true
	for i in strayed.get_setting_count():
		inside = inside and strayed.get_stiffness(i) >= strayed.stiffness * 0.5 - 1e-6
		inside = inside and strayed.get_stiffness(i) <= strayed.stiffness * 1.5 + 1e-6
		inside = inside and strayed.get_drag(i) >= 0.0 and strayed.get_drag(i) <= 1.0
		inside = inside and strayed.get_gravity(i) >= strayed.gravity * 0.5 - 1e-6
	var numbers := numbers_of(strayed)
	check(inside, "variation 0.5: up to half again or half as much: %s" % [numbers])
	check(numbers[0] != numbers[3] and numbers[1] != numbers[4] and numbers[2] != numbers[5], "each lock its own")
	check(numbers[0] != strayed.stiffness and numbers[2] != strayed.gravity, "strayed from the numbers")
	var state := strayed.rng.state
	strayed.stiffness = strayed.stiffness * 2.0
	strayed.drag = 0.1
	strayed.gravity = 1.0
	var tuned := numbers_of(strayed)
	check(near(tuned[0], numbers[0] * 2.0, 1e-5) and near(tuned[3], numbers[3] * 2.0, 1e-5), "tuning keeps the strays")
	check(strayed.rng.state == state, "and draws nothing")
	strayed.variation = 0.0
	check(near(strayed.get_gravity(0), 1.0) and near(strayed.get_gravity(1), 1.0), "variation 0 again: all alike")
	drop(strayed)


func test_seeds() -> void:
	var one := locks_in_tree(seeded(7))
	var again := locks_in_tree(seeded(7))
	var other := locks_in_tree(seeded(8))
	var own := locks_in_tree(seeded(0))
	var own_too := locks_in_tree(seeded(0))
	check(numbers_of(one) == numbers_of(again), "the same seed, the same strays")
	check(numbers_of(one) != numbers_of(other), "another seed, others")
	check(numbers_of(own) != numbers_of(own_too) and numbers_of(own) != numbers_of(one), "0: a seed of its own")
	var first := numbers_of(one)
	var own_first := numbers_of(own)
	one.find_locks()
	own.find_locks()
	check(numbers_of(one) == first, "found again, the same strays: %s" % [numbers_of(one)])
	check(numbers_of(own) == own_first, "also with a seed of its own")
	other.rng_seed = 7
	check(numbers_of(other) == numbers_of(one), "changing the seed draws the strays again")
	var game := rng_of(7)
	own.rng = game
	check(own.rng == game and numbers_of(own) == numbers_of(one), "an rng it is given: its strays drawn from it")
	var state := game.state
	var before := numbers_of(own)
	own.rng_seed = 99
	check(own.rng == game and game.state == state, "rng_seed leaves an rng it was given alone")
	check(numbers_of(own) == before, "and its strays")
	var ninety_nine := locks_in_tree(seeded(99))
	own.rng = null
	check(own.rng != game and own.rng != null, "null: its own rng again")
	check(numbers_of(own) == numbers_of(ninety_nine), "made from rng_seed")
	for locks: HairLocks3D in [one, again, other, own, own_too, ninety_nine]:
		drop(locks)


func test_wind() -> void:
	var steady := locks_in_tree(func(locks: HairLocks3D) -> void: locks.gust = 0.0)
	steady.wind = Vector3(2.0, 0.0, 0.5)
	check(steady.is_processing(), "the wind starts it")
	steady._process(DT)
	check(
		near_v(steady.external_force, Vector3(2.0, 0.0, 0.5)),
		"steady: the wind is the force: %s" % steady.external_force
	)
	steady.wind = Vector3.ZERO
	steady._process(DT)
	check(steady.external_force == Vector3.ZERO and not steady.is_processing(), "no wind: no force, and it rests")
	drop(steady)
	var gusty := func(locks: HairLocks3D) -> void:
		locks.gust = 0.5
		locks.gust_hz = 0.4
		locks.rng_seed = 4
	var one := locks_in_tree(gusty)
	var twin := locks_in_tree(gusty)
	one.wind = Vector3(2.0, 0.0, 0.0)
	twin.wind = Vector3(2.0, 0.0, 0.0)
	var low := INF
	var high := 0.0
	var along := true
	var same := true
	for frame in 240:
		one._process(DT)
		twin._process(DT)
		var force := one.external_force
		low = minf(low, force.x)
		high = maxf(high, force.x)
		along = along and near(force.y, 0.0, 1e-6) and near(force.z, 0.0, 1e-6)
		same = same and force == twin.external_force
	check(along, "it blows the wind's way")
	check(low >= 1.0 - 1e-5 and high <= 3.0 + 1e-5, "gust 0.5: between half and half again: %.2f to %.2f" % [low, high])
	check(high - low > 0.6, "and it does gust: %.2f to %.2f" % [low, high])
	check(same, "the same seed, the same gusts")
	drop(one)
	drop(twin)


func test_shake() -> void:
	var locks := locks_in_tree(seeded(3))
	var twin := locks_in_tree(seeded(3))
	locks.set_process(false)
	locks.shake()
	twin.shake(2.0)
	check(locks.is_processing(), "a shake starts it")
	locks._process(DT)
	twin._process(DT)
	var toss := locks.external_force
	check(near(toss.length(), 6.0 * exp(-DT / 0.12), 1e-3), "a firm toss: %s" % toss)
	check(toss.y > 0.0, "up, as a shake of the head tosses: %s" % toss)
	check(near_v(twin.external_force, toss * 2.0, 1e-4), "strength 2: twice as hard: %s" % twin.external_force)
	var last := toss.length()
	var falling := true
	for frame in 150:
		locks._process(DT)
		falling = falling and locks.external_force.length() <= last
		last = locks.external_force.length()
	check(falling, "it dies away")
	check(locks.external_force == Vector3.ZERO and not locks.is_processing(), "to nothing, and it rests")
	locks.wind = Vector3(1.0, 0.0, 0.0)
	locks.gust = 0.0
	locks.shake()
	locks._process(DT)
	var both := locks.external_force
	check(near((both - Vector3(1.0, 0.0, 0.0)).length(), 6.0 * exp(-DT / 0.12), 1e-3), "on top of the wind: %s" % both)
	drop(locks)
	drop(twin)


func test_warnings() -> void:
	var holder := Node3D.new()
	var plain := Node3D.new()
	holder.add_child(plain)
	var locks := HairLocks3D.new()
	plain.add_child(locks)
	tree.root.add_child(holder)
	var warnings := locks._get_configuration_warnings()
	check(warnings.size() == 1 and warnings[0].contains("Skeleton3D"), "not under a skeleton: %s" % warnings)
	check(locks.get_setting_count() == 0 and locks.describe() == "No locks found.", "and nothing found")
	holder.free()
	var bare := locks_in_tree(func(node: HairLocks3D) -> void: node.prefix = "Fringe")
	warnings = bare._get_configuration_warnings()
	check(warnings.size() == 1 and warnings[0].contains("«Fringe»"), "no chain with the prefix: %s" % warnings)
	drop(bare)


func test_settings_are_not_saved() -> void:
	var locks := locks_in_tree()
	var skeleton := locks.get_skeleton()
	var holder := skeleton.get_parent()
	skeleton.owner = holder
	locks.owner = holder
	# The node's own: the count and the force are neither saved nor shown, what it found is not saved.
	# The settings (settings/N/...) are the native class's own list; the kit's inspector hides them.
	var shown: Array[String] = []
	var settings := 0
	for property in locks.get_property_list():
		var name: String = property["name"]
		if name.begins_with("settings/"):
			settings += 1
		elif name == "setting_count" or name == "external_force" or name == "found":
			# Their count is kept only when the settings are (a scene packed with them loads with no error).
			var usage: int = property["usage"]
			var kept := {
				"found": PROPERTY_USAGE_STORAGE,
				"setting_count": PROPERTY_USAGE_EDITOR,
				"external_force": PROPERTY_USAGE_STORAGE | PROPERTY_USAGE_EDITOR,
			}
			if usage & (kept[name] as int):
				shown.append(name)
	check(settings > 10, "the settings are there: %d properties" % settings)
	check(shown.is_empty(), "made from the numbers, neither saved nor shown: %s" % [shown])
	# Saved from the editor, which sends the scene these two notifications around the save.
	var before := numbers_of(locks)
	holder.propagate_notification(Node.NOTIFICATION_EDITOR_PRE_SAVE)
	var packed := PackedScene.new()
	check(packed.pack(holder) == OK, "it packs")
	holder.propagate_notification(Node.NOTIFICATION_EDITOR_POST_SAVE)
	var saved := _settings_in(packed)
	check(saved.is_empty(), "the saved scene holds none of them: %d, %s" % [saved.size(), saved.slice(0, 3)])
	check(numbers_of(locks) == before, "after the save, the same settings again: %s" % [numbers_of(locks)])
	logged_errors()
	var loaded := packed.instantiate()
	tree.root.add_child(loaded)
	var errors_logged := logged_errors()
	var again := loaded.get_node("Skeleton3D/HairLocks3D") as HairLocks3D
	check(again != null and again.get_setting_count() == 2, "loaded, it finds its 2 locks again")
	check(errors_logged <= 0, "with no error: %d" % errors_logged)
	loaded.free()
	# Packed some other way (in a game), the scene holds them and their count: loaded, they are made again.
	var raw := PackedScene.new()
	raw.pack(holder)
	check(not _settings_in(raw).is_empty(), "packed with no save, the settings are in it")
	logged_errors()
	loaded = raw.instantiate()
	tree.root.add_child(loaded)
	errors_logged = logged_errors()
	again = loaded.get_node("Skeleton3D/HairLocks3D") as HairLocks3D
	check(again != null and again.get_setting_count() == 2, "loaded, it makes its own for its 2 locks")
	check(errors_logged <= 0, "with no error: %d" % errors_logged)
	loaded.free()
	drop(locks)


# The settings' (and their count's, and the force's) property names a packed scene holds.
func _settings_in(packed: PackedScene) -> Array[String]:
	var state := packed.get_state()
	var saved: Array[String] = []
	for node in state.get_node_count():
		for i in state.get_node_property_count(node):
			var name := String(state.get_node_property_name(node, i))
			if name == "setting_count" or name.begins_with("settings/") or name == "external_force":
				saved.append(name)
	return saved
