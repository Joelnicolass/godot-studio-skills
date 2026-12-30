@tool
@icon("res://addons/stroke_kit/icons/stroke_style.svg")
class_name StrokeStyle
extends Resource
## How a stroke looks and moves: a claw, a sword's slash, a magic circle, a gust of wind. Give one to a Stroke3D or a
## Stroke2D. To make a new effect, duplicate a style of `addons/stroke_kit/styles/` and move its values: no code.
## Every length is in widths of the stroke (the node's `width`), so a style is the same on a knife and on a giant. What
## is at 0 (or empty) is not drawn and costs nothing.

## The most cuts of a stroke.
const MOST_CUTS := 8

# The lens: thin at both ends. Shared by every style with no `profile`.
static var _lens: CurveTexture

## Its name, for a menu or a debug label.
@export var title := ""

@export_group("Shape")
## How many lines it is made of, side by side (the claws of a hand). Together they are one width.
@export_range(1, 8) var cuts := 1:
	set(value):
		cuts = clampi(value, 1, MOST_CUTS)
		emit_changed()
## How much of its place each cut fills: 1 leaves no room between two.
@export_range(0.0, 1.0, 0.01) var thickness := 1.0:
	set(value):
		thickness = value
		emit_changed()
## How different the cuts are from each other: where each starts and ends, and how thick it is.
@export_range(0.0, 1.0, 0.01) var uneven := 0.0:
	set(value):
		uneven = value
		emit_changed()
## How thick it is from its start (left) to its end (right). Empty: a lens, thin at both ends.
@export var profile: Curve:
	set(value):
		_unlisten(profile)
		profile = value
		_listen(profile)
		_profile_ramp = null
		emit_changed()
## A crescent: at 1 its left side (as it goes) stays on the line and only the other swells; at -1, its right side.
@export_range(-1.0, 1.0, 0.01) var lean := 0.0:
	set(value):
		lean = value
		emit_changed()
## How rough its sides are, and how long each bite is.
@export_range(0.0, 1.0, 0.01) var ragged := 0.0:
	set(value):
		ragged = value
		emit_changed()
@export_range(0.05, 10.0, 0.05, "or_greater", "suffix:widths") var ragged_size := 1.0:
	set(value):
		ragged_size = maxf(value, 0.01)
		emit_changed()
## How far it wanders off the line, how long each turn is, and how sharp: 1 is a crack or a bolt, 0 a wave.
@export_range(0.0, 3.0, 0.01, "or_greater", "suffix:widths") var wander := 0.0:
	set(value):
		wander = maxf(value, 0.0)
		emit_changed()
@export_range(0.1, 10.0, 0.05, "or_greater", "suffix:widths") var wander_size := 2.0:
	set(value):
		wander_size = maxf(value, 0.05)
		emit_changed()
@export_range(0.0, 1.0, 0.01) var wander_sharp := 0.0:
	set(value):
		wander_sharp = value
		emit_changed()

@export_group("Fill")
## What is inside each cut, from its right side to its left, as it goes: the last colour is the outside of an arc drawn
## from left to right. What is transparent shows the picture. Empty: nothing.
@export var fill: Gradient:
	set(value):
		_unlisten(fill)
		fill = value
		_listen(fill)
		_fill_ramp = _ramp(fill)
		emit_changed()
## 0 paints over the picture (ink, a black gash), 1 adds light to it (energy, fire).
@export_range(0.0, 1.0, 0.01) var fill_light := 0.0:
	set(value):
		fill_light = value
		emit_changed()
@export_range(0.0, 8.0, 0.05, "or_greater") var fill_energy := 1.0:
	set(value):
		fill_energy = maxf(value, 0.0)
		emit_changed()
## Breaks the inside into hairs that run along it (a brush, the wind), and how long they are.
@export_range(0.0, 1.0, 0.01) var streaks := 0.0:
	set(value):
		streaks = value
		emit_changed()
@export_range(0.2, 30.0, 0.1, "or_greater", "suffix:widths") var streak_length := 6.0:
	set(value):
		streak_length = maxf(value, 0.05)
		emit_changed()
## How much the inside fades toward where it started.
@export_range(0.0, 1.0, 0.01) var tail_fade := 0.0:
	set(value):
		tail_fade = value
		emit_changed()

@export_group("Edge", "edge")
## The light along the sides of each cut, from its faintest (left) to its hottest (right). Empty: no edge.
@export var edge: Gradient:
	set(value):
		_unlisten(edge)
		edge = value
		_listen(edge)
		_edge_ramp = _ramp(edge)
		emit_changed()
@export_range(0.0, 8.0, 0.05, "or_greater") var edge_energy := 1.0:
	set(value):
		edge_energy = maxf(value, 0.0)
		emit_changed()
@export_range(0.001, 0.5, 0.001, "suffix:widths") var edge_width := 0.02:
	set(value):
		edge_width = maxf(value, 0.0005)
		emit_changed()
## How strong the glow around the edge is, and how far it gets.
@export_range(0.0, 1.0, 0.01) var edge_glow := 0.0:
	set(value):
		edge_glow = value
		emit_changed()
