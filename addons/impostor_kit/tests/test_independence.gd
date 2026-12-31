extends "res://addons/impostor_kit/tests/impostor_test.gd"

## ImpostorKit stands alone (CLAUDE rule 1): no file of the addon names another kit.

const ROOT := "res://addons/impostor_kit"
const OTHER_KITS: Array[String] = [
	"graph_kit",
	"ground_kit",
	"stroke_kit",
	"tree_kit",
	"fire_kit",
	"mp_kit",
	"fsm_kit",
	"rts_kit",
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
	"sky_kit",
	"mist_kit",
	"gesture_kit",
	"command_kit",
	"turn_kit",
	"wallet_kit",
	"unlock_kit",
	"grid_kit",
	"stat_kit",
	"deck_kit",
	"dice_kit",
	"Mp",
	"Fsm",
	"Rts",
	"Bot3D",
	"Prop",
	"Grass",
	"Perception",
	"Spill",
	"TurnCycle",
	"TurnClock",
	"TurnSeat",
	"GridBoard",
	"CellGrid",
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
	"Mist",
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
	check(offenders.is_empty(), "ImpostorKit names no other kit: %s" % [offenders])


## Nor the game: neither its name nor any of its files.
func test_no_game() -> void:
	var game: String = ProjectSettings.get_setting("application/config/name", "")
	var offenders: Array[String] = []
	var files := RegEx.create_from_string('(preload|load|include)\\W*"(res://[^"]+)"')
	for path in _files(ROOT):
		var text := FileAccess.get_file_as_string(path)
		if not game.is_empty() and text.containsn(game):
			offenders.append("%s names %s" % [path.get_file(), game])
		for found in files.search_all(text):
			if not found.get_string(2).begins_with(ROOT):
				offenders.append("%s uses %s" % [path.get_file(), found.get_string(2)])
	check(offenders.is_empty(), "ImpostorKit knows no game: %s" % [offenders])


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
	return _files(dir_path).filter(func(path: String) -> bool: return path.get_extension() in ["gd", "tscn"])


func _files(dir_path: String) -> Array[String]:
	var found: Array[String] = []
	for sub in DirAccess.get_directories_at(dir_path):
		found.append_array(_files(dir_path.path_join(sub)))
	for file in DirAccess.get_files_at(dir_path):
		if file.get_extension() in ["gd", "tscn", "gdshader", "gdshaderinc", "md", "cfg"]:
			found.append(dir_path.path_join(file))
	return found
