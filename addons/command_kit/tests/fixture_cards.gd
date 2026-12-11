extends RefCounted

## Test game for what `do_` returns: dealing gives back the cards it dealt, and undoing takes back that same array.

var total := 0
## What `undo_deal` got.
var last_dealt: Array = []
## Set by a test to make `undo_deal` call back into the log.
var log_of_the_game: CommandLog


func do_deal(_seat: int, count: int) -> Array:
	var dealt: Array = range(count)
	total += count
	return dealt


## With `log_of_the_game` set it also tries to run a command, which the log refuses (busy).
func undo_deal(_seat: int, _count: int, dealt: Array) -> void:
	total -= dealt.size()
	last_dealt = dealt
	if log_of_the_game != null:
		log_of_the_game.run(0, &"deal", [1])
