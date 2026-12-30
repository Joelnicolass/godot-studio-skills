class_name StrokeShapes
extends RefCounted
## Curves to start from: draw one with a line of code, or with the buttons over a stroke's `curve` in the inspector,
## and move its handles from there. They are drawn on the XY plane, the side a Stroke3D shows to the camera, with y up.


## From left to right, `length` long, bulging up by `bend` (a share of its length; less than 0, down).
static func arc(length := 1.0, bend := 0.25) -> Curve3D:
	var half := length * 0.5
	# The handles of a Bézier whose middle is `bend` high.
	var reach := Vector3(length * 0.25, length * bend * 4.0 / 3.0, 0.0)
	var curve := Curve3D.new()
	curve.add_point(Vector3(-half, 0.0, 0.0), Vector3.ZERO, reach)
	curve.add_point(Vector3(half, 0.0, 0.0), Vector3(-reach.x, reach.y, 0.0), Vector3.ZERO)
	return curve


## A whole circle that ends where it starts: a stroke on it has no ends.
static func circle(radius := 0.5) -> Curve3D:
	var curve := Curve3D.new()
	var handle := radius * 0.5522847
	for i in 5:
		var angle := -PI / 2.0 + i * PI / 2.0
		var out := Vector3(cos(angle), sin(angle), 0.0)
		var along := Vector3(-out.y, out.x, 0.0) * handle
		curve.add_point(out * radius, -along, along)
	return curve


## An S: up and then down.
static func ess(length := 1.0, bend := 0.25) -> Curve3D:
	var curve := Curve3D.new()
	var half := length * 0.5
	var reach := Vector3(length * 0.2, length * bend * 2.0, 0.0)
	curve.add_point(Vector3(-half, 0.0, 0.0), Vector3.ZERO, reach)
	curve.add_point(Vector3(half, 0.0, 0.0), -reach, Vector3.ZERO)
	return curve


## Straight pieces up and down, with `corners` corners between its ends.
static func zigzag(length := 1.0, height := 0.25, corners := 3) -> Curve3D:
	var curve := Curve3D.new()
	var half := length * 0.5
	for i in corners + 2:
		var x := lerpf(-half, half, i / float(corners + 1))
		var is_end := i == 0 or i == corners + 1
		var side := 1.0 if i % 2 == 1 else -1.0
		curve.add_point(Vector3(x, 0.0 if is_end else height * 0.5 * side, 0.0))
	return curve


## The same curve for a Stroke2D, `scale` pixels to each of its units: y goes down there.
static func flat(curve: Curve3D, scale := 200.0) -> Curve2D:
	var flipped := func(v: Vector3) -> Vector2: return Vector2(v.x, -v.y) * scale
	var out := Curve2D.new()
	for i in curve.point_count:
		out.add_point(
			flipped.call(curve.get_point_position(i)),
			flipped.call(curve.get_point_in(i)),
			flipped.call(curve.get_point_out(i))
		)
	return out
