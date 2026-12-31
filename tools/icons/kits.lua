-- The colour of each kit and the glyph of each class.
-- A new class: add it to `icons` with a glyph of glyphs.lua and regenerate (see README.md).
--
--   { "glyph" }                    the glyph alone
--   { "glyph", badge = "check" }   with a light mark at the bottom right (glyphs.lua, table B)
--   { "glyph", dim = "2d" }        with Godot's blue (2D) or red (3D) dot: only for the classes
--                                  that have a twin in the other dimension
--   dx, dy                         move the glyph so the mark does not cover it

local kits = {
	{ id = "bot_kit", name = "BotKit", color = "#a7b4c8" }, -- steel
	{ id = "command_kit", name = "CommandKit", color = "#98a2ff" }, -- lavender
	{ id = "deck_kit", name = "DeckKit", color = "#ff6f91" }, -- rose
	{ id = "dice_kit", name = "DiceKit", color = "#eef2f7" }, -- bone
	{ id = "filter_kit", name = "FilterKit", color = "#e488ff" }, -- orchid
	{ id = "fire_kit", name = "FireKit", color = "#ff9500" }, -- amber
	{ id = "fsm_kit", name = "FsmKit", color = "#ea62c2" }, -- magenta
	{ id = "gesture_kit", name = "GestureKit", color = "#ffa98c" }, -- peach
	{ id = "graph_kit", name = "GraphKit", color = "#b5a642" }, -- brass
	{ id = "grass_kit", name = "GrassKit", color = "#8fd03f" }, -- lime
	{ id = "grid_kit", name = "GridKit", color = "#2fc4cc" }, -- cyan
	{ id = "ground_kit", name = "GroundKit", color = "#a35a3a" }, -- sienna
	{ id = "hair_kit", name = "HairKit", color = "#e6b56e" }, -- honey
	{ id = "impostor_kit", name = "ImpostorKit", color = "#a08c82" }, -- taupe
	{ id = "jiggle_kit", name = "JiggleKit", color = "#e3e84f" }, -- lemon
	{ id = "mist_kit", name = "MistKit", color = "#c9d6e3" }, -- pearl
	{ id = "mp_kit", name = "MpKit", color = "#3d8ef5" }, -- blue
	{ id = "perception_kit", name = "PerceptionKit", color = "#a45ff0" }, -- violet
	{ id = "plat_kit", name = "PlatKit", color = "#efe4c8" }, -- cream
	{ id = "post_kit", name = "PostKit", color = "#6ff2c1" }, -- mint
	{ id = "prop_kit", name = "PropKit", color = "#2faf7c" }, -- emerald
	{ id = "roto_kit", name = "RotoKit", color = "#6c63ff" }, -- indigo
	{ id = "rts_kit", name = "RtsKit", color = "#f58a33" }, -- orange
	{ id = "sky_kit", name = "SkyKit", color = "#29a9e0" }, -- cerulean
	{ id = "spill_kit", name = "SpillKit", color = "#e5484d" }, -- red
	{ id = "stat_kit", name = "StatKit", color = "#7cd6ff" }, -- sky
	{ id = "stroke_kit", name = "StrokeKit", color = "#ffc9e0" }, -- blush
	{ id = "tree_kit", name = "TreeKit", color = "#7f9c4a" }, -- moss
	{ id = "turn_kit", name = "TurnKit", color = "#c08a5c" }, -- copper
	{ id = "unlock_kit", name = "UnlockKit", color = "#5ad368" }, -- green
	{ id = "wallet_kit", name = "WalletKit", color = "#f4c531" }, -- gold
	{ id = "warmup_kit", name = "WarmupKit", color = "#ff5e3a" }, -- ember
}

