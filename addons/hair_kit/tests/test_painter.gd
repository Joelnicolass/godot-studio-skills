extends "res://addons/hair_kit/tests/hair_test.gd"

## HairStrandPainter paints one column of strands as its HairStrandKind says: the same seed paints the same
## column, each number of the kind moves the strands the way its doc says (how many, how thick, how they lean,
## spread, start down the card and narrow), a curl or a braid runs across the column (its flow is not flat), and the
## images carry what the shaders read.


## A column painted with `kind` from a fresh rng seeded `seed_value`.
func paint(kind: HairStrandKind, seed_value: int, width: int, height: int) -> HairStrandPainter:
	var painter := HairStrandPainter.new()
	painter.paint(kind, rng_of(seed_value), width, height)
	return painter


## How much strand covers row `row`, summed across it (pixels).
func row_cover(painter: HairStrandPainter, row: int) -> float:
	var total := 0.0
	for x in painter.width:
		total += painter.coverage[row * painter.width + x]
	return total


## Where the strands cross row `row`: the coverage's centre across it (pixels from the left edge).
func row_centre(painter: HairStrandPainter, row: int) -> float:
	var total := 0.0
	var moment := 0.0
	for x in painter.width:
		var cover := painter.coverage[row * painter.width + x]
		total += cover
		moment += cover * (x + 0.5)
	return moment / maxf(total, 1e-6)


## The coverage in columns `from_x` to `to_x` (shares of the width) over all of it.
func cover_share_across(painter: HairStrandPainter, from_x: float, to_x: float) -> float:
	var inside := 0.0
	var total := 0.0
	for i in painter.coverage.size():
		var x := (i % painter.width + 0.5) / painter.width
		total += painter.coverage[i]
		if x >= from_x and x < to_x:
			inside += painter.coverage[i]
	return inside / maxf(total, 1e-6)


## The share of the strand pixels whose flow runs across the column (more than `slant` of the way).
func slanted_share(painter: HairStrandPainter, slant := 0.2) -> float:
	var flow := painter.flow_image()
	var slanted := 0
	var covered := 0
	for y in painter.height:
		for x in painter.width:
			if painter.coverage[y * painter.width + x] <= 0.0:
				continue
			covered += 1
			if absf(flow.get_pixel(x, y).r * 2.0 - 1.0) > slant:
				slanted += 1
	return slanted / float(maxi(covered, 1))


func test_same_seed_same_column() -> void:
	var kind := kind_with({"count": 40, "wave": 0.02, "frizz": 0.02, "clumps": 2, "clump_pull": 0.5})
	var one := paint(kind, 7, 48, 192)
	var again := paint(kind, 7, 48, 192)
	var other := paint(kind, 8, 48, 192)
	check(one.coverage == again.coverage and one.strand == again.strand, "the same seed paints the same strands")
	check(one.depth == again.depth and one.flow == again.flow, "at the same depth, running the same way")
	check(one.coverage != other.coverage, "another seed paints others")
	var rng := rng_of(7)
	var before := rng.state
	HairStrandPainter.new().paint(kind, rng, 48, 192)
	check(rng.state != before, "it draws from the rng it is given")


