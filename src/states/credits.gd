extends Node
## Credits: who made the game, the engine and where the art comes from, over
## the orbiting arena backdrop. A / Enter flips to the licence page — the Godot
## Engine MIT licence and its third-party components, read from the engine
## itself (Engine.get_license_text / get_copyright_info), so a shipped build
## always carries the right notices. B / Esc goes back (licences -> credits ->
## main menu). Entries mirror CREDITS.md; new art packs go in both.

## Credits entries: [heading key, body key or literal]. A body starting with
## "@" is a literal (names are not translated).
const ENTRIES := [
	["credits.design", "@cassiocouto"],
	["credits.engine", "credits.engine_body"],
	["credits.art", "credits.art_body"],
	["credits.audio", "credits.audio_body"],
]

var showing_licenses: bool = false

var _credits_box: VBoxContainer
var _licenses: ScrollContainer
var _license_label: Label
var _hint: Label


func _ready() -> void:
	var backdrop := MenuBackdrop.new()
	backdrop.orbit_speed = 0.05
	add_child(backdrop)

	var cl := UI.layer()
	add_child(cl)
	cl.add_child(UI.veil(0.75))

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(root)

	_credits_box = VBoxContainer.new()
	_credits_box.anchor_left = 0.5
	_credits_box.anchor_top = 0.5
	_credits_box.anchor_right = 0.5
	_credits_box.anchor_bottom = 0.5
	_credits_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_credits_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_credits_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_credits_box.add_theme_constant_override("separation", 10)
	root.add_child(_credits_box)

	_licenses = ScrollContainer.new()
	_licenses.set_anchors_preset(Control.PRESET_FULL_RECT)
	_licenses.offset_left = 120
	_licenses.offset_right = -120
	_licenses.offset_top = 60
	_licenses.offset_bottom = -70
	_licenses.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_licenses.visible = false
	root.add_child(_licenses)
	_license_label = Label.new()
	_license_label.add_theme_font_size_override("font_size", 16)
	_license_label.add_theme_color_override("font_color", UI.TEXT)
	_license_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_license_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_licenses.add_child(_license_label)

	_hint = UI.label("", 18, UI.DIM)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_top = -46
	_hint.offset_bottom = -22
	root.add_child(_hint)

	Locale.locale_changed.connect(func(_l): _refresh())
	Glyphs.device_changed.connect(func(_pad): _refresh())
	_refresh()


func _refresh() -> void:
	for c in _credits_box.get_children():
		c.queue_free()
	_credits_box.add_child(UI.label(Locale.t("credits.title"), 48, UI.ACCENT))
	_credits_box.add_child(UI.label(Locale.t("credits.game",
		{"version": GameConfig.GAME_VERSION}), 22, UI.DIM))
	for e in ENTRIES:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 8)
		_credits_box.add_child(gap)
		_credits_box.add_child(UI.label(Locale.t(e[0]), 20, UI.ACCENT2))
		var body: String = e[1]
		_credits_box.add_child(UI.label(
			body.substr(1) if body.begins_with("@") else Locale.t(body), 24, UI.TEXT))
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 16)
	_credits_box.add_child(gap2)
	_credits_box.add_child(UI.label(Locale.t("credits.thanks"), 28, UI.ACCENT))
	_license_label.text = license_text()
	_hint.text = Glyphs.t("credits.hint_licenses" if showing_licenses else "credits.hint")


## The engine's licence plus every bundled third-party component, from the
## engine itself.
static func license_text() -> String:
	var parts := PackedStringArray()
	parts.append("Godot Engine\n\n" + Engine.get_license_text())
	var names := PackedStringArray()
	for info in Engine.get_copyright_info():
		names.append(str(info.get("name", "")))
	parts.append(Locale.t("credits.third_party") + "\n" + ", ".join(names))
	parts.append(Locale.t("credits.third_party_full"))
	return "\n\n".join(parts)


func set_licenses(on: bool) -> void:
	showing_licenses = on
	_credits_box.visible = not on
	_licenses.visible = on
	_licenses.scroll_vertical = 0
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if showing_licenses:
		if event.is_action_pressed("move_down"):
			_licenses.scroll_vertical += Tuning.CREDITS_SCROLL_STEP
		elif event.is_action_pressed("move_up"):
			_licenses.scroll_vertical -= Tuning.CREDITS_SCROLL_STEP
		elif event.is_action_pressed("back") or event.is_action_pressed("ui_confirm_key") \
				or event.is_action_pressed("ui_accept"):
			set_licenses(false)
		return
	if event.is_action_pressed("ui_confirm_key") or event.is_action_pressed("ui_accept"):
		set_licenses(true)
	elif event.is_action_pressed("back"):
		SceneManager.change_to(SceneManager.MAIN_MENU)
	elif event.is_action_pressed("toggle_language"):
		Locale.cycle()