local icons = {
	-- bot_kit
	Bot3D = { "robot" },
	BotBrain = { "brain" },
	BotDebug = { "bug" },
	BotDifficulty = { "bars" },
	BotGoal3D = { "flag" },
	BotMode = { "gear" },
	BotOption = { "signpost" },
	BotWeapon = { "crosshair" },

	-- command_kit
	GameCommands = { "prompt" },

	-- deck_kit
	CardData = { "card" },
	CardPile = { "card_pile" },
	Deck = { "card_deck" },
	HandView = { "card_fan" },

	-- dice_kit
	DiceRoller = { "dice_pair" },
	DiceTray3D = { "dice_tray" },
	DieData = { "die" },
	DieFace = { "die_face" },

	-- filter_kit
	FilterStyle = { "palette_tiles" },
	ScreenFilter = { "filtered_screen" },
	ScreenWarp3D = { "air_waves" },

	-- fire_kit
	FlameStyle = { "flame_colors" },
	Flames2D = { "bonfire", dim = "2d" },
	Flames3D = { "bonfire", dim = "3d" },

	-- fsm_kit
	FsmMachine = { "state_graph" },
	FsmState = { "state" },

	-- gesture_kit
	GestureArea = { "pointing_hand" },

	-- graph_kit
	LinkGraph2D = { "linked_points", dim = "2d" },
	LinkGraph3D = { "linked_points", dim = "3d" },
	LinkGraphMap = { "linked_window" },

	-- grass_kit
	GrassClear3D = { "grass_gap" },
	GrassClearing = { "grass_gaps" },
	GrassField3D = { "tuft" },
	GrassGround = { "grass_ground" },
	GrassLook = { "grass_look" },
	GrassMap = { "painted_map" },
	GrassMesh = { "blade_mesh" },
	GrassQuality = { "blade_levels" },
	GrassStain = { "splat" },
	GrassStainMap3D = { "splat_map" },
	GrassSway = { "bent_tree" },
	GrassWind = { "wind" },
	GrassWindParticles = { "wind", badge = "slots" },
	GrassWindTicker = { "wind", badge = "burst" },

	-- grid_kit
	GridBoard = { "checker" },
	GridCursor = { "cell_cursor" },
	GridFog = { "fog" },
	GridLayout = { "grid_sheet" },
	GridOutline = { "board_ring" },
	GridPathCursor = { "cell_cursor", badge = "turn" },
	GridView3D = { "iso_tile" },

	-- ground_kit
	GroundLayer = { "soil_slice" },
	GroundMark = { "sole" },
	GroundSteps3D = { "footsteps" },
	SoftGround3D = { "dented_ground" },

	-- hair_kit
	HairCardMesh = { "hair_card" },
	HairLocks3D = { "hair_locks" },
	HairShells3D = { "fur_shells" },
	HairStrandKind = { "strands_wavy" },
	HairStrands = { "strand_atlas" },

	-- impostor_kit
	Impostor3D = { "tree_photo" },
	ImpostorSet = { "photo_stack" },
	ImpostorStudio = { "photo_camera" },

	-- jiggle_kit
	Jiggle3D = { "jelly" },
	JiggleProfile = { "spring" },
	JiggleSphere3D = { "ball" },

	-- mist_kit
	MistBanks3D = { "mist_tall" },
	MistField3D = { "mist_low" },
	MistMap = { "mist_map" },
	MistPush = { "mist_push" },
	MistStirrer3D = { "mist_swirl" },
	-- mp_kit
	MpActor = { "pawn" },
	MpBootMenu = { "menu_window" },
	MpCustomPipe = { "pipe" },
	MpFlow = { "flow" },
	MpGame = { "gamepad" },
	MpInput = { "dpad" },
	MpInviteLabel = { "envelope" },
	MpLanBeacon = { "beacon" },
	MpLeaveButton = { "exit" },
	MpLobbyClient = { "monitor" },
	MpLobbyConfig = { "house", badge = "knob", dx = -1, dy = -1 },
	MpLobbyEndpoint = { "plug" },
	MpLobbyScreen = { "lobby_window" },
	MpLobbyServer = { "rack" },
	MpLocalSeat = { "chair" },
	MpLocalServer = { "monitor_rack" },
	MpMatch = { "trophy" },
	MpMatchAgent = { "ticket" },
	MpMatchGate = { "door" },
	MpMatchLauncher = { "rocket" },
	MpMatchmaker = { "pair" },
	MpNetConfig = { "sliders" },
	MpNetQuality = { "pulse" },
	MpOrders = { "move_list" },
	MpOnline = { "cloud" },
	MpProcessRunner = { "terminal" },
	MpProcessRunnerStub = { "terminal_hollow" },
	MpReplicate = { "copy" },
	MpRoomDirectory = { "rooms" },
	MpRoomRules = { "checklist" },
	MpRoomServer = { "house_rack" },
	MpSeatBots = { "robot", badge = "slots" },
	MpSeatState = { "braces", badge = "dim" },
	MpSlotSpawner = { "pawn", badge = "slots", dx = -2, dy = -1 },
	MpSpawner = { "pawn", badge = "plus", dx = -2, dy = -1 },
	MpStartButton = { "play_button" },
	MpState = { "braces" },
	MpWaitingLabel = { "hourglass" },
	MpWorld = { "globe" },
	MpWorldLoader = { "globe", badge = "down", dx = -1, dy = -1 },
	MpWorldReady = { "globe", badge = "check", dx = -1, dy = -1 },
	MpWorldRef = { "globe", badge = "link", dx = -1, dy = -1 },

	-- perception_kit
	PerceptionSensor2D = { "eye", dim = "2d", dy = -2 },
	PerceptionSensor3D = { "eye", dim = "3d", dy = -2 },
	PerceptionTarget2D = { "bullseye", dim = "2d", dx = -1, dy = -1 },
	PerceptionTarget3D = { "bullseye", dim = "3d", dx = -1, dy = -1 },

	-- plat_kit
	PlatMotor = { "jump" },

	-- post_kit
	PostKick = { "shockwave" },
	PostPreset = { "bars" },
	PostStack = { "lens" },
	-- prop_kit
	PropBatch3D = { "forest" },
	PropField3D = { "tree_field" },
	PropFlatGround = { "slab" },
	PropGround = { "hill" },
	PropKeepOut = { "no_entry" },
	PropMask = { "mask" },
	PropNavBake = { "zones", badge = "check", dx = -1, dy = -1 },
	PropNavZones2D = { "zones", dim = "2d", dx = -1, dy = -1 },
	PropNavZones3D = { "zones", dim = "3d", dx = -1, dy = -1 },
	PropTree3D = { "leafy_tree" },
	PropTreeLevels = { "tree_levels" },
	PropRayGround = { "ray_ground" },
	PropScatter2D = { "scatter", dim = "2d", dx = -1, dy = -1 },
	PropScatter3D = { "scatter", dim = "3d", dx = -1, dy = -1 },
	PropScatterRules = { "clusters" },
	PropVariant = { "pine_rock" },

	-- rts_kit
	RtsArcFormation = { "formation_arc" },
	RtsArmedCommand = { "crosshair" },
	RtsArmedPreview = { "reticle_dashed" },
	RtsCamera2D = { "camera", dim = "2d", dy = -2 },
	RtsCamera3D = { "camera", dim = "3d", dy = -2 },
	RtsCameraEffect = { "camera", badge = "burst", dy = -3 },
	RtsCommandCard = { "card_grid" },
	RtsCommandCatalog = { "stack_commands" },
	RtsCommandCue = { "cue" },
	RtsCommandInput = { "chevrons", badge = "cursor", dx = -2, dy = -2 },
	RtsCommandRig = { "toolbox" },
	RtsCommandState = { "leds" },
	RtsCommandType = { "command_tile" },
	RtsCueSet = { "stack_cues" },
	RtsCursorSkin = { "cursor_skin" },
	RtsFormation = { "formation" },
	RtsFormationCatalog = { "stack_formations" },
	RtsGroupKeys = { "key" },
	RtsMenuEntry = { "entry" },
	RtsOrderButton = { "mouse" },
	RtsOrderInput = { "order_arrow", badge = "cursor", dx = -1, dy = -3 },
	RtsOrderMenu = { "menu_popup" },
	RtsOrders = { "orders" },
	RtsPing2D = { "ping", dim = "2d", dx = -1, dy = -1 },
	RtsPing3D = { "ping", dim = "3d", dx = -1, dy = -1 },
	RtsPointer = { "cursor" },
	RtsRadialAnimator = { "ring_play" },
	RtsRadialDecor = { "pie" },
	RtsRadialLayout = { "ring_center" },
	RtsRadialMenu = { "ring_segments" },
	RtsRadialRing = { "ring_arc" },
	RtsRadialRings = { "ring_dots" },
	RtsRadialSlot = { "slot" },
	RtsRefusalReason = { "bubble_x" },
	RtsRowFormation = { "formation_rows" },
	RtsSelectInput = { "marquee", badge = "cursor", dx = -1, dy = -1 },
	RtsSelection = { "marquee" },
	RtsTargetProbe = { "magnifier" },
	RtsUnit = { "unit" },
	RtsWedgeFormation = { "formation_wedge" },

	-- roto_kit
	RotoBeat = { "stair_steps" },
	Rotoscope = { "film_strip" },

	-- sky_kit
	SkyAtmosphere = { "air_globe" },
	SkyAurora = { "aurora" },
	SkyCloudBuffer = { "cloud_buffer" },
	SkyCloudPass = { "cloud_peak" },
	SkyCloudPuffs3D = { "puffs" },
	SkyCloudShadows = { "cloud_shadow" },
	SkyClouds = { "cloud_deck" },
	SkyComposer = { "layer_stack" },
	SkyDayCycle = { "sun_moon" },
	SkyGradient = { "gradient" },
	SkyHaze = { "haze" },
	SkyHills = { "mountains" },
	SkyLayer = { "layer_sheet" },
	SkyLightning = { "bolt" },
	SkyMoon = { "crescent" },
	SkyPalette = { "swatches" },
	SkyPanorama = { "picture" },
	SkyPlanet = { "ringed_planet" },
	SkyPuffProfile = { "puffs_small", badge = "knob", dx = -1, dy = -1 },
	SkyRays = { "sunbeams" },
	SkyRecipe = { "layer_list" },
	SkySpace = { "galaxy" },
	SkyStars = { "stars" },
	SkySun = { "sun" },
	SkyVolumetric = { "cloud_volume" },
	SkyWeather = { "rain_cloud" },

	-- spill_kit
	SpillPool3D = { "puddle" },
	SpillSource3D = { "drops" },
	SpillType = { "flask" },

	-- stat_kit
	StatBlock = { "stat_sheet" },
	StatModifier = { "plus_minus" },

	-- stroke_kit
	Stroke2D = { "slash", dim = "2d" },
	Stroke3D = { "slash", dim = "3d" },
	StrokeStyle = { "claw_marks" },

	-- tree_kit
	TreeRecipe = { "tree_card" },
	TreeScan = { "leafy_branch" },
	TreeSpecies = { "full_tree" },

	-- turn_kit
	TurnClock = { "clock" },
	TurnSeat = { "chair" },

	-- unlock_kit
	UnlockEntry = { "padlock_open" },
	UnlockTree = { "tech_tree" },
	UnlockTreeView = { "tech_tree_window" },

	-- wallet_kit
	Wallet = { "pouch" },
	WalletSubstitute = { "exchange" },

	-- warmup_kit
	Warmup = { "flame" },
	WarmupScreen = { "loading_bar" },
}

return { kits = kits, icons = icons }
