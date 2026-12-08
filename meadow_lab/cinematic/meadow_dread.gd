extends Node3D

## The meadow as a horror beat: meadow.tscn with HourDread playing over it as soon as the scene opens.
## This script joins them, as meadow.gd joins the meadow: the day stands still at `start_hour`, each
## strike moves it on by an hour, on the hour (the hands, the sun and the sky jump with it), and the
## last strike brings a lightning strike. The help and the settings panel are hidden.

@export var day: SkyDayCycle
@export var weather: SkyWeather
@export var dread: HourDread
## Hidden while it plays.
@export var overlays: Array[CanvasLayer] = []
## The hour it begins at: with HourDread's 7 strikes, 17:00 ends at midnight.
@export_range(0.0, 24.0, 1.0, "suffix:h") var start_hour := 17.0


func _ready() -> void:
	day.running = false
	day.hour = start_hour
	for overlay in overlays:
		overlay.visible = false
	dread.struck.connect(_on_struck)
	dread.finished.connect(_on_finished)


func _on_struck(_strike: int, _strikes: int) -> void:
	day.hour = fposmod(roundf(day.hour) + 1.0, 24.0)


func _on_finished() -> void:
	weather.strike()