@export_range(0.01, 2.0, 0.01, "or_greater", "suffix:widths") var edge_glow_size := 0.2:
	set(value):
		edge_glow_size = maxf(value, 0.005)
		emit_changed()
## How much it flickers along the way (embers).
@export_range(0.0, 1.0, 0.01) var edge_flicker := 0.0:
	set(value):
		edge_flicker = value
		emit_changed()
## Which side it burns on: 0 both, 1 only the left as it goes (the outside of an arc drawn from left to right), -1 only
## the right.
@export_range(-1.0, 1.0, 0.01) var edge_side := 0.0:
	set(value):
		edge_side = value
		emit_changed()

@export_group("Air", "air_")
## How far to each side of the line the picture bends. With every value under it at 0 the stroke never reads the
## picture, which is the most expensive part on a phone.
@export_range(0.05, 5.0, 0.01, "or_greater", "suffix:widths") var air_reach := 0.7:
	set(value):
		air_reach = maxf(value, 0.01)
		emit_changed()
## How far the picture goes after the stroke.
@export_range(0.0, 2.0, 0.01, "or_greater", "suffix:widths") var air_drag := 0.0:
	set(value):
		air_drag = maxf(value, 0.0)
		emit_changed()
## How far it boils.
@export_range(0.0, 2.0, 0.01, "or_greater", "suffix:widths") var air_boil := 0.0:
	set(value):
		air_boil = maxf(value, 0.0)
		emit_changed()
## The strips between one cut and the next slip along the line, each its own way: a torn picture.
@export_range(0.0, 2.0, 0.01, "or_greater", "suffix:widths") var air_slip := 0.0:
	set(value):
		air_slip = maxf(value, 0.0)
		emit_changed()
## How much the picture opens to make room for each cut (1: all it is hidden by the cut shows beside it).
@export_range(0.0, 1.0, 0.01) var air_part := 0.0:
	set(value):
		air_part = value
		emit_changed()
## Smears the picture along the way it moves (1: as far as it moves), and splits its colours in that smear.
@export_range(0.0, 3.0, 0.01, "or_greater") var air_smear := 0.0:
	set(value):
		air_smear = maxf(value, 0.0)
		emit_changed()
@export_range(0.0, 1.0, 0.01) var air_fringe := 0.0:
	set(value):
		air_fringe = value
		emit_changed()

@export_group("Wave", "wave_")
## The ring that leaves from where it hits: how hard it pushes the picture (0: there is none), how far it gets and in
## how long.
@export_range(0.0, 2.0, 0.01, "or_greater", "suffix:widths") var wave_push := 0.0:
	set(value):
		wave_push = maxf(value, 0.0)
		emit_changed()
@export_range(0.5, 30.0, 0.1, "or_greater", "suffix:widths") var wave_reach := 6.0:
	set(value):
		wave_reach = maxf(value, 0.1)
		emit_changed()
@export_range(0.02, 3.0, 0.01, "or_greater", "suffix:s") var wave_time := 0.26:
	set(value):
		wave_time = maxf(value, 0.001)
		emit_changed()

@export_group("Beat")
## What sells a blow is its beat, more than its look: it arrives, it sticks for an instant, and only then does it open
## to the end and let the wave go. This is how long it takes to get to where it hits, and how it speeds up on the way.
@export_range(0.0, 3.0, 0.005, "or_greater", "suffix:s") var arrive_time := 0.06:
	set(value):
		arrive_time = maxf(value, 0.0)
		emit_changed()
@export_exp_easing var arrive_ease := 1.0:
	set(value):
		arrive_ease = value
		emit_changed()
## Where along the line it hits: 1 is its end.
@export_range(0.0, 1.0, 0.01) var hit_at := 1.0:
	set(value):
		hit_at = value
		emit_changed()
## How long it sticks there, how long it takes to go on to the end, and how long it stays open.
@export_range(0.0, 1.0, 0.005, "or_greater", "suffix:s") var stick_time := 0.0:
	set(value):
		stick_time = maxf(value, 0.0)
		emit_changed()
@export_range(0.0, 1.0, 0.005, "or_greater", "suffix:s") var follow_time := 0.0:
	set(value):
		follow_time = maxf(value, 0.0)
		emit_changed()
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var stay_time := 0.0:
	set(value):
		stay_time = maxf(value, 0.0)
		emit_changed()
## It stays open until `close()` (a magic circle, a portal's rim).
@export var stays_open := false:
	set(value):
		stays_open = value
		emit_changed()
## How long it takes to close. It closes from where it started (1) or everywhere at once (0).
@export_range(0.0, 3.0, 0.01, "or_greater", "suffix:s") var close_time := 0.25:
	set(value):
		close_time = maxf(value, 0.0)
		emit_changed()
@export_range(0.0, 1.0, 0.01) var close_from_tail := 0.7:
	set(value):
		close_from_tail = value
		emit_changed()
## Closes by falling apart (1) instead of by getting thinner (0).
@export_range(0.0, 1.0, 0.01) var dissolve := 0.0:
	set(value):
		dissolve = value
		emit_changed()
