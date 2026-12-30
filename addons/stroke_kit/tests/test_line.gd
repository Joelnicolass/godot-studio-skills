extends "res://addons/stroke_kit/tests/stroke_test.gd"

## The line a stroke is drawn on: from a curve, between two places, or behind something that moves.


func test_of_a_curve() -> void:
	var straight := StrokeLine.of_curve_3d(StrokeShapes.arc(2.0, 0.0))
	check(near(straight.length(), 2.0), "a straight one is as long as it is (%s)" % straight.length())
	check(straight.places.size() < 6, "with few places: it does not turn (%d)" % straight.places.size())
	var arc := StrokeLine.of_curve_3d(StrokeShapes.arc(2.0, 0.25))
	check(arc.places.size() > 8 and arc.places.size() <= StrokeLine.MOST, "one that turns has more")
	check(near(arc.at(0.5).y, 0.5, 0.005), "it bulges by 0.25 of its length (%s)" % arc.at(0.5))
	check(arc.at(0.0).is_equal_approx(Vector3(-1, 0, 0)) and arc.at(1.0).is_equal_approx(Vector3(1, 0, 0)), "its ends")
	check(not arc.loops, "it has two ends")
	check(StrokeLine.of_curve_3d(null).is_empty() and StrokeLine.of_curve_3d(Curve3D.new()).is_empty(), "no curve")


func test_corners_stay() -> void:
	var line := StrokeLine.of_curve_3d(StrokeShapes.zigzag(2.0, 0.5, 3))
	check(line.places.size() == 5, "a zigzag is its five points (%d)" % line.places.size())


func test_a_circle_has_no_ends() -> void:
	var line := StrokeLine.of_curve_3d(StrokeShapes.circle(1.0))
	check(line.loops, "its end is its start")
	check(near(line.length(), TAU, 0.02), "as long as a circle (%s)" % line.length())
	check(near(line.at(0.37).length(), 1.0, 0.003), "and round")


func test_never_too_many() -> void:
	var curve := Curve3D.new()
	for i in 200:
		curve.add_point(Vector3(i * 0.1, sin(i * 1.7), cos(i * 0.9)))
	check(StrokeLine.of_curve_3d(curve).places.size() <= StrokeLine.MOST, "a line of 200 points still fits")


func test_two_points_on_the_same_place() -> void:
	var line := StrokeLine.through(PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.RIGHT, Vector3.RIGHT]))
	check(line.places.size() == 2, "count once")
	check(StrokeLine.through(PackedVector3Array([Vector3.ONE, Vector3.ONE])).is_empty(), "a point is no line")


func test_between() -> void:
	var line := StrokeLine.of_curve_3d(StrokeShapes.arc(2.0, 0.25))
	var from := Vector3(1, 2, -3)
	var to := Vector3(4, 0, -5)
	var eye := Vector3(0, 1, 6)
	var put := line.between(from, to, eye)
	var there := line.moved(put)
	check(there.at(0.0).is_equal_approx(from) and there.at(1.0).is_equal_approx(to), "it joins them")
	var middle := (from + to) * 0.5
	var bulge := there.at(0.5) - middle
	check(near(bulge.length(), from.distance_to(to) * 0.25, 0.02), "with its shape")
	check(absf(bulge.normalized().dot((eye - middle).normalized())) < 0.3, "drawn facing the eye, not edge on")
	check(put.basis.determinant() > 0.0, "and not mirrored")
	var away := line.moved(line.between(from, from + (eye - from) * 0.5, eye))
	check(away.at(1.0).is_equal_approx(from + (eye - from) * 0.5), "straight at the eye too")


func test_between_with_no_way() -> void:
	var circle := StrokeLine.of_curve_3d(StrokeShapes.circle(1.0))
	var put := circle.between(Vector3.ONE, Vector3.ZERO, Vector3.BACK)
	check(put.origin.is_finite() and put.basis.is_equal_approx(Basis.IDENTITY), "a circle is only moved")


func test_flat_curves() -> void:
	var line := StrokeLine.of_curve_2d(StrokeShapes.flat(StrokeShapes.arc(1.0, 0.25), 100.0))
	check(near(line.length(), StrokeLine.of_curve_3d(StrokeShapes.arc(1.0, 0.25)).length() * 100.0, 0.5), "in pixels")
	check(line.at(0.5).y < -20.0, "and y goes down: up is less")
	var turned := StrokeLine.flat_transform(Transform2D(PI / 2.0, Vector2(10, 20)))
	check((turned * Vector3(5, 0, 0)).is_equal_approx(Vector3(10, 25, 0)), "a 2D transform")


func test_a_trace_forgets() -> void:
	var trace := StrokeTrace.new()
	trace.seconds = 0.5
	for i in 121:
		trace.add(Vector3(i / 60.0, 0.0, 0.0), i / 60.0)
	var line := trace.line()
	check(near(line.length(), 0.5, 0.005), "it keeps half a second of the way (%s)" % line.length())
	check(line.at(1.0).is_equal_approx(Vector3(2, 0, 0)), "up to where it is")
	check(near(line.far[0], 1.5, 0.005), "and knows how far along it starts: the noise stays put (%s)" % line.far[0])
	check(line.places.size() <= StrokeLine.MOST, "in few places")
	trace.clear()
	check(trace.line().is_empty(), "clear() starts over")


func test_a_trace_is_smooth() -> void:
	var trace := StrokeTrace.new()
	trace.seconds = 1.0
	for i in 20:
		trace.add(Vector3(i * 0.1, 0.05 if i % 2 == 0 else -0.05, 0.0), i / 60.0)
	var most := 0.0
	for place in trace.line().places.slice(8, -8):
		most = maxf(most, absf(place.y))
	check(most < 0.02, "a tremble of 5 cm is gone (%s)" % most)
	trace.clear()
	for i in 5:
		var angle := i * 0.4
		trace.add(Vector3(cos(angle), sin(angle), 0.0), i / 60.0)
	check(trace.line().places.size() > 20, "five frames of a fast swing are a curve, not five straight pieces")


func test_a_trace_that_stands_still() -> void:
	var trace := StrokeTrace.new()
	for i in 60:
		trace.add(Vector3.ONE, i / 60.0)
	check(trace.line().is_empty(), "is no line")
