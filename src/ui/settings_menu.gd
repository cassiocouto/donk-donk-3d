extends CanvasLayer
class_name SettingsMenu
## Settings overlay, opened from the Main Menu and the Pause menu.
##
## Rows: language, fullscreen, retro filter, screen shake, and the Master /
## Music / SFX volumes (the buses exist; they stay silent until the audio
## pass). Up/Down picks a row, Left/Right changes it, A / Enter toggles,
## B / Esc / Start closes. Every change goes straight to GameConfig / Locale,
## which apply it live; SaveState persists it. Emits `closed`, then frees itself.
## Consumes the input it handles, so the screen underneath never sees it.

signal closed

const ROWS := [
	{"id": "language", "key": "settings.language"},
	{"id": "fullscreen", "key": "settings.fullscreen"},
	{"id": "retro", "key": "settings.retro"},
	{"id": "shake", "key": "settings.shake"},
	{"id": "Master", "key": "settings.vol_master"},
	{"id": "Music", "key": "settings.vol_music"},
	{"id": "SFX", "key": "settings.vol_sfx"},
	{"id": "back", "key": "settings.back"},
]

var index: int = 0

var _names: Array[Label] = []
var _values: Array[Label] = []
var _title: Label
var _hint: Label
var _caret_t: float = 0.0


func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	root.add_child(UI.veil(0.85))

	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_top = 0.5
	box.anchor_right = 0.5
	box.anchor_bottom = 0.5
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 22)
	root.add_child(box)

	_title = UI.label("", 44, UI.ACCENT)
	box.add_child(_title)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 60)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	for r in ROWS:
		var n := UI.label("", 26, UI.DIM)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		n.custom_minimum_size = Vector2(320, 0)
		grid.add_child(n)
		_names.append(n)
		var v := UI.label("", 26, UI.TEXT)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.custom_minimum_size = Vector2(220, 0)
		grid.add_child(v)
		_values.append(v)

	_hint = UI.label("", 18, UI.DIM)
	box.add_child(_hint)

	Locale.locale_changed.connect(func(_l): _refresh())
	Glyphs.device_changed.connect(func(_pad): _refresh())
	_refresh()


func _process(delta: float) -> void:
	_caret_t += delta
	_paint_rows()


func _refresh() -> void:
	_title.text = Locale.t("settings.title")
	_hint.text = Glyphs.t("settings.hint")
	for i in ROWS.size():
		_values[i].text = value_text(ROWS[i]["id"])
	_paint_rows()


func _paint_rows() -> void:
	var pulse := 0.5 + 0.5 * sin(_caret_t * 6.0)
	for i in ROWS.size():
		var label := Locale.t(ROWS[i]["key"])
		var on := i == index
		_names[i].text = ("> %s" % label) if on else label
		_names[i].add_theme_color_override("font_color",
			UI.ACCENT.lerp(UI.TEXT, 1.0 - pulse) if on else UI.DIM)


## What row `id` currently shows on the right.
func value_text(id: String) -> String:
	match id:
		"language":
			return "< %s >" % Locale.t("lang." + Locale.current())
		"fullscreen":
			return _on_off(GameConfig.is_fullscreen())
		"retro":
			return _on_off(GameConfig.retro_lowres)
		"shake":
			return _on_off(GameConfig.screen_shake)
		"Master", "Music", "SFX":
			return "< %d%% >" % roundi(GameConfig.get_volume(id) * 100.0)
	return ""


func _on_off(v: bool) -> String:
	return Locale.t("settings.on" if v else "settings.off")


## Change the selected row by `dir` (-1 / +1; toggles ignore the sign).
func adjust(dir: int) -> void:
	var id: String = ROWS[index]["id"]
	match id:
		"language":
			var all := Locale.AVAILABLE
			var i := all.find(Locale.current())
			Locale.set_locale(all[(i + dir + all.size()) % all.size()])
		"fullscreen":
			GameConfig.toggle_fullscreen()
		"retro":
			GameConfig.toggle_retro_lowres()
		"shake":
			GameConfig.set_screen_shake(not GameConfig.screen_shake)
		"Master", "Music", "SFX":
			var v := GameConfig.get_volume(id) + dir * Tuning.SETTINGS_VOLUME_STEP
			GameConfig.set_volume(id, snappedf(clampf(v, 0.0, 1.0), Tuning.SETTINGS_VOLUME_STEP))
	_refresh()


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	var handled := true
	if event.is_action_pressed("move_up"):
		index = (index - 1 + ROWS.size()) % ROWS.size()
	elif event.is_action_pressed("move_down"):
		index = (index + 1) % ROWS.size()
	elif event.is_action_pressed("move_left"):
		adjust(-1)
	elif event.is_action_pressed("move_right"):
		adjust(1)
	elif event.is_action_pressed("ui_confirm_key") or event.is_action_pressed("ui_accept"):
		if ROWS[index]["id"] == "back":
			close()
		else:
			adjust(1)
	elif event.is_action_pressed("back") or event.is_action_pressed("pause"):
		close()
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
