extends RefCounted

## Test game for moves that come as plain JSON: parameters of the types JSON does not have.

## What the last move got, in order.
var got: Array = []


func do_move(_seat: int, cell: Vector2i, to: Vector3, tint: Color, steps: int) -> void:
	got = [cell, to, tint, steps]


func do_path(_seat: int, cells: Array[Vector2i]) -> void:
	got = [cells]


func do_counts(_seat: int, counts: Dictionary[int, float]) -> void:
	got = [counts]


func do_aim(_seat: int, at: Vector2, zone: Vector4i) -> void:
	got = [at, zone]


func do_any(_seat: int, thing) -> void:
	got = [thing]


func do_more(
	_seat: int, block: Vector3i, area: Vector4, tags: Array[StringName], weights: Dictionary[float, StringName]
) -> void:
	got = [block, area, tags, weights]


func do_named(_seat: int, by_name: Dictionary[StringName, int]) -> void:
	got = [by_name]


func do_rest(_seat: int, first: int, ...rest: Array) -> void:
	got = [first, rest]
