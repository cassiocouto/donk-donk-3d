extends Node
## Global game configuration and toggles (autoloaded as `GameConfig`).
##
## Holds the LIVE display/feel/audio settings the rest of the game reads:
## fullscreen, the retro low-res render, screen shake and the bus volumes.
## Every setter emits `changed(setting)` so open screens (and SaveState, which
## persists them) can react. Load/save lives in SaveState, not here.

signal changed(setting: String)

const GAME_VERSION := "0.3.0"

## Default logical window size (16:9). Resizable at runtime; F11 toggles
## fullscreen.
const DEFAULT_WINDOW_SIZE := Vector2i(1280, 720)

## Internal render resolution used when `retro_lowres` is on.
const RETRO_RESOLUTION := Vector2i(640, 360)

## Audio buses the settings expose. Created at startup if the project has no
## bus layout yet; silent until the audio pass (0.8.0) adds sounds to them.
const BUSES: PackedStringArray = ["Master", "Music", "SFX"]

## When true, the arena renders the 3D world into a low internal resolution
## SubViewport and upscales it with nearest-neighbour for a crunchy retro
## look. Flip to false for a clean, crisp render.
var retro_lowres: bool = true

## Screen shake on hits and big moments (off for motion-sensitive players).
var screen_shake: bool = true

var _is_fullscreen: bool = false


func _ready() -> void:
	_ensure_buses()
	# Make sure the window starts at the intended logical size.
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_size(DEFAULT_WINDOW_SIZE)


func _ensure_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, b)
			AudioServer.set_bus_send(idx, "Master")


func is_fullscreen() -> bool:
	return _is_fullscreen


func set_fullscreen(on: bool) -> void:
	_is_fullscreen = on
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	changed.emit("fullscreen")


func toggle_fullscreen() -> void:
	set_fullscreen(not _is_fullscreen)


func set_retro_lowres(on: bool) -> void:
	retro_lowres = on
	changed.emit("retro")


func toggle_retro_lowres() -> void:
	set_retro_lowres(not retro_lowres)


func set_screen_shake(on: bool) -> void:
	screen_shake = on
	changed.emit("screen_shake")


## Linear volume 0..1 of bus `bus` (one of BUSES).
func get_volume(bus: String) -> float:
	var idx := AudioServer.get_bus_index(bus)
	if idx == -1 or AudioServer.is_bus_mute(idx):
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(idx)), 0.0, 1.0)


func set_volume(bus: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx == -1:
		return
	var v := clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, v <= 0.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))
	changed.emit("volume")
