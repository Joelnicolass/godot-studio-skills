class_name DiceNotation
extends RefCounted

## Dice written as text, as games and books write them: `2d6+1`, `d20`, `1d8+2d6-1`, `d%` (a d100) or `3` (a bonus
## and no dice). `parse` reads it into the dice to roll (`pool`: numbered dice, a d6 worth 1 to 6) and the `bonus` to
## add; `text()` writes it back. Your rules roll the pool with their rng and add the bonus:
##   var damage := DiceNotation.parse("2d6+1")
##   var total := DiceRoll.of(damage.pool, rng).sum() + damage.bonus
## Plain data, no nodes: it reads damage kept as text in your resources, files or messages.

## The longest text it reads: text from a file, the network or a chat cannot ask for millions of anything.
const MAX_LENGTH := 200
## The most dice one text may ask for.
const MAX_DICE := 100
## The most sides a die may have (a d100, the largest usual die).
const MAX_SIDES := 100
## The largest bonus, plus or minus.
const MAX_BONUS := 1000000

## The dice, in the order written (`2d6+1d8`: d6, d6, d8). All the dice with the same sides are the same `DieData`.
var pool: Array[DieData] = []
## What to add to the sum of the dice (negative takes away).
var bonus := 0
## `""` when it was read; else what is wrong with the text (then `pool` is empty and `bonus` is 0).
var problem := ""


## Reads `source`: groups of dice (`2d6`, `d20`: one die, `d%`: a d100) and whole numbers, joined by `+` and `-`.
## Capitals and the spaces around the signs do not matter; a space inside a group or a number does (`2d6 1`). Dice
## cannot be taken away (`1d6-1d4`). Text it cannot read gives `problem`.
static func parse(source: String) -> DiceNotation:
	var notation := DiceNotation.new()
	if source.length() > MAX_LENGTH:
		return notation._failed("the text is longer than %d characters" % MAX_LENGTH)
	if _space_inside(source):
		return notation._failed('"%s" has a space inside a group or a number' % source)
	var written := ""
	for character in source.to_lower():
		if not character.strip_edges().is_empty():
			written += character
	if written.is_empty():
		return notation._failed("there is no notation to read")
	var dice_by_sides: Dictionary[int, DieData] = {}
	var dice_count := 0
	var direction := 1
	var term := ""
	# One more step past the end closes the last term.
	for i in written.length() + 1:
		var character := written[i] if i < written.length() else "+"
		if character != "+" and character != "-":
			term += character
			continue
		if term.is_empty():
			if i == 0:
				direction = -1 if character == "-" else 1
				continue
			return notation._failed('"%s" has a sign with nothing before or after it' % source)
		if term.is_valid_int():
			if term.lstrip("0").length() > 7 or term.to_int() > MAX_BONUS:
				return notation._failed('"%s" is more than %d' % [term, MAX_BONUS])
			notation.bonus += direction * term.to_int()
		else:
			var dice := _group(term)
			if dice.is_empty():
				return notation._failed('"%s" in "%s" is not dice: write them as 2d6, d20 or 2d6+1' % [term, source])
			if direction < 0:
				return notation._failed('"%s" takes dice away: only numbers can be taken away' % source)
			if dice[1] > MAX_SIDES:
				return notation._failed('"%s" has a die of more than %d sides' % [source, MAX_SIDES])
			dice_count += dice[0]
			if dice_count > MAX_DICE:
				return notation._failed('"%s" asks for more than %d dice' % [source, MAX_DICE])
			if not dice_by_sides.has(dice[1]):
				dice_by_sides[dice[1]] = DieData.numbered(dice[1])
			for _n in dice[0]:
				notation.pool.append(dice_by_sides[dice[1]])
		direction = -1 if character == "-" else 1
		term = ""
	if absi(notation.bonus) > MAX_BONUS:
		return notation._failed('"%s" adds up to more than %d' % [source, MAX_BONUS])
	return notation


## The notation of `dice` and `bonus` (a roller's `pool()`, the dice of a roll): `[d6, d6, d8]` and 1 give `2d6+1d8+1`.
## Every die must be numbered 1 to its sides, in order (the ready ones in `dice/` are), else it gives `problem`.
static func of(dice: Array[DieData], with_bonus := 0) -> DiceNotation:
	var notation := DiceNotation.new()
	for die in dice:
		if _sides_of(die) == 0:
			return notation._failed("a die that is not numbered 1 to its sides has no notation")
	notation.pool = dice.duplicate()
	notation.bonus = with_bonus
	return notation


## The text: groups of dice in order, then the bonus (`2d6+1d8+1`, `1d20`, `3`). Next to each other, dice with the same
## sides are one group. `""` when there is a `problem`, or a die in `pool` is not numbered 1 to its sides.
func text() -> String:
	if problem != "":
		return ""
	for die in pool:
		if _sides_of(die) == 0:
			return ""
	var parts := PackedStringArray()
	var run_sides := 0
	var run_count := 0
	for die in pool:
		var sides := _sides_of(die)
		if sides == run_sides:
			run_count += 1
			continue
		if run_count > 0:
			parts.append("%dd%d" % [run_count, run_sides])
		run_sides = sides
		run_count = 1
	if run_count > 0:
		parts.append("%dd%d" % [run_count, run_sides])
	var written := "+".join(parts)
	if bonus != 0 or written.is_empty():
		written += ("%+d" % bonus) if not written.is_empty() else str(bonus)
	return written


func _to_string() -> String:
	return text()


func _failed(why: String) -> DiceNotation:
	problem = why
	pool.clear()
	bonus = 0
	return self


## True when a space stands between two characters of a group or a number (`2d6 1`, `1 000`); around a sign or at the
## ends it does not matter.
static func _space_inside(text: String) -> bool:
	var last := ""
	var spaced := false
	for character in text:
		if character.strip_edges().is_empty():
			spaced = spaced or last != ""
			continue
		if spaced and last != "+" and last != "-" and character != "+" and character != "-":
			return true
		last = character
		spaced = false
	return false


## `[count, sides]` from one group (`2d6`, `d20`, `d%`); empty when it is not one, or asks for no dice or no sides.
static func _group(term: String) -> Array[int]:
	var none: Array[int] = []
	var parts := term.split("d")
	if parts.size() != 2:
		return none
	var count_text := parts[0]
	var sides_text := "100" if parts[1] == "%" else parts[1]
	if not sides_text.is_valid_int() or not (count_text.is_empty() or count_text.is_valid_int()):
		return none
	if sides_text.lstrip("0").length() > 7 or count_text.lstrip("0").length() > 7:
		# Too long to be a number: past the limits, so the caller says which one.
		var past: Array[int] = [1, MAX_SIDES + 1]
		if count_text.lstrip("0").length() > 7:
			past = [MAX_DICE + 1, 1]
		return past
	var count := 1 if count_text.is_empty() else count_text.to_int()
	var sides := sides_text.to_int()
	if count < 1 or sides < 1:
		return none
	var group: Array[int] = [count, sides]
	return group


## How many sides `die` has when its faces are worth 1, 2, 3… in order; 0 when it is not numbered (or null).
static func _sides_of(die: DieData) -> int:
	if die == null or not die.can_roll():
		return 0
	for i in die.faces.size():
		if die.faces[i].value != i + 1:
			return 0
	return die.faces.size()
