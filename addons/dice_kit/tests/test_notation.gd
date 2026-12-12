extends "res://addons/dice_kit/tests/dice_test.gd"

## DiceNotation: dice written as text (2d6+1, d20, d%), read into numbered dice and a bonus, and written back.


func _sides(notation: DiceNotation) -> Array[int]:
	var list: Array[int] = []
	for die in notation.pool:
		list.append(die.sides())
	return list


func test_groups_and_a_bonus() -> void:
	var damage := DiceNotation.parse("2d6+1")
	check(damage.problem == "" and _sides(damage) == ([6, 6] as Array[int]) and damage.bonus == 1, "2d6+1")
	check(damage.pool[0] == damage.pool[1], "the dice of one size are the same DieData")
	var values: Array[int] = []
	for face in damage.pool[0].faces:
		values.append(face.value)
	check(values == ([1, 2, 3, 4, 5, 6] as Array[int]), "numbered 1 to 6")
	var mixed := DiceNotation.parse(" 1D8 + 2d6 - 3 ")
	check(_sides(mixed) == ([8, 6, 6] as Array[int]) and mixed.bonus == -3, "spaces, capitals, order and a minus")
	check(_sides(DiceNotation.parse("d20")) == ([20] as Array[int]), "d20 is one die")
	check(_sides(DiceNotation.parse("d%")) == ([100] as Array[int]), "d% is a d100")
	var flat := DiceNotation.parse("3")
	check(flat.problem == "" and flat.pool.is_empty() and flat.bonus == 3, "a number alone: no dice")
	check(DiceNotation.parse("-2+1d4").bonus == -2 and DiceNotation.parse("+1d4").problem == "", "a sign first")
	check(DiceNotation.parse("1d6+1d6+2-1").bonus == 1, "the numbers add up")


func test_text() -> void:
	check(DiceNotation.parse("2d6+1").text() == "2d6+1", "2d6+1 back")
	check(DiceNotation.parse("d20").text() == "1d20", "d20 is written 1d20")
	check(DiceNotation.parse("1d6+1d6-2").text() == "2d6-2", "dice next to each other join")
	check(DiceNotation.parse("1d6+1d8+1d6").text() == "1d6+1d8+1d6", "the order stays")
	check(DiceNotation.parse("4").text() == "4" and DiceNotation.parse("0").text() == "0", "numbers alone")
	check(str(DiceNotation.parse("3d4+0")) == "3d4", "str() writes it too, without a bonus of 0")
	var d6 := load("res://addons/dice_kit/dice/d6.tres") as DieData
	var d8 := DieData.numbered(8)
	var ready := DiceNotation.of([d6, d6, d8] as Array[DieData], 1)
	check(ready.problem == "" and ready.text() == "2d6+1d8+1", "the ready dice: %s" % ready.text())
	var own := DieData.new()
	own.faces = [DieFace.new(1, &"hit"), DieFace.new(0, &"blank")] as Array[DieFace]
	var symbols := DiceNotation.of([own] as Array[DieData])
	check(symbols.problem != "" and symbols.text() == "", "a die of its own has no notation: %s" % symbols.problem)


func test_rolling_it() -> void:
	var damage := DiceNotation.parse("3d6+2")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var roll := DiceRoll.of(damage.pool, rng)
	var total := roll.sum() + damage.bonus
	check(roll.size() == 3 and total >= 5 and total <= 20, "3d6+2 rolls 5 to 20: %d" % total)
	var again := RandomNumberGenerator.new()
	again.seed = 7
	check(
		DiceRoll.of(DiceNotation.parse("3d6+2").pool, again).values() == roll.values(), "the same seed, the same roll"
	)


func test_what_it_cannot_read() -> void:
	var cases: Array[String] = [
		"", "  ", "2x6", "2d", "d", "dd6", "2d6+", "+", "2d6++1", "1d6-1d4", "-1d4", "0d6", "2d0", "1.5d6", "2d6*2"
	]
	for written in cases:
		var notation := DiceNotation.parse(written)
		check(
			notation.problem != "" and notation.pool.is_empty() and notation.bonus == 0,
			'"%s" is not read: %s' % [written, notation.problem]
		)
	check(DiceNotation.parse("100d6").problem == "", "100 dice is the most")
	check(DiceNotation.parse("101d6").problem != "", "101 dice are too many")
	check(DiceNotation.parse("60d6+50d4").problem != "", "counted over every group")
	check(DiceNotation.parse("1d100").problem == "" and DiceNotation.parse("1d101").problem != "", "100 sides at most")
	check(DiceNotation.parse("1000000").bonus == 1000000 and DiceNotation.parse("1000001").problem != "", "the bonus")
	check(DiceNotation.parse("600000+600000").problem != "", "the bonus added up")
	check(DiceNotation.parse("1d6+".repeat(60)).problem != "", "a text longer than MAX_LENGTH")
	check(DiceNotation.parse("99999999999d6").problem != "", "a huge count")
	check(DiceNotation.parse("1d99999999999").problem != "", "a huge die")
	check(DiceNotation.parse("1d6+99999999999").problem != "", "a huge bonus")
	check(DiceNotation.parse("2x6").text() == "", "no text when it was not read")
	for joined: String in ["2d6 1", "1 000", "2 d6", "1d 6", "2d6+1 0"]:
		check(DiceNotation.parse(joined).problem != "", '"%s": a space inside a group or a number' % joined)


func test_spaces_zeros_and_the_text_back() -> void:
	var spaced := DiceNotation.parse("  2d6 +\t1 ")
	check(spaced.problem == "" and spaced.text() == "2d6+1", "spaces around the signs and at the ends")
	check(DiceNotation.parse("d%").text() == "1d100", "d% is written 1d100")
	var minus := DiceNotation.parse("-3")
	check(minus.bonus == -3 and minus.text() == "-3", "a negative number alone")
	var zeros := DiceNotation.parse("0000000002d06+00000001")
	check(_sides(zeros) == ([6, 6] as Array[int]) and zeros.bonus == 1, "leading zeros: %s" % zeros.problem)
	var mixed := DiceNotation.parse("2d6")
	var own := DieData.new()
	own.faces = [DieFace.new(0, &"blank")] as Array[DieFace]
	mixed.pool.append(own)
	check(mixed.text() == "", "a die that is not numbered put in pool: no text")
