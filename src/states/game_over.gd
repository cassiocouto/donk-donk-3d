extends Node
## Game Over: dim arena backdrop, a big "You Died", the run's stats (each
## marked "NEW BEST" when it beat the saved record), the best run so far, and a
## Retry (same character) / Main Menu choice.

var _options := [
	{"key": "gameover.retry", "action": "retry"},
	{"key": "gameover.menu", "action": "menu"},
]
var _index: int = 0
var _rows: Array[Label] = []
var _caret_t: float = 0.0
var _stat_labels := {}
var _best_label: Label
var _best_params := {}


func _ready() -> void:
	var backdrop := MenuBackdrop.new()
	backdrop.orbit_speed = 0.04
	add_child(backdrop)

	var cl := UI.layer()
	add_child(cl)
	cl.add_child(UI.veil(0.72))

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(root)

	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_top = 0.5
	box.anchor_right = 0.5
	box.anchor_bottom = 0.5
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	root.add_child(box)

	box.add_child(UI.label(Locale.t("gameover.title"), 56, UI.DANGER))

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	box.add_child(spacer)

	# Stats grid: value (left) / label (right).
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(grid)

	_add_stat_row(grid, "time", _format_time(RunState.last_time_survived), "gameover.time")
	_add_stat_row(grid, "stage", str(RunState.last_stage), "gameover.stage")
	_add_stat_row(grid, "level", str(RunState.last_level), "gameover.level")
	_add_stat_row(grid, "kills", str(RunState.last_kills), "gameover.kills")

	var t := int(SaveState.best_time)
	_best_label = UI.label("", 20, UI.DIM)
	_best_params = {"time": "%02d:%02d" % [t / 60, t % 60], "stage": SaveState.best_stage,
		"level": SaveState.best_level}
	box.add_child(_best_label)

	var spacer2 := Control.new()
	spacer2.custom_minimum_size = Vector2(0, 20)
	box.add_child(spacer2)

	for opt in _options:
		var row := UI.label("", 32)
		box.add_child(row)
		_rows.append(row)

	Locale.locale_changed.connect(func(_l): _refresh())
	_refresh()


func _add_stat_row(grid: GridContainer, key: String, value: String, label_key: String) -> void:
	var v := UI.label(value, 26, UI.ACCENT)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.custom_minimum_size = Vector2(120, 0)
	grid.add_child(v)
	var l := UI.label("", 26, UI.DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	grid.add_child(l)
	# "NEW BEST" when this run beat the saved record for the stat.
	var mark := UI.label("", 18, UI.ACCENT2)
	mark.custom_minimum_size = Vector2(110, 0)
	grid.add_child(mark)
	_stat_labels[key] = {"label": l, "label_key": label_key, "mark": mark,
		"beat": bool(RunState.last_beat.get(key, false))}


func _process(delta: float) -> void:
	_caret_t += delta
	_update_rows()


func _refresh() -> void:
	for key in _stat_labels:
		var row: Dictionary = _stat_labels[key]
		row["label"].text = Locale.t(row["label_key"])
		row["mark"].text = Locale.t("gameover.new_best") if row["beat"] else ""
	_best_label.text = Locale.t("gameover.best", _best_params)
	_update_rows()


func _update_rows() -> void:
	var pulse := 0.5 + 0.5 * sin(_caret_t * 6.0)
	for i in _rows.size():
		var text := Locale.t(_options[i]["key"])
		if i == _index:
			_rows[i].text = "> %s <" % text
			_rows[i].add_theme_color_override("font_color", UI.ACCENT.lerp(UI.TEXT, 1.0 - pulse))
		else:
			_rows[i].text = text
			_rows[i].add_theme_color_override("font_color", UI.DIM)


func _format_time(seconds: float) -> String:
	var s := int(seconds)
	return "%02d:%02d" % [s / 60, s % 60]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("move_up"):
		_index = (_index - 1 + _options.size()) % _options.size()
	elif event.is_action_pressed("move_down"):
		_index = (_index + 1) % _options.size()
	elif event.is_action_pressed("ui_confirm_key") or event.is_action_pressed("ui_accept"):
		_activate()
	elif event.is_action_pressed("toggle_fullscreen"):
		GameConfig.toggle_fullscreen()


func _activate() -> void:
	match _options[_index]["action"]:
		"retry":
			# Same character; RunState.selected_character is unchanged.
			SceneManager.change_to(SceneManager.PLAY)
		"menu":
			SceneManager.change_to(SceneManager.MAIN_MENU)
