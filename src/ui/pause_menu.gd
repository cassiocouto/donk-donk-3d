extends CanvasLayer
class_name PauseMenu
## Pause overlay: Resume / Settings / Quit to Menu. Up/Down + A / Enter pick;
## Start / B / Esc resume; Y / Q quits straight to the menu. Emits `resumed`
## when dismissed; the play scene owns the actual pause state.

signal resumed

const OPTIONS := [
	{"key": "pause.resume", "action": "resume"},
	{"key": "pause.settings", "action": "settings"},
	{"key": "pause.quit", "action": "quit"},
]

var index: int = 0
## The settings overlay while it's open (it takes the input meanwhile).
var settings: SettingsMenu

var _rows: Array[Label] = []
var _hint: Label
var _caret_t: float = 0.0


func _ready() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	root.add_child(UI.veil(0.7))

	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_top = 0.5
	box.anchor_right = 0.5
	box.anchor_bottom = 0.5
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	root.add_child(box)

	box.add_child(UI.label(Locale.t("pause.title"), 44, UI.ACCENT))
	for _o in OPTIONS:
		var row := UI.label("", 28)
		box.add_child(row)
		_rows.append(row)
	_hint = UI.label("", 18, UI.DIM)
	box.add_child(_hint)
	Glyphs.device_changed.connect(func(_pad): _paint())
	_paint()


func _process(delta: float) -> void:
	_caret_t += delta
	_paint()


func _paint() -> void:
	_hint.text = Glyphs.t("pause.hint")
	var pulse := 0.5 + 0.5 * sin(_caret_t * 6.0)
	for i in _rows.size():
		var text := Locale.t(OPTIONS[i]["key"])
		if i == index:
			_rows[i].text = "> %s <" % text
			_rows[i].add_theme_color_override("font_color", UI.ACCENT.lerp(UI.TEXT, 1.0 - pulse))
		else:
			_rows[i].text = text
			_rows[i].add_theme_color_override("font_color", UI.DIM)


func activate() -> void:
	match OPTIONS[index]["action"]:
		"resume":
			_resume()
		"settings":
			settings = SettingsMenu.new()
			settings.closed.connect(func(): settings = null)
			add_child(settings)
		"quit":
			_quit()


func _resume() -> void:
	resumed.emit()
	queue_free()


func _quit() -> void:
	get_tree().paused = false
	SceneManager.change_to(SceneManager.MAIN_MENU)


func _unhandled_input(event: InputEvent) -> void:
	if settings:
		return
	# Consume everything we act on, so the same press (A) can't also reach
	# gameplay as "interact" once the game unpauses.
	if event.is_action_pressed("move_up"):
		index = (index - 1 + OPTIONS.size()) % OPTIONS.size()
	elif event.is_action_pressed("move_down"):
		index = (index + 1) % OPTIONS.size()
	elif event.is_action_pressed("ui_confirm_key") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		activate()
	elif event.is_action_pressed("pause") or event.is_action_pressed("back"):
		get_viewport().set_input_as_handled()
		_resume()
	elif event.is_action_pressed("quit_to_menu"):
		get_viewport().set_input_as_handled()
		_quit()