## How fast what is on it flows: the edge's flicker, the hairs, the boiling air.
@export_range(0.0, 10.0, 0.05, "or_greater") var flow := 1.0:
	set(value):
		flow = maxf(value, 0.0)
		emit_changed()
## It lasts real seconds, whatever `Engine.time_scale` is: it goes on through a hit-stop. Off: the game's seconds.
@export var real_time := true:
	set(value):
		real_time = value
		emit_changed()

var _profile_ramp: CurveTexture
var _fill_ramp: GradientTexture1D
var _edge_ramp: GradientTexture1D


## Whether it moves the picture behind it, so it has to read it.
func bends() -> bool:
	return maxf(maxf(maxf(air_drag, air_boil), maxf(air_slip, air_part)), wave_push) > 0.0


## Whether it draws anything at all.
func draws() -> bool:
	return bends() or (fill != null and fill_energy > 0.0) or (edge != null and edge_energy > 0.0)


## When it hits, when it starts to close, and when it is all over (its wave too), in seconds from the start. One that
## `stays_open` is over only after `close()`: this is how long it takes with nothing in between.
func hit_time() -> float:
	return arrive_time


func open_time() -> float:
	return arrive_time + stick_time + follow_time + stay_time


func beat_time() -> float:
	var wave_end := arrive_time + stick_time + wave_time if wave_push > 0.0 else 0.0
	return maxf(open_time() + close_time, wave_end)


## How far from the line it draws or bends anything, in widths (the wave apart).
func reach() -> float:
	var air := air_reach * 1.8 if maxf(maxf(air_drag, air_boil), air_slip) > 0.0 else 0.0
	return maxf(ink_reach(), air)


## How far from the line its cuts get, with their light and what they open in the picture.
func ink_reach() -> float:
	var body := 0.5 + wander * 1.4 + (0.25 * absf(lean) + 0.35 * ragged * thickness) / cuts
	var around := 0.0
	if edge != null:
		# Up to where its light is less than what a screen can show.
		var glow := edge_glow_size * log(maxf(edge_glow * edge_energy * 400.0, 1.0))
		around = maxf(edge_width * log(maxf(edge_energy * 400.0, 1.0)), glow)
	if air_part > 0.0:
		around = maxf(around, 1.5 * thickness / cuts * (1.0 + 0.8 * ragged) + 0.05)
	return body + around + 0.02


## Its values by the shader's names.
func uniforms() -> Dictionary[StringName, Variant]:
	return {
		&"cuts": float(cuts),
		&"thickness": thickness,
		&"uneven": uneven,
		&"profile": _profile_texture(),
		&"lean": lean,
		&"ragged": ragged,
		&"ragged_size": ragged_size,
		&"wander": wander,
		&"wander_size": wander_size,
		&"wander_sharp": wander_sharp,
		&"has_fill": fill != null and fill_energy > 0.0,
		&"fill": _fill_ramp,
		&"fill_light": fill_light,
		&"fill_energy": fill_energy,
		&"streaks": streaks,
		&"streak_length": streak_length,
		&"tail_fade": tail_fade,
		&"has_edge": edge != null and edge_energy > 0.0,
		&"edge": _edge_ramp,
		&"edge_energy": edge_energy,
		&"edge_width": edge_width,
		&"edge_glow": edge_glow,
		&"edge_glow_size": edge_glow_size,
		&"edge_flicker": edge_flicker,
		&"edge_side": edge_side,
		&"air_reach": air_reach,
		&"air_drag": air_drag,
		&"air_boil": air_boil,
		&"air_slip": air_slip,
		&"air_part": air_part,
		&"air_smear": air_smear,
		&"air_fringe": air_fringe,
		&"close_from_tail": close_from_tail,
		&"dissolve": dissolve,
		&"reach": reach(),
		&"ink_reach": ink_reach(),
	}


func _profile_texture() -> CurveTexture:
	if profile != null:
		if _profile_ramp == null:
			_profile_ramp = _curve_texture(profile)
		return _profile_ramp
	if _lens == null:
		var curve := Curve.new()
		for i in 9:
			var x := i / 8.0
			curve.add_point(Vector2(x, sin(x * PI)), cos(x * PI) * PI, cos(x * PI) * PI)
		_lens = _curve_texture(curve)
	return _lens


static func _curve_texture(curve: Curve) -> CurveTexture:
	var texture := CurveTexture.new()
	texture.texture_mode = CurveTexture.TEXTURE_MODE_RED
	texture.curve = curve
	return texture


static func _ramp(gradient: Gradient) -> GradientTexture1D:
	if gradient == null:
		return null
	var texture := GradientTexture1D.new()
	texture.width = 128
	texture.gradient = gradient
	return texture


# Moving a point of a curve or of a gradient changes the style too.
func _listen(part: Resource) -> void:
	if part != null and not part.changed.is_connected(emit_changed):
		part.changed.connect(emit_changed)


func _unlisten(part: Resource) -> void:
	if part != null and part.changed.is_connected(emit_changed):
		part.changed.disconnect(emit_changed)