func test_sizes_and_channels() -> void:
	var painter := paint(kind_with({"count": 30}), 3, 40, 100)
	check(painter.width == 40 and painter.height == 100, "the column's size: %dx%d" % [painter.width, painter.height])
	check(painter.coverage.size() == 4000 and painter.flow.size() == 8000, "a value a pixel, two for the flow")
	var strands := painter.strands_image()
	var flow := painter.flow_image()
	check(strands.get_size() == Vector2i(40, 100) and strands.get_format() == Image.FORMAT_RGB8, "strands: RGB8")
	check(flow.get_size() == Vector2i(40, 100) and flow.get_format() == Image.FORMAT_RGB8, "flow: RGB8")
	var bad := 0
	var bare := 0
	for y in 100:
		for x in 40:
			var i := y * 40 + x
			var cover := painter.coverage[i]
			if cover < 0.0 or cover > 1.0 or painter.strand[i] < 0.0 or painter.strand[i] > 1.0:
				bad += 1
			if painter.depth[i] < 0.0 or painter.depth[i] > 1.0:
				bad += 1
			var s := strands.get_pixel(x, y)
			var f := flow.get_pixel(x, y)
			if roundi(s.r * 255.0) != roundi(cover * 255.0) or roundi(f.b * 255.0) != roundi(cover * 255.0):
				bad += 1
			if cover <= 0.0:
				bare += 1
				if s != Color(0, 0, 0) or f != Color(0, 0, 0):
					bad += 1
	check(bad == 0, "R the cover (and the flow's B), every value 0 to 1, black where no strand: %d off" % bad)
	check(bare > 0 and bare < 4000, "some of the column is bare, some is strands: %d bare" % bare)
	var tiny := paint(kind_with({}), 1, 0, 1)
	check(tiny.width == 1 and tiny.height == 2, "at least 1 by 2 pixels")
	var none := HairStrandPainter.new()
	none.paint(null, rng_of(1), 8, 8)
	var no_rng := HairStrandPainter.new()
	no_rng.paint(kind_with({}), null, 8, 8)
	check(none.covered_share() == 0.0 and no_rng.covered_share() == 0.0, "no kind or no rng: a bare column")
	check(none.coverage.size() == 64 and no_rng.flow.size() == 128, "of its size")


func test_count_and_width_cover_more() -> void:
	var few := paint(kind_with({"count": 10}), 4, 64, 256).covered_share()
	var many := paint(kind_with({"count": 60}), 4, 64, 256).covered_share()
	check(many > few * 1.5, "more strands cover more: %.3f / %.3f" % [many, few])
	var thin := paint(kind_with({"count": 20, "width_px": 1.0}), 4, 64, 256).covered_share()
	var thick := paint(kind_with({"count": 20, "width_px": 4.0}), 4, 64, 256).covered_share()
	check(thick > thin * 1.5, "thicker strands cover more: %.3f / %.3f" % [thick, thin])


func test_width_scales_with_the_column() -> void:
	# Sizes are for a column 128 wide: in one 64 wide, a strand is half as many pixels thick.
	var kind := kind_with({"count": 1, "width_px": 6.0, "taper": 1.0, "shortest": 1.0, "spread": 0.1})
	var full := row_cover(paint(kind, 5, 128, 256), 100)
	var half := row_cover(paint(kind, 5, 64, 256), 100)
	check(near(full / maxf(half, 1e-6), 2.0, 0.15), "half the column, half the pixels: %.2f / %.2f" % [full, half])
	check(near(full, 6.0, 1.6), "about width_px thick at its root's scale: %.2f" % full)


func test_lean_slants_the_strands() -> void:
	# The lean is an angle in the column's pixels, whatever its height: across by tan(lean) a row down.
	var slopes: Array[float] = []
	for setup: Array in [[8.0, 512], [8.0, 256], [-8.0, 512], [0.0, 512]]:
		var kind := kind_with(
			{"count": 1, "width_px": 3.0, "taper": 1.0, "shortest": 1.0, "spread": 0.1, "lean_deg": setup[0]}
		)
		var height: int = setup[1]
		var painter := paint(kind, 2, 128, height)
		var top := roundi(height / 16.0)
		var bottom := roundi(height * 11.0 / 16.0)
		slopes.append((row_centre(painter, bottom) - row_centre(painter, top)) / (bottom - top))
	var expected := tan(deg_to_rad(8.0))
	check(near(slopes[0], expected, 0.01), "8°: across %.3f a row down (tan 8° = %.3f)" % [slopes[0], expected])
	check(near(slopes[1], expected, 0.01), "the same on a shorter column: %.3f" % slopes[1])
	check(near(slopes[2], -expected, 0.01), "-8° leans left: %.3f" % slopes[2])
	check(near(slopes[3], 0.0, 0.005), "0°: straight down: %.3f" % slopes[3])


func test_spread_keeps_them_to_the_middle() -> void:
	var narrow := paint(kind_with({"count": 60, "spread": 0.2}), 6, 64, 128)
	var wide := paint(kind_with({"count": 60, "spread": 1.0}), 6, 64, 128)
	var narrow_out := cover_share_across(narrow, 0.0, 0.25) + cover_share_across(narrow, 0.75, 1.0)
	var wide_out := cover_share_across(wide, 0.0, 0.25) + cover_share_across(wide, 0.75, 1.0)
	check(narrow_out < 0.01, "spread 0.2: nothing near the edges: %.3f" % narrow_out)
	check(wide_out > 0.25, "spread 1: edge to edge: %.3f" % wide_out)


