extends CanvasLayer
class_name HUD
## In-game HUD: a top XP bar, an HP bar, level, run timer and kill count, plus a
## red hurt vignette flashed when the player is struck. Pure display — the play
## scene pushes values in.

var _xp_fill: ColorRect
var _hp_fill: ColorRect
var _hp_bg_w: float = 260.0
var _level_label: Label
var _kills_label: Label
var _time_label: Label
var _hint_label: Label
var _vignette: ColorRect
var _hurt_t: float = 0.0


func _ready() -> void:
	layer = 6
	_build()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- XP bar (full width, top) ---
	var xp_bg := ColorRect.new()
	xp_bg.color = Color(0.1, 0.09, 0.13, 0.9)
	xp_bg.set_anchors_preset(Control.PRESET_TOP_WIDE)
	xp_bg.anchor_right = 1.0
	xp_bg.offset_bottom = 10.0
	root.add_child(xp_bg)

	_xp_fill = ColorRect.new()
	_xp_fill.color = UI.ACCENT
	_xp_fill.anchor_right = 0.0
	_xp_fill.offset_bottom = 10.0
	xp_bg.add_child(_xp_fill)

	# --- HP bar + level (top-left) ---
	var hp_bg := ColorRect.new()
	hp_bg.color = Color(0.1, 0.09, 0.13, 0.9)
	hp_bg.position = Vector2(20, 24)
	hp_bg.size = Vector2(_hp_bg_w, 20)
	root.add_child(hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.color = Color("#e05050")
	_hp_fill.position = Vector2(0, 0)
	_hp_fill.size = Vector2(_hp_bg_w, 20)
	hp_bg.add_child(_hp_fill)

	_level_label = UI.label("", 22, UI.ACCENT)
	_level_label.position = Vector2(20, 50)
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	root.add_child(_level_label)

	# --- Timer (top-center) ---
	_time_label = UI.label("", 30, UI.TEXT)
	_time_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_time_label.anchor_right = 1.0
	_time_label.offset_top = 20
	root.add_child(_time_label)

	# --- Kills (top-right) ---
	_kills_label = UI.label("", 22, UI.TEXT)
	_kills_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_kills_label.anchor_left = 1.0
	_kills_label.anchor_right = 1.0
	_kills_label.offset_left = -240
	_kills_label.offset_right = -20
	_kills_label.offset_top = 24
	_kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_kills_label)

	# --- Hint (bottom) ---
	_hint_label = UI.label(Locale.t("play.hint"), 16, UI.DIM)
	_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint_label.anchor_top = 1.0
	_hint_label.anchor_bottom = 1.0
	_hint_label.offset_top = -34
	_hint_label.offset_bottom = -14
	root.add_child(_hint_label)

	# --- Hurt vignette ---
	_vignette = ColorRect.new()
	_vignette.color = Color(0.8, 0.1, 0.1, 0.0)
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_vignette)


func _process(delta: float) -> void:
	if _hurt_t > 0.0:
		_hurt_t = maxf(0.0, _hurt_t - delta)
		_vignette.color.a = 0.45 * (_hurt_t / 0.4)


func set_hp(hp: float, max_hp: float) -> void:
	var frac := 0.0 if max_hp <= 0.0 else clampf(hp / max_hp, 0.0, 1.0)
	_hp_fill.size.x = _hp_bg_w * frac
	_hp_fill.color = Color("#e05050").lerp(Color("#50c050"), frac)


func set_xp(xp: int, to_level: int, level: int) -> void:
	var frac := 0.0 if to_level <= 0 else clampf(float(xp) / float(to_level), 0.0, 1.0)
	_xp_fill.anchor_right = frac
	_level_label.text = "%s %d" % [Locale.t("hud.level"), level]


func set_time(seconds: float) -> void:
	var s := int(seconds)
	_time_label.text = "%02d:%02d" % [s / 60, s % 60]


func set_kills(kills: int) -> void:
	_kills_label.text = "%s  %d" % [Locale.t("hud.kills"), kills]


func flash_hurt() -> void:
	_hurt_t = 0.4
