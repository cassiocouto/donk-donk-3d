extends Node
## Global, persisted-ish game configuration and toggles.
##
## Autoloaded as `GameConfig`. Holds window/display preferences and the
## handful of "director" switches (retro low-res render, etc.) that the rest
## of the game reads. Kept deliberately tiny; this is not a save system.

const GAME_VERSION := "0.1.0"

## Default logical window size (16:9). Resizable at runtime; F11 toggles
## fullscreen.
const DEFAULT_WINDOW_SIZE := Vector2i(1280, 720)

## When true, the arena renders the 3D world into a low internal resolution
## SubViewport and upscales it with nearest-neighbour for a crunchy retro
## look (the 3D analogue of the original's fixed internal-surface trick).
## Flip to false for a clean, crisp render.
var retro_lowres: bool = true

## Screen shake on hits and big moments. Exposed in Settings (0.3.0); off for
## players sensitive to motion.
var screen_shake: bool = true

## Internal render resolution used when `retro_lowres` is on.
const RETRO_RESOLUTION := Vector2i(640, 360)

var _is_fullscreen: bool = false


func _ready() -> void:
	# Make sure the window starts at the intended logical size.
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_size(DEFAULT_WINDOW_SIZE)


func toggle_fullscreen() -> void:
	_is_fullscreen = not _is_fullscreen
	var mode := (
		DisplayServer.WINDOW_MODE_FULLSCREEN
		if _is_fullscreen
		else DisplayServer.WINDOW_MODE_WINDOWED
	)
	DisplayServer.window_set_mode(mode)


func toggle_retro_lowres() -> void:
	retro_lowres = not retro_lowres
