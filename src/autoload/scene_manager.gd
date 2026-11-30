extends Node
## Simple state-machine style screen switcher (autoloaded as `SceneManager`).
##
## This is the port of the original prototype's screen state machine: every
## screen is a `.tscn` and we swap the active one under a persistent root. A
## short fade masks the transition. Screens never reference each other directly;
## they ask the SceneManager to change.

## Canonical scene paths, so call sites stay symbolic instead of stringly-typed.
const SPLASH := "res://src/states/splash.tscn"
const MAIN_MENU := "res://src/states/main_menu.tscn"
const CHARACTER_SELECT := "res://src/states/character_select.tscn"
const PLAY := "res://src/states/play.tscn"
const GAME_OVER := "res://src/states/game_over.tscn"
const CREDITS := "res://src/states/credits.tscn"

const FADE_TIME := 0.28

var _current: Node = null
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _switching: bool = false


func _ready() -> void:
	_build_fade_overlay()


func _build_fade_overlay() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 128
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.058824, 0.05098, 0.078431, 1.0)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.modulate.a = 0.0
	_fade_layer.add_child(_fade_rect)


## Switch to `scene_path` (one of the constants above) with a fade. Any prior
## screen is freed. `pause_mode` is reset so a screen switched to from a paused
## game runs normally.
func change_to(scene_path: String) -> void:
	if _switching:
		return
	_switching = true
	get_tree().paused = false

	var tween := create_tween()
	tween.tween_property(_fade_rect, "modulate:a", 1.0, FADE_TIME)
	await tween.finished

	if is_instance_valid(_current):
		_current.queue_free()
		_current = null
	# Also clear anything a boot scene parked under the tree root.
	var root := get_tree().current_scene
	if root and root != _current:
		root.queue_free()

	var packed: PackedScene = load(scene_path)
	_current = packed.instantiate()
	get_tree().root.add_child(_current)
	get_tree().current_scene = _current

	var tween_out := create_tween()
	tween_out.tween_property(_fade_rect, "modulate:a", 0.0, FADE_TIME)
	await tween_out.finished
	_switching = false


func quit_game() -> void:
	get_tree().quit()
