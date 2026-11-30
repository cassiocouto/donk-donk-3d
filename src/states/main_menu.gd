extends Node
## Main Menu: live orbiting 3D arena backdrop under a dark veil, the logo, a
## vertical Start / Settings / Credits / Quit list with animated carets, footer, hint and a language
## toggle indicator (L).

var _options := [
	{"key": "menu.start", "action": "start"},
	{"key": "menu.settings", "action": "settings"},
	{"key": "menu.credits", "action": "credits"},
	{"key": "menu.quit", "action": "quit"},
]
var _index: int = 0
var _rows: Array[Label] = []
var _footer: Label
var _hint: Label
var _lang: Label
var _caret_t: float = 0.0
## The settings overlay while it's open.
var settings: SettingsMenu


func _ready() -> void:
	add_child(MenuBackdrop.new())

	var cl := UI.layer()
	add_child(cl)
	cl.add_child(UI.veil(0.5))

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(root)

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

	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/logo.png")
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(460, 260)
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.add_child(logo)

	for opt in _options:
		var row := UI.label("", 34)
		box.add_child(row)
		_rows.append(row)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 20)
	box.add_child(spacer)

	_hint = UI.label("", 18, UI.DIM)
	box.add_child(_hint)

	# Footer + language indicator pinned to the bottom.
	_footer = UI.label("", 18, UI.DIM)
	_footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_footer.anchor_top = 1.0
	_footer.anchor_bottom = 1.0
	_footer.offset_top = -46
	_footer.offset_bottom = -22
	root.add_child(_footer)

	_lang = UI.label("", 18, UI.ACCENT)
	_lang.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_lang.anchor_left = 1.0
	_lang.anchor_right = 1.0
	_lang.offset_left = -140
	_lang.offset_top = 20
	_lang.offset_right = -20
	_lang.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_lang)

	Locale.locale_changed.connect(_on_locale_changed)
	Glyphs.device_changed.connect(func(_pad): _refresh_text())
	_refresh_text()


func _process(delta: float) -> void:
	_caret_t += delta
	_update_rows()


func _on_locale_changed(_loc: String) -> void:
	_refresh_text()


func _refresh_text() -> void:
	_footer.text = Locale.t("menu.footer", {"version": GameConfig.GAME_VERSION})
	_hint.text = Glyphs.t("menu.hint")
	_lang.text = "%s  [%s]" % [Locale.current_label(), Glyphs.name_of("lang")]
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


func _unhandled_input(event: InputEvent) -> void:
	if settings:
		return
	if event.is_action_pressed("move_up"):
		_index = (_index - 1 + _options.size()) % _options.size()
	elif event.is_action_pressed("move_down"):
		_index = (_index + 1) % _options.size()
	elif event.is_action_pressed("ui_confirm_key") or event.is_action_pressed("ui_accept"):
		_activate()
	elif event.is_action_pressed("toggle_language"):
		Locale.cycle()
	elif event.is_action_pressed("toggle_fullscreen"):
		GameConfig.toggle_fullscreen()
	elif event.is_action_pressed("back"):
		SceneManager.quit_game()


func _activate() -> void:
	match _options[_index]["action"]:
		"start":
			SceneManager.change_to(SceneManager.CHARACTER_SELECT)
		"credits":
			SceneManager.change_to(SceneManager.CREDITS)
		"settings":
			settings = SettingsMenu.new()
			settings.closed.connect(func(): settings = null)
			add_child(settings)
		"quit":
			SceneManager.quit_game()
