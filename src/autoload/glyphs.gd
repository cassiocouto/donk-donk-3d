extends Node
## Button prompts that follow the active input device (autoloaded as `Glyphs`).
##
## Tracks whether the player last used a gamepad or the keyboard/mouse and
## names each prompt for that device: "A" vs "Enter", "Start" vs "Esc", ...
## The names are translation keys (`glyph.pad.<name>` / `glyph.kb.<name>`), so
## they localise like any other string. Use `t(key)` instead of `Locale.t(key)`
## for any string with a `{confirm}`-style placeholder, and refresh on
## `device_changed` (screens already refresh on `Locale.locale_changed`).
##
## Starts on the gamepad when one is connected — the game is controller-first.

signal device_changed(gamepad: bool)

## Every prompt placeholder a string may use.
const NAMES: PackedStringArray = [
	"nav", "move", "confirm", "back", "interact", "pause", "adjust", "quit", "lang",
	"camera", "debug",
]

var gamepad: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep tracking over paused menus
	gamepad = not Input.get_connected_joypads().is_empty()


func _input(event: InputEvent) -> void:
	var pad: bool = event is InputEventJoypadButton \
		or (event is InputEventJoypadMotion and absf(event.axis_value) > Tuning.GLYPH_AXIS_THRESHOLD)
	var kb: bool = (event is InputEventKey and event.pressed) \
		or (event is InputEventMouseButton and event.pressed)
	if pad and not gamepad:
		set_gamepad(true)
	elif kb and gamepad:
		set_gamepad(false)


func set_gamepad(on: bool) -> void:
	if on == gamepad:
		return
	gamepad = on
	device_changed.emit(gamepad)


## The current device's name for prompt `glyph` (one of NAMES).
func name_of(glyph: String) -> String:
	return Locale.t(("glyph.pad." if gamepad else "glyph.kb.") + glyph)


## All placeholders for the current device, ready for String.format().
func params() -> Dictionary:
	var d := {}
	for n in NAMES:
		d[n] = name_of(n)
	return d


## Locale.t with every prompt placeholder filled for the current device.
func t(key: String, extra: Dictionary = {}) -> String:
	var p := params()
	p.merge(extra, true)
	return Locale.t(key, p)
