class_name SnapShut
extends Resource
## How something snaps shut: it opens a little to gather itself, closes faster and faster, goes past and trembles.
## Copy it into the game. In the effect's scene, a new SnapShut in the inspector holds its numbers:
##
##     @export var snap: SnapShut
##     var _time_s := 0.0
##
##     func play() -> void:
##         _time_s = 0.0
##         set_process(true)  # Off in _ready().
##
##     func _process(delta: float) -> void:
##         var before := _time_s
##         _time_s += delta
##         scale = Vector3.ONE * lerpf(open_scale, shut_scale, snap.at(_time_s))
##         if snap.hits_between(before, _time_s):
##             _hit()  # Glow, sparks, warp, colour and what the other one does: all in this one frame.
##
## Something that gets into a place (a hand, a weapon), or that ends up very small, must not go past: `overshoot` at 0,
## and whoever takes it trembles, with `tremble_at()`.

@export_group("Anticipation")
## How long it gathers itself. 0: it closes right away.
@export_range(0.0, 2.0, 0.01, "suffix:s") var gather_s := 0.16
## How much it opens meanwhile, as a share of the way it has to go. Something that begins close to shut has little way
## to go, and needs more: up to 0.5.
@export_range(0.0, 1.0, 0.01) var gather := 0.12

@export_group("Hit")
## How long it takes to close, and to go as far past as `overshoot` says.
@export_range(0.0, 1.0, 0.01, "suffix:s") var travel_s := 0.13

@export_group("Settling")
## How far past shut it goes, as a share of the way. Over 0.1 or so it reads as growing back.
@export_range(0.0, 1.0, 0.01) var overshoot := 0.05
## How soon the trembling dies: at 8, little is left after half a second.
@export_range(0.5, 30.0, 0.1) var calm := 8.0
## How fast it trembles, in radians per second.
@export_range(0.0, 90.0, 0.5) var tremble := 30.0


## How shut it is `seconds` after it began: 0 is open and 1 is shut. Under 0 it is gathering itself, over 1 it went
## past, so use it where a value out of 0 to 1 is fine (`lerpf`, not `Color.lerp`).
func at(seconds: float) -> float:
	if seconds <= 0.0:
		return 0.0
	if seconds < gather_s:
		return -gather * sin(PI * 0.5 * seconds / gather_s)
	var travelled := seconds - gather_s
	if travelled < travel_s:
		return lerpf(-_opened(), 1.0 + overshoot, pow(travelled / travel_s, 3.0))
	return 1.0 + overshoot * _dying(travelled - travel_s)


## When it hits, in seconds from the beginning: as it gets to 1, a little before the farthest it goes.
func hits_at() -> float:
	var opened := _opened()
	return gather_s + travel_s * pow((1.0 + opened) / (1.0 + opened + overshoot), 1.0 / 3.0)


## Whether it hit between two frames: true once, however long the frame was.
func hits_between(before_s: float, now_s: float) -> bool:
	return before_s <= hits_at() and now_s > hits_at()


## The trembling of whoever takes the hit: 0 before it, 1 on it, and then to both sides, less and less.
func tremble_at(seconds: float) -> float:
	return _dying(seconds - hits_at()) if seconds >= hits_at() else 0.0


func _opened() -> float:
	return gather if gather_s > 0.0 else 0.0


func _dying(after_s: float) -> float:
	return exp(-after_s * calm) * cos(after_s * tremble)
