extends Node3D

## HairKit's minimal example: a chibi with long hair, brows and lashes, laid as hair cards by the kit's
## Blender script (blender/hair_cards.py), its locks swinging on a HairLocks3D that keeps them out of
## the head, the neck, the arms and the body. It looks around by itself; 1 to 5 change the look; a click
## shakes the hair; W blows wind; T stops and starts the looking around.

## Each look: its name, the hair's material and the brows' and lashes' (the kit's presets).
const LOOKS := [
	["Cards: Kajiya-Kay, as games draw hair", "cards_brown", "cards_soft_face"],
	["Physical: brown, from its melanin", "physical_brown", "physical_soft_face"],
	["Physical: blonde", "physical_blonde", "physical_soft_face"],
	["Physical: salt and pepper", "physical_salt_pepper", "physical_soft_face"],
	["Toon: cel shade and an angel ring", "toon_cards", "toon_face"],
]
const MATERIALS := "res://addons/hair_kit/presets/materials/%s.tres"

## The head turns and nods by itself.
@export var look_around := true
## The wind W blows (m/s, in the world).
@export var wind := Vector3(1.5, 0.0, 0.6)

var _time := 0.0
var _head := -1
var _look := 0

@onready var _skeleton: Skeleton3D = $Chibi/Rig/Skeleton3D
@onready var _locks: HairLocks3D = $Chibi/Rig/Skeleton3D/HairLocks3D
@onready var _hair: MeshInstance3D = $Chibi/Rig/Skeleton3D/Hair
@onready var _brows: MeshInstance3D = $Chibi/Rig/Skeleton3D/Brows
@onready var _lashes: MeshInstance3D = $Chibi/Rig/Skeleton3D/Lashes
@onready var _light: Node3D = $LightTurn
@onready var _label: Label = $Overlay/Label


func _ready() -> void:
	_head = _skeleton.find_bone("Head")
	show_look(0)


func _process(delta: float) -> void:
	_time += delta
	_light.rotation.y = _time * 0.35
	if look_around and _head >= 0:
		var turn := Quaternion(Vector3.UP, sin(_time * 0.9) * 0.75) * Quaternion(Vector3.RIGHT, sin(_time * 1.4) * 0.15)
		_skeleton.set_bone_pose_rotation(_head, _skeleton.get_bone_rest(_head).basis.get_rotation_quaternion() * turn)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		if key.keycode >= KEY_1 and key.keycode < KEY_1 + LOOKS.size():
			show_look(key.keycode - KEY_1)
		elif key.keycode == KEY_W:
			_locks.wind = Vector3.ZERO if _locks.wind != Vector3.ZERO else wind
			show_look(_look)
		elif key.keycode == KEY_T:
			look_around = not look_around
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_locks.shake()


## Puts on look `index` of LOOKS.
func show_look(index: int) -> void:
	_look = index
	var look: Array = LOOKS[index]
	_hair.material_override = load(MATERIALS % look[1]) as Material
	_brows.material_override = load(MATERIALS % look[2]) as Material
	_lashes.material_override = _brows.material_override
	var blowing := "on" if _locks.wind != Vector3.ZERO else "off"
	_label.text = (
		"%d. %s\n1-5 looks · click: shake · W: wind (%s) · T: look around · %d locks"
		% [index + 1, look[0], blowing, _locks.locks.count()]
	)
