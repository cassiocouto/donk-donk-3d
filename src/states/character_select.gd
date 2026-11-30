extends Node
class_name CharacterSelect
## Character Select — the signature screen.
##
## A grid of portrait tiles (5 unlocked + locked Frost) on the left; the
## highlighted fighter shown as a full, idling 3D model on a pedestal on the
## right, with name, role and a wrapped blurb. Keyboard / WASD + mouse hover to
## highlight, Enter to confirm (locked = a denied nudge), Esc to go back.

var _roster: Array[CharacterDef] = []
var _index: int = 0
var _tiles: Array[PanelContainer] = []

# Right-side 3D preview
var _preview_viewport: SubViewport
var _model_holder: Node3D
var _turntable: float = 0.0

# Right-side text
var _name_label: Label
var _role_label: Label
var _blurb_label: Label
var _weapon_label: Label
var _locked_label: Label
var _preview_container: Control
var _title_label: Label
var _hint_label: Label
var _confirm_hint: Label

var _nudge: float = 0.0


func _ready() -> void:
	_roster = Roster.playable()
	# Start on the last fighter played, else the first available one.
	_index = -1
	var last: CharacterDef = RunState.selected_character as CharacterDef
	for i in _roster.size():
		if last and _roster[i].id == last.id and SaveState.is_available(_roster[i]):
			_index = i
	if _index < 0:
		for i in _roster.size():
			if SaveState.is_available(_roster[i]):
				_index = i
				break

	add_child(MenuBackdrop.new())

	var cl := UI.layer()
	add_child(cl)
	cl.add_child(UI.veil(0.62))

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(root)

	_build_title(root)
	_build_grid(root)
	_build_preview(root)
	_build_hints(root)

	Locale.locale_changed.connect(func(_l): _refresh())
	Glyphs.device_changed.connect(func(_pad): _refresh())
	_refresh()


func _build_title(root: Control) -> void:
	_title_label = UI.label("", 40, UI.ACCENT)
	_title_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_title_label.anchor_right = 1.0
	_title_label.offset_top = 28
	_title_label.offset_bottom = 80
	root.add_child(_title_label)


func _build_grid(root: Control) -> void:
	var grid := GridContainer.new()
	grid.columns = Roster.GRID_COLUMNS
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 20)
	grid.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	grid.anchor_top = 0.5
	grid.anchor_bottom = 0.5
	grid.grow_vertical = Control.GROW_DIRECTION_BOTH
	grid.offset_left = 80
	root.add_child(grid)

	for i in _roster.size():
		var def := _roster[i]
		var tile := PanelContainer.new()
		tile.custom_minimum_size = Vector2(128, 150)
		tile.add_theme_stylebox_override("panel", _tile_style(false))

		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 6)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(vb)

		var portrait := TextureRect.new()
		portrait.texture = load(def.portrait_path())
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size = Vector2(96, 96)
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var available := SaveState.is_available(def)
		if not available:
			portrait.modulate = Color(0.6, 0.66, 0.78, 0.8)
		vb.add_child(portrait)

		var name_l := UI.label(Locale.t(def.name_key), 18,
			UI.DIM if not available else UI.TEXT)
		vb.add_child(name_l)

		# Hover / click to highlight.
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		tile.gui_input.connect(_on_tile_input.bind(i))
		tile.mouse_entered.connect(func(): _set_index(i))

		grid.add_child(tile)
		_tiles.append(tile)


func _build_preview(root: Control) -> void:
	# Container on the right that hosts the isolated 3D preview.
	_preview_container = Control.new()
	_preview_container.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_preview_container.anchor_left = 0.52
	_preview_container.anchor_right = 1.0
	_preview_container.anchor_top = 0.16
	_preview_container.anchor_bottom = 0.96
	_preview_container.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.add_child(_preview_container)

	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_preset(Control.PRESET_TOP_WIDE)
	svc.anchor_right = 1.0
	svc.offset_left = 40
	svc.offset_right = -40
	svc.custom_minimum_size = Vector2(360, 420)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_container.add_child(svc)

	_preview_viewport = SubViewport.new()
	_preview_viewport.own_world_3d = true
	_preview_viewport.transparent_bg = true
	_preview_viewport.size = Vector2i(420, 480)
	svc.add_child(_preview_viewport)

	# Independent lighting for the bust.
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.05, 0.09, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.62, 0.7)
	env.ambient_light_energy = 0.7
	we.environment = env
	_preview_viewport.add_child(we)

	var key := DirectionalLight3D.new()
	key.rotation = Vector3(deg_to_rad(-35), deg_to_rad(-30), 0)
	key.light_energy = 1.2
	_preview_viewport.add_child(key)

	var cam := Camera3D.new()
	cam.fov = 42.0
	_preview_viewport.add_child(cam)
	# look_at needs the node in-tree (it uses the global transform).
	cam.position = Vector3(0, 20, 82)
	cam.look_at(Vector3(0, 16, 0), Vector3.UP)

	# Pedestal
	var pedestal := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 22.0
	cyl.bottom_radius = 26.0
	cyl.height = 6.0
	pedestal.mesh = cyl
	pedestal.position.y = -3.0
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.16, 0.15, 0.2)
	pedestal.material_override = pmat
	_preview_viewport.add_child(pedestal)

	_model_holder = Node3D.new()
	_preview_viewport.add_child(_model_holder)

	# Text under the preview.
	var text_box := VBoxContainer.new()
	text_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	text_box.anchor_top = 1.0
	text_box.anchor_bottom = 1.0
	text_box.offset_top = -214
	text_box.offset_left = 30
	text_box.offset_right = -30
	text_box.add_theme_constant_override("separation", 4)
	_preview_container.add_child(text_box)

	_name_label = UI.label("", 34, UI.ACCENT)
	text_box.add_child(_name_label)
	_role_label = UI.label("", 20, UI.ACCENT2)
	text_box.add_child(_role_label)

	_blurb_label = Label.new()
	_blurb_label.add_theme_font_size_override("font_size", 18)
	_blurb_label.add_theme_color_override("font_color", UI.TEXT)
	_blurb_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_blurb_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_blurb_label.custom_minimum_size = Vector2(0, 60)
	text_box.add_child(_blurb_label)

	_weapon_label = UI.label("", 17, UI.ACCENT)
	text_box.add_child(_weapon_label)

	_locked_label = UI.label("", 24, UI.DANGER)
	text_box.add_child(_locked_label)


