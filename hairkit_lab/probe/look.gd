extends SceneTree

## Opens HairKit's examples in a 1280 × 720 window and looks at them: the minimal example in each of its five looks
## (each one a different picture), its hair tossed by a shake (far more of the picture moves than the cards' own
## flutter moves), and every stop of the gallery (something drawn there, and each stop a different picture). It saves
## a PNG of each look and each stop, and measures the frames a second with V-Sync off, still, on the minimal example
## and on the gallery's fur. The fur's bounds hold its tips: its margin, from the fur's numbers, is more than 0.
##   godot --path hairkit_lab --script res://probe/look.gd -- <out_dir>
## Add `--rendering-method forward_plus` (or `mobile`) for Forward+ (or Mobile). It prints `HAIR LOOK ...`,
## `HAIR SHAKE ...`, `HAIR STOP ...` and `HAIR FPS ...` lines, then HAIR PROBE PASS or FAIL. Keep the window in front:
## a covered window draws nothing on macOS.

const MINIMAL := "res://addons/hair_kit/examples/minimal/minimal.tscn"
const GALLERY := "res://addons/hair_kit/examples/gallery/gallery.tscn"
## Seconds to let a look or a stop settle (the camera glides to a stop). By time: with V-Sync off the frames fly.
const SETTLE_S := 1.2
## A pixel counts as different when its colours differ by more than this, summed.
const DIFFERENT := 0.08

var _out := "user://hair_probe"
var _ok := true


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = Vector2i(1280, 720)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_run.call_deferred()


func _run() -> void:
	var method := RenderingServer.get_current_rendering_method()
	var minimal := (load(MINIMAL) as PackedScene).instantiate() as Node3D
	root.add_child(minimal)
	await _frames(10)
	# Still: no turning light, no looking around (the hair's locks and flutter still run).
	minimal.set_process(false)
	var looks: Array[Image] = []
	for look in 5:
		minimal.call(&"show_look", look)
		await _seconds(SETTLE_S)
		var image := await _picture()
		image.save_png(_out.path_join("look_%d.png" % look))
		looks.append(image)
	for look in looks.size():
		var other := looks[(look + 1) % looks.size()]
		var share := _different(looks[look], other)
		_expect(
			"HAIR LOOK %d against %d: %.1f %% of the picture" % [look + 1, (look + 1) % 5 + 1, share * 100.0],
			share > 0.01
		)
	await _check_shake(minimal)
	_report_fps("minimal", await _fps())
	minimal.queue_free()
	await _frames(2)
	var gallery := (load(GALLERY) as PackedScene).instantiate() as Node3D
	root.add_child(gallery)
	await _frames(10)
	var stops: Array[Image] = []
	for stop in 7:
		gallery.call(&"show_stop", stop)
		await _seconds(SETTLE_S)
		var image := await _picture()
		image.save_png(_out.path_join("stop_%d.png" % stop))
		var drawn := _drawn(image)
		_expect("HAIR STOP %d: %.1f %% of the middle drawn" % [stop + 1, drawn * 100.0], drawn > 0.02)
		if not stops.is_empty():
			var share := _different(stops[stops.size() - 1], image)
			_expect("HAIR STOP %d against %d: %.1f %% of the picture" % [stop + 1, stop, share * 100.0], share > 0.05)
		stops.append(image)
		if stop == 5:
			_report_fps("fur", await _fps())
			for shells: HairShells3D in gallery.find_children("*", "HairShells3D", true, false):
				_expect(
					(
						"HAIR FUR %s: its bounds hold the tips by %.3f m"
						% [shells.get_parent().name, shells.extra_cull_margin]
					),
					shells.extra_cull_margin > 0.0
				)
	print("HAIR PROBE %s (%s)" % ["PASS" if _ok else "FAIL", method])
	quit(0 if _ok else 1)


# A shake moves much more of the picture than the cards' own flutter between two still frames.
func _check_shake(minimal: Node3D) -> void:
	var locks := minimal.find_child("HairLocks3D", true, false) as HairLocks3D
	await _seconds(1.0)
	var a := await _picture()
	var b := await _picture()
	var still := _different(a, b)
	locks.shake()
	await _seconds(0.15)
	var shaken := _different(b, await _picture())
	_expect(
		"HAIR SHAKE %.2f %% of the picture moved (still: %.2f %%)" % [shaken * 100.0, still * 100.0],
		shaken > 0.005 and shaken > still * 3.0
	)


func _fps() -> float:
	await _frames(10)
	var start := Time.get_ticks_usec()
	var frames := 0
	while Time.get_ticks_usec() - start < 1000000:
		await RenderingServer.frame_post_draw
		frames += 1
	return frames / ((Time.get_ticks_usec() - start) / 1000000.0)


func _report_fps(what: String, fps: float) -> void:
	print("HAIR FPS %s %.0f (%.2f ms a frame, V-Sync off)" % [what, fps, 1000.0 / fps])


func _picture() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


# The share of pixels that differ between two pictures.
func _different(a: Image, b: Image) -> float:
	var count := 0
	var total := 0
	for y in range(0, a.get_height(), 2):
		for x in range(0, a.get_width(), 2):
			total += 1
			var c1 := a.get_pixel(x, y)
			var c2 := b.get_pixel(x, y)
			if absf(c1.r - c2.r) + absf(c1.g - c2.g) + absf(c1.b - c2.b) > DIFFERENT:
				count += 1
	return float(count) / total


# The share of the middle third that is not the background (the colour of the picture's bottom corner).
func _drawn(image: Image) -> float:
	var background := image.get_pixel(image.get_width() - 2, image.get_height() - 2)
	var count := 0
	var total := 0
	for y in range(image.get_height() / 3, image.get_height() * 2 / 3, 2):
		for x in range(image.get_width() / 3, image.get_width() * 2 / 3, 2):
			total += 1
			var c := image.get_pixel(x, y)
			if absf(c.r - background.r) + absf(c.g - background.g) + absf(c.b - background.b) > DIFFERENT:
				count += 1
	return float(count) / total


func _expect(line: String, ok: bool) -> void:
	_ok = _ok and ok
	print("%s %s" % [line, "ok" if ok else "FAIL"])


func _seconds(seconds: float) -> void:
	await create_timer(seconds).timeout


func _frames(count: int) -> void:
	for i in count:
		await process_frame
