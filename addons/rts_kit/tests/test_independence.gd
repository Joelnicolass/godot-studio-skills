extends "res://addons/rts_kit/tests/rts_test.gd"

## RtsKit stands alone (CLAUDE rule 1): no file of the addon names another kit.

const ROOT := "res://addons/rts_kit"
const OTHER_KITS: Array[String] = [
	"mp_kit",
	"fsm_kit",
	"grid_kit",
	"bot_kit",
	"prop_kit",
	"grass_kit",
	"plat_kit",
	"perception_kit",
	"spill_kit",
	"agent_kit",
	"warmup_kit",
	"jiggle_kit",
	"roto_kit",
	"hair_kit",
	"post_kit",
	"filter_kit",
	"graph_kit",
	"ground_kit",
	"impostor_kit",
	"stroke_kit",
	"tree_kit",
	"fire_kit",
	"sky_kit",
	"mist_kit",
	"gesture_kit",
	"command_kit",
	"turn_kit",
	"wallet_kit",
	"unlock_kit",
	"stat_kit",
	"deck_kit",
	"dice_kit",
	"Mp",
	"Fsm",
	"Bot3D",
	"Prop",
	"Grass",
	"Perception",
	"Spill",
	"CellGrid",
	"HexGrid",
	"SquareGrid",
	"GridLayout",
	"GridBoard",
	"GridView3D",
	"GridCursor",
	"TurnCycle",
	"TurnClock",
	"TurnSeat",
	"Purse",
	"Wallet",
	"WalletSubstitute",
	"CommandLog",
	"GameCommands",
	"UnlockGraph",
	"UnlockTree",
	"UnlockEntry",
	"UnlockTreeView",
	"StatSheet",
	"StatModifier",
	"StatBlock",
	"CardData",
	"CardStack",
	"CardPile",
	"Deck",
	"HandView",
	"DieFace",
	"DieData",
	"DiceRoll",
	"DiceRoller",
	"DiceTray3D",
	"CellFog",
	"GridFog",
	"GestureReader",
	"GestureArea",
	"Warmup",
	"Jiggle",
	"Roto",
	"Rotoscope",
	"Hair",
	"PostStack",
	"ScreenFilter",
	"FilterStyle",
	"LinkGraph",
	"LinkCurves",
	"LinkLayout",
	"Impostor3D",
	"ImpostorSet",
	"Stroke2D",
	"Stroke3D",
	"StrokeStyle",
	"StrokeRun",
	"StrokeLine",
	"StrokeTrace",
	"StrokeShapes",
	"Flames2D",
	"Flames3D",
	"FlameStyle",
	"FlameFluid",
	"FlameOutline",
	"SoftGround",
	"GroundLayer",
	"GroundMark",
	"GroundSteps",
	"GroundBlocks",
	"PostPreset",
	"PostKick",
	"PostWaves",
	"SkyComposer",
	"SkyDayCycle",
	"SkyRecipe",
	"SkyLayer",
	"SkyPalette",
	"SkyWeather",
	"SkyCloud",
	"SkyClouds",
	"SkyPuff",
	"SkyForecast",
	"Mist"
]


func test_no_other_kit() -> void:
	var offenders: Array[String] = []
	for path in _scripts(ROOT):
		if path.ends_with("test_independence.gd"):
			continue
		var text := FileAccess.get_file_as_string(path)
		for name in OTHER_KITS:
			var pattern := "addons/%s" % name if name.ends_with("_kit") else name
			if _mentions(text, pattern):
				offenders.append("%s names %s" % [path.get_file(), name])
	check(offenders.is_empty(), "RtsKit names no other kit: %s" % [offenders])


func _mentions(text: String, pattern: String) -> bool:
	if pattern.begins_with("addons/"):
		return text.contains(pattern)
	var regex := RegEx.create_from_string("\\b%s[A-Z]?[A-Za-z0-9]*\\b" % pattern)
	for found in regex.search_all(text):
		var word := found.get_string()
		if (
			word == pattern
			or (
				word.length() > pattern.length()
				and word[pattern.length()] == word[pattern.length()].to_upper()
				and word.begins_with(pattern)
			)
		):
			return true
	return false


func _scripts(dir_path: String) -> Array[String]:
	var found: Array[String] = []
	for sub in DirAccess.get_directories_at(dir_path):
		found.append_array(_scripts(dir_path.path_join(sub)))
	for file in DirAccess.get_files_at(dir_path):
		if file.ends_with(".gd") or file.ends_with(".tscn"):
			found.append(dir_path.path_join(file))
	return found
