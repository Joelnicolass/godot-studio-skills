@icon("res://addons/mp_kit/icons/mp_leave_button.svg")
class_name MpLeaveButton
extends Button

## Drop one in a HUD: it leaves the match (back to the lobby for an online match, to the boot menu otherwise).
## Solo, host or client, the same button. Not: ending the match for everyone (MpMatch.finish).
## Its text is the button's Text in the inspector ("Leave" when empty), translated like any Button's: your
## translations translate "Leave", or write your own text there.


func _ready() -> void:
	## Usable while MpMatch keeps the world paused waiting for seats (leaving a match that never starts).
	process_mode = Node.PROCESS_MODE_ALWAYS
	if text.is_empty():
		text = "Leave"
	pressed.connect(_leave)


func _leave() -> void:
	var flow := MpFlow.find_in_tree(self)
	if flow:
		flow.leave_match()