func test_start_spread_starts_them_down_the_card() -> void:
	var numbers := {"count": 60, "shortest": 0.05, "longest": 0.1}
	var rooted_kind := kind_with(numbers)
	var stubble_kind := kind_with(numbers)
	stubble_kind.start_spread = 1.0
	check(not rooted_kind.spread_along() and stubble_kind.spread_along(), "spread_along() says which")
	var rooted := paint(rooted_kind, 3, 32, 256)
	var stubble := paint(stubble_kind, 3, 32, 256)
	var rooted_low := 0.0
	var stubble_low := 0.0
	for row in range(64, 256):
		rooted_low += row_cover(rooted, row)
		stubble_low += row_cover(stubble, row)
	check(rooted_low == 0.0 and row_cover(rooted, 4) > 0.0, "start_spread 0: short strands only at the root")
	check(stubble_low > 20.0, "start_spread 1: all down the card: %.1f" % stubble_low)


func test_taper_narrows_the_tips() -> void:
	var even := paint(
		kind_with({"count": 1, "width_px": 8.0, "taper": 1.0, "shortest": 1.0, "spread": 0.1}), 9, 128, 256
	)
	var thin := paint(
		kind_with({"count": 1, "width_px": 8.0, "taper": 0.25, "shortest": 1.0, "spread": 0.1}), 9, 128, 256
	)
	var even_ratio := row_cover(even, 204) / row_cover(even, 25)
	var thin_ratio := row_cover(thin, 204) / row_cover(thin, 25)
	check(even_ratio > 0.9, "taper 1: as thick near the tip: %.2f" % even_ratio)
	check(thin_ratio < 0.6, "taper 0.25: much thinner near the tip: %.2f" % thin_ratio)


func test_clumps_gather_the_tips() -> void:
	var loose := paint(kind_with({"count": 60, "spread": 1.0, "shortest": 1.0}), 4, 64, 256)
	var clumped_kind := kind_with({"count": 60, "spread": 1.0, "shortest": 1.0, "clumps": 2, "clump_pull": 1.0})
	var clumped := paint(clumped_kind, 4, 64, 256)
	var tip := 220
	var loose_bare := 0
	var clumped_bare := 0
	for x in 64:
		if loose.coverage[tip * 64 + x] < 0.05:
			loose_bare += 1
		if clumped.coverage[tip * 64 + x] < 0.05:
			clumped_bare += 1
	check(clumped_bare > loose_bare + 8, "two clumps leave gaps at the tips: %d / %d bare" % [clumped_bare, loose_bare])
	var root_bare := 0
	for x in 64:
		if clumped.coverage[8 * 64 + x] < 0.05:
			root_bare += 1
	check(root_bare < clumped_bare, "and not at the root: %d" % root_bare)


func test_curls_and_braids_run_across() -> void:
	var straight_kind := kind_with({"count": 40})
	var curly_kind := kind_with({"count": 40, "curl": 0.07, "curls": 9.0})
	var braid_kind := kind_with({"count": 60, "spread": 0.9, "braid_crossings": 9.0})
	check(not straight_kind.turns() and curly_kind.turns() and braid_kind.turns(), "turns(): a curl or a braid")
	var straight := slanted_share(paint(straight_kind, 1, 64, 512))
	var curly := slanted_share(paint(curly_kind, 1, 64, 512))
	var braid := slanted_share(paint(braid_kind, 1, 64, 512))
	check(straight < 0.01, "straight strands run straight down: %.3f across" % straight)
	check(curly > 0.3, "curls run across the column: %.3f" % curly)
	check(braid > 0.3, "and a braid's bundles: %.3f" % braid)
	var flow := paint(straight_kind, 1, 64, 512).flow_image()
	var down := flow.get_pixel(32, 256)
	for x in 64:
		if flow.get_pixel(x, 256).b > 0.0:
			down = flow.get_pixel(x, 256)
			break
	check(near(down.r, 0.5, 0.01) and down.g > 0.99, "straight down: R 0.5, G 1: %s" % down)
