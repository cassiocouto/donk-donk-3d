extends CanvasLayer
class_name LevelUpOverlay
## Level-up screen. Pauses the sim and offers three distinct upgrade cards.
## Pick with Left/Right (or the mouse) and confirm with Enter, or press 1/2/3
## directly. Emits `chosen` with the picked upgrade, then frees itself.

signal chosen(upgrade)

var _choices: Array = []
var _cards: Array[PanelContainer] = []
var _index: int = 0


func setup(choices: Array) -> void:
	_choices = choices


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var veil := UI.veil(0.78)
	root.add_child(veil)

	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_top = 0.5
	box.anchor_right = 0.5
	box.anchor_bottom = 0.5
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	root.add_child(box)

	box.add_child(UI.label(Locale.t("levelup.title"), 44, UI.ACCENT))
	box.add_child(UI.label(Locale.t("levelup.choose"), 22, UI.DIM))

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 16)
	box.add_child(spacer)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)

	for i in _choices.size():
		var card := _make_card(_choices[i], i + 1)
		card.gui_input.connect(_on_card_input.bind(i))
		card.mouse_entered.connect(func(): _set_index(i))
		row.add_child(card)
		_cards.append(card)

	_refresh()


func _make_card(upgrade, number: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(200, 240)
	card.mouse_filter = Control.MOUSE_FILTER_STOP

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vb)

	var icon := UI.label(upgrade.icon, 64, UI.ACCENT)
	vb.add_child(icon)
	var name_l := UI.label(Locale.t(upgrade.name_key), 24, UI.TEXT)
	vb.add_child(name_l)

	var desc := Label.new()
	desc.text = Locale.t(upgrade.desc_key)
	desc.add_theme_font_size_override("font_size", 17)
	desc.add_theme_color_override("font_color", UI.DIM)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(170, 60)
	vb.add_child(desc)

	vb.add_child(UI.label("[%d]" % number, 16, UI.DIM))
	return card


func _card_style(selected: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.15, 0.14, 0.19, 0.96) if selected else Color(0.1, 0.09, 0.13, 0.9)
	sb.set_border_width_all(3 if selected else 1)
	sb.border_color = UI.ACCENT if selected else Color(0.3, 0.28, 0.35)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(14)
	return sb


func _set_index(i: int) -> void:
	_index = clampi(i, 0, _cards.size() - 1)
	_refresh()


func _refresh() -> void:
	for i in _cards.size():
		_cards[i].add_theme_stylebox_override("panel", _card_style(i == _index))


func _on_card_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		_set_index(i)
		_pick()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("move_left"):
		_set_index((_index - 1 + _cards.size()) % _cards.size())
	elif event.is_action_pressed("move_right"):
		_set_index((_index + 1) % _cards.size())
	elif event.is_action_pressed("ui_confirm_key") or event.is_action_pressed("ui_accept"):
		# Consume the confirm (A) so it can't also reach gameplay as "interact".
		get_viewport().set_input_as_handled()
		_pick()
	elif event.is_action_pressed("select_1"):
		_set_index(0)
		_pick()
	elif event.is_action_pressed("select_2") and _cards.size() > 1:
		_set_index(1)
		_pick()
	elif event.is_action_pressed("select_3") and _cards.size() > 2:
		_set_index(2)
		_pick()


func _pick() -> void:
	if _index < 0 or _index >= _choices.size():
		return
	chosen.emit(_choices[_index])
	queue_free()