func _build_hints(root: Control) -> void:
	_hint_label = UI.label("", 18, UI.DIM)
	_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint_label.anchor_top = 1.0
	_hint_label.anchor_bottom = 1.0
	_hint_label.offset_top = -42
	_hint_label.offset_bottom = -20
	root.add_child(_hint_label)

	_confirm_hint = UI.label("", 18, UI.ACCENT)
	_confirm_hint.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_confirm_hint.offset_left = 80
	_confirm_hint.offset_top = 92
	_confirm_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	root.add_child(_confirm_hint)


func _process(delta: float) -> void:
	_turntable += delta * 0.6
	if _model_holder:
		_model_holder.rotation.y = _turntable
	if _nudge > 0.0:
		_nudge = maxf(0.0, _nudge - delta * 6.0)
		if _preview_container:
			_preview_container.position.x = sin(_nudge * 40.0) * 12.0 * _nudge


func _set_index(i: int) -> void:
	if i == _index:
		return
	_index = clampi(i, 0, _roster.size() - 1)
	_refresh()


func _refresh() -> void:
	_title_label.text = Locale.t("charselect.title")
	_hint_label.text = Glyphs.t("charselect.hint")
	_confirm_hint.text = "%s  [%s]      %s  [%s]" % [
		Locale.t("charselect.confirm"), Glyphs.name_of("confirm"),
		Locale.t("charselect.back"), Glyphs.name_of("back")]

	for i in _tiles.size():
		_tiles[i].add_theme_stylebox_override("panel", _tile_style(i == _index))

	var def := _roster[_index]
	_name_label.text = Locale.t(def.name_key)
	_role_label.text = Locale.t(def.role_key)
	_blurb_label.text = Locale.t(def.blurb_key)
	_weapon_label.text = weapon_text(def)
	_locked_label.text = _locked_text(def)

	_swap_model(def)


## The fighter's signature weapon and starting stats, two lines.
static func weapon_text(def: CharacterDef) -> String:
	return Locale.t("weapon." + def.weapon) + "\n" + Locale.t("charselect.stats", {
		"hp": int(def.max_hp), "speed": int(def.move_speed), "damage": int(def.damage)})


## "LOCKED" plus how to unlock, or "" for a playable fighter.
func _locked_text(def: CharacterDef) -> String:
	if SaveState.is_available(def):
		return ""
	var t := Locale.t("charselect.locked")
	if def.unlock_stage > 0:
		t += "\n" + Locale.t("charselect.unlock_hint", {"n": def.unlock_stage})
	return t


func _swap_model(def: CharacterDef) -> void:
	if _model_holder == null:
		return
	for c in _model_holder.get_children():
		c.queue_free()
	var scene: PackedScene = load(def.model_path())
	if scene:
		var model := scene.instantiate()
		if not SaveState.is_available(def):
			_tint_icy(model)
		_model_holder.add_child(model)
		ModelAnim.new(model).loop("idle")


## Give a locked fighter a cold, frozen tint by overriding albedo toward ice.
static func _tint_icy(node: Node) -> void:
	if node is MeshInstance3D and node.material_override is StandardMaterial3D:
		var m: StandardMaterial3D = (node.material_override as StandardMaterial3D).duplicate()
		m.albedo_color = m.albedo_color.lerp(Color(0.7, 0.85, 1.0), 0.55)
		node.material_override = m
	for c in node.get_children():
		_tint_icy(c)


func _tile_style(selected: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.13, 0.18, 0.9) if selected else Color(0.10, 0.09, 0.13, 0.8)
	sb.set_border_width_all(3 if selected else 1)
	sb.border_color = UI.ACCENT if selected else Color(0.3, 0.28, 0.35)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	return sb


func _on_tile_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		_set_index(i)
		_confirm()


func _unhandled_input(event: InputEvent) -> void:
	var cols := Roster.GRID_COLUMNS
	if event.is_action_pressed("move_left"):
		_set_index((_index - 1 + _roster.size()) % _roster.size())
	elif event.is_action_pressed("move_right"):
		_set_index((_index + 1) % _roster.size())
	elif event.is_action_pressed("move_up"):
		_set_index(clampi(_index - cols, 0, _roster.size() - 1))
	elif event.is_action_pressed("move_down"):
		_set_index(clampi(_index + cols, 0, _roster.size() - 1))
	elif event.is_action_pressed("ui_confirm_key") or event.is_action_pressed("ui_accept"):
		_confirm()
	elif event.is_action_pressed("back"):
		SceneManager.change_to(SceneManager.MAIN_MENU)
	elif event.is_action_pressed("toggle_language"):
		Locale.cycle()
	elif event.is_action_pressed("toggle_fullscreen"):
		GameConfig.toggle_fullscreen()


func _confirm() -> void:
	var def := _roster[_index]
	if not SaveState.is_available(def):
		_nudge = 1.0  # denied nudge (the panel already says how to unlock)
		return
	RunState.selected_character = def
	SceneManager.change_to(SceneManager.PLAY)
