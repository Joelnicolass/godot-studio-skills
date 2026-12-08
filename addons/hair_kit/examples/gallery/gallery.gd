extends Node3D

## HairKit's gallery: the kit's looks side by side. Four chibis' hair laid by the kit's Blender script
## (a bob with bangs, a ponytail, an afro, a braid) in its card, physical and toon materials; fur
## grown by HairShells3D on a skinned chibi (a teddy) and on balls; cards made in Godot by
## HairCardMesh, an outlined toon spike among them. ← and → (or 1 to 7) go from one to the next; a
## click shakes the hair; W blows wind.

## Each stop: the node the camera looks at and what it shows.
const STOPS := [
	["BobBangs", "Bob and bangs: cards, black (Kajiya-Kay)"],
	["Ponytail", "Ponytail: physical, ginger (all pheomelanin)"],
	["Afro", "Afro: physical, coily strands, stiff (no locks)"],
	["Braid", "Braid: physical, a braid atlas on a tube of cards"],
	["Toon", "Toon: cel shade and an angel ring, on toon skin"],
	["Fur", "Fur shells: a teddy (short, on a skinned body); long, stubble, velvet"],
	["Cards", "HairCardMesh: flat, folded, tube, crossed, curled; a toon spike with its outline"],
]

## The wind W blows (m/s, in the world).
@export var wind := Vector3(1.5, 0.0, 0.6)

var _time := 0.0
var _stop := 0
var _blowing := false
var _heads: Array[Skeleton3D] = []
var _head_bones: Array[int] = []
var _locks: Array[HairLocks3D] = []

@onready var _camera: Camera3D = $Camera3D
@onready var _light: Node3D = $LightTurn
@onready var _fur: Node3D = $Fur
@onready var _cards: Node3D = $Cards
@onready var _label: Label = $Overlay/Label


func _ready() -> void:
	for stop: Array in STOPS:
		var skeleton := get_node(String(stop[0])).get_node_or_null("Rig/Skeleton3D") as Skeleton3D
		if skeleton != null:
			_heads.append(skeleton)
			_head_bones.append(skeleton.find_bone("Head"))
			var locks := skeleton.get_node_or_null("HairLocks3D") as HairLocks3D
			if locks != null:
				_locks.append(locks)
	show_stop(0)


func _process(delta: float) -> void:
	_time += delta
	_light.rotation.y = _time * 0.35
	var target := (get_node(String(STOPS[_stop][0])) as Node3D).position.x
	_camera.position.x = lerpf(_camera.position.x, target, 1.0 - exp(-delta * 6.0))
	# The heads look around, each at its own pace.
	for i in _heads.size():
		var skeleton := _heads[i]
		var head := _head_bones[i]
		var t := _time + i * 1.7
		var turn := Quaternion(Vector3.UP, sin(t * 0.9) * 0.75) * Quaternion(Vector3.RIGHT, sin(t * 1.4) * 0.15)
		skeleton.set_bone_pose_rotation(head, skeleton.get_bone_rest(head).basis.get_rotation_quaternion() * turn)
	for ball in _fur.get_children():
		(ball as Node3D).rotation.y = _time * 0.4
	for card in _cards.get_children():
		(card as Node3D).rotation.y = _time * 0.5


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		if key.keycode >= KEY_1 and key.keycode < KEY_1 + STOPS.size():
			show_stop(key.keycode - KEY_1)
		elif key.keycode == KEY_RIGHT:
			show_stop((_stop + 1) % STOPS.size())
		elif key.keycode == KEY_LEFT:
			show_stop((_stop + STOPS.size() - 1) % STOPS.size())
		elif key.keycode == KEY_W:
			_blowing = not _blowing
			for locks in _locks:
				locks.wind = wind if _blowing else Vector3.ZERO
			show_stop(_stop)
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		for locks in _locks:
			locks.shake()


## Moves the camera to stop `index` of STOPS.
func show_stop(index: int) -> void:
	_stop = index
	_label.text = (
		"%d. %s\n← → or 1-7 · click: shake · W: wind (%s)" % [index + 1, STOPS[index][1], "on" if _blowing else "off"]
	)
