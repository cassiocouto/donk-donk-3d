extends CanvasLayer
class_name HUD
## In-game HUD: a top XP bar, an HP bar, level, stage, run timer and kill
## count, a red hurt vignette flashed when the player is struck, and the stage
## gate's widgets: charge bar + context prompt, an edge pointer toward the gate,
## the "Stage N" banner and a fade-from-black after a stage swap. Pure display —
## the play scene / stage director push values in.

var _xp_fill: ColorRect
var _hp_fill: ColorRect
var _hp_bg_w: float = 260.0
var _level_label: Label
var _kills_label: Label
var _time_label: Label
var _hint_label: Label
var _vignette: ColorRect
var _hurt_t: float = 0.0

var _root: Control
var _stage_label: Label
var _gate_box: VBoxContainer
var _gate_prompt: Label
var _gate_bar_bg: ColorRect
var _gate_fill: ColorRect
var _gate_bar_w: float = 360.0
var _pointer: Polygon2D
var _banner: Label
var _banner_sub: Label
var _banner_t: float = 0.0
var _fade: ColorRect
var _flash: ColorRect
var _toast: Label
var _toast_t: float = 0.0
var _tip_panel: PanelContainer
var _tip_label: Label
var _tip_key: String = ""
var _tip_t: float = 0.0


func _ready() -> void:
	layer = 6
	_build()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_root = root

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

	_stage_label = UI.label("", 20, UI.TEXT)
	_stage_label.position = Vector2(20, 80)
	_stage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	root.add_child(_stage_label)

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
	_hint_label = UI.label(Glyphs.t("play.hint"), 16, UI.DIM)
	Glyphs.device_changed.connect(func(_pad): _hint_label.text = Glyphs.t("play.hint"))
	_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint_label.anchor_top = 1.0
	_hint_label.anchor_bottom = 1.0
	_hint_label.offset_top = -34
	_hint_label.offset_bottom = -14
	root.add_child(_hint_label)

	# --- Gate: prompt + charge bar (bottom-center, above the hint) ---
	_gate_box = VBoxContainer.new()
	_gate_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_gate_box.anchor_left = 0.5
	_gate_box.anchor_right = 0.5
	_gate_box.anchor_top = 1.0
	_gate_box.anchor_bottom = 1.0
	_gate_box.offset_left = -_gate_bar_w * 0.5
	_gate_box.offset_right = _gate_bar_w * 0.5
	_gate_box.offset_top = -110
	_gate_box.offset_bottom = -44
	_gate_box.alignment = BoxContainer.ALIGNMENT_END
	_gate_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_gate_box)
	_gate_prompt = UI.label("", 22, UI.ACCENT)
	_gate_box.add_child(_gate_prompt)
	_gate_bar_bg = ColorRect.new()
	_gate_bar_bg.color = Color(0.1, 0.09, 0.13, 0.9)
	_gate_bar_bg.custom_minimum_size = Vector2(_gate_bar_w, 14)
	_gate_box.add_child(_gate_bar_bg)
	_gate_fill = ColorRect.new()
	_gate_fill.color = Color("#ffb040")
	_gate_fill.size = Vector2(0, 14)
	_gate_bar_bg.add_child(_gate_fill)
	_gate_box.visible = false

	# --- Gate pointer (screen edge, toward an off-screen gate) ---
	_pointer = Polygon2D.new()
	_pointer.polygon = PackedVector2Array([Vector2(16, 0), Vector2(-9, -11), Vector2(-9, 11)])
	_pointer.color = Color("#6ad0ff")
	_pointer.visible = false
	root.add_child(_pointer)

	# --- Stage banner (centre) ---
	_banner = UI.label("", 56, UI.ACCENT)
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.anchor_left = 0.0
	_banner.anchor_right = 1.0
	_banner.anchor_top = 0.32
	_banner.anchor_bottom = 0.32
	_banner.visible = false
	root.add_child(_banner)
	_banner_sub = UI.label("", 24, UI.TEXT)
	_banner_sub.anchor_left = 0.0
	_banner_sub.anchor_right = 1.0
	_banner_sub.anchor_top = 0.32
	_banner_sub.anchor_bottom = 0.32
	_banner_sub.offset_top = 70
	_banner_sub.visible = false
	root.add_child(_banner_sub)

	# --- Toast (unlocks; under the timer) ---
	_toast = UI.label("", 26, Color("#80d0f0"))
	_toast.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast.anchor_right = 1.0
	_toast.offset_top = 64
	_toast.visible = false
	root.add_child(_toast)

	# --- Tutorial tip (first run; top-centre panel) ---
	_tip_panel = PanelContainer.new()
	_tip_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_tip_panel.anchor_left = 0.5
	_tip_panel.anchor_right = 0.5
	_tip_panel.offset_top = 104
	_tip_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tip_bg := StyleBoxFlat.new()
	tip_bg.bg_color = Color(0.1, 0.09, 0.13, 0.85)
	tip_bg.border_color = UI.ACCENT
	tip_bg.set_border_width_all(2)
	tip_bg.set_corner_radius_all(6)
	tip_bg.set_content_margin_all(12)
	_tip_panel.add_theme_stylebox_override("panel", tip_bg)
	_tip_label = UI.label("", 22, UI.TEXT)
	_tip_panel.add_child(_tip_label)
	_tip_panel.visible = false
	root.add_child(_tip_panel)
	Glyphs.device_changed.connect(func(_pad): _render_tip())

	# --- Hurt vignette ---
	_vignette = ColorRect.new()
	_vignette.color = Color(0.8, 0.1, 0.1, 0.0)
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_vignette)

	# --- White flash (door slam) ---
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)

	# --- Stage-swap fade (on top of everything) ---
	_fade = ColorRect.new()
	_fade.color = Color(0.058824, 0.05098, 0.078431, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade)


func _process(delta: float) -> void:
	if _hurt_t > 0.0:
		_hurt_t = maxf(0.0, _hurt_t - delta)
		_vignette.color.a = 0.45 * (_hurt_t / 0.4)
	if _tip_t > 0.0:
		_tip_t = maxf(0.0, _tip_t - delta)
		_tip_panel.modulate.a = clampf(_tip_t / 0.5, 0.0, 1.0)
		_tip_panel.visible = _tip_t > 0.0
	if _toast_t > 0.0:
		_toast_t = maxf(0.0, _toast_t - delta)
		_toast.modulate.a = clampf(_toast_t / 0.5, 0.0, 1.0)
		_toast.visible = _toast_t > 0.0
	if _banner_t > 0.0:
		_banner_t = maxf(0.0, _banner_t - delta)
		var a := clampf(_banner_t / 0.5, 0.0, 1.0)  # fade out over the last 0.5 s
		_banner.modulate.a = a
		_banner_sub.modulate.a = a
		if _banner_t <= 0.0:
			_banner.visible = false
			_banner_sub.visible = false


func set_stage(stage: int) -> void:
	_stage_label.text = "%s %d" % [Locale.t("hud.stage"), stage]


## Gate widgets for the gate's `state` (Gate.State), `charge` 0..1, and whether
## the player stands in its zone.
func set_gate_status(state: int, charge: float, inside: bool) -> void:
	var prompt := ""
	var show_bar := false
	match state:
		Gate.State.IDLE:
			prompt = Glyphs.t("gate.activate") if inside else ""
		Gate.State.CHARGING:
			prompt = Locale.t("gate.charging") if inside else Locale.t("gate.return")
			show_bar = true
		Gate.State.READY:
			prompt = Glyphs.t("gate.close") if inside else Locale.t("gate.ready")
			show_bar = true
	_gate_prompt.text = prompt
	_gate_box.visible = prompt != "" or show_bar
	_gate_bar_bg.visible = show_bar
	_gate_fill.size.x = _gate_bar_w * clampf(charge, 0.0, 1.0)
	_gate_fill.color = Color("#60ff90") if state == Gate.State.READY else Color("#ffb040")


## Show/hide the edge pointer; `angle` is screen-space radians (0 = right,
## +PI/2 = down).
func set_gate_pointer(show: bool, angle: float) -> void:
	_pointer.visible = show
	if not show:
		return
	var size := _root.size
	var dir := Vector2(cos(angle), sin(angle))
	_pointer.position = size * 0.5 + Vector2(dir.x * size.x * 0.44, dir.y * size.y * 0.40)
	_pointer.rotation = angle


func show_banner(title: String, subtitle: String = "") -> void:
	_banner.text = title
	_banner_sub.text = subtitle
	_banner.visible = true
	_banner_sub.visible = subtitle != ""
	_banner.modulate.a = 1.0
	_banner_sub.modulate.a = 1.0
	_banner_t = Tuning.STAGE_BANNER_TIME


## A white flash that fades out (plays over a paused sim).
func flash_white() -> void:
	_flash.color.a = 0.75
	create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(
		_flash, "color:a", 0.0, 0.4)


## A short announcement under the timer (e.g. a fighter unlocked).
func show_toast(text: String) -> void:
	_toast.text = text
	_toast.visible = true
	_toast.modulate.a = 1.0
	_toast_t = Tuning.TOAST_TIME


## A tutorial tip (translation key; prompts follow the active device).
func show_tip(key: String) -> void:
	_tip_key = key
	_tip_t = Tuning.TUTORIAL_TIP_TIME
	_tip_panel.modulate.a = 1.0
	_tip_panel.visible = true
	_render_tip()


func hide_tip() -> void:
	_tip_t = 0.0
	_tip_panel.visible = false


func _render_tip() -> void:
	if _tip_key != "":
		_tip_label.text = Glyphs.t(_tip_key)


func tip_text() -> String:
	return _tip_label.text if _tip_panel.visible else ""


func toast_text() -> String:
	return _toast.text if _toast.visible else ""


## Cut to black and fade back in (masks the stage swap).
func fade_in() -> void:
	_fade.color.a = 1.0
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_fade, "color:a", 0.0, Tuning.STAGE_FADE_TIME)


## Read-only state for tests.
func gate_prompt_text() -> String:
	return _gate_prompt.text if _gate_box.visible else ""


func set_hp(hp: float, max_hp: float) -> void:
	var frac := 0.0 if max_hp <= 0.0 else clampf(hp / max_hp, 0.0, 1.0)
	_hp_fill.size.x = _hp_bg_w * frac
	_hp_fill.color = Color("#e05050").lerp(Color("#50c050"), frac)


## Level-up pop: the level label punches up and flashes, the XP bar glows.
func punch_level() -> void:
	_level_label.pivot_offset = _level_label.size * Vector2(0.0, 0.5)
	var tw := create_tween().set_ignore_time_scale(true).set_parallel(true)
	_level_label.scale = Vector2(1.7, 1.7)
	_level_label.modulate = Color(2.0, 2.0, 2.0)
	tw.tween_property(_level_label, "scale", Vector2.ONE, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_level_label, "modulate", Color.WHITE, 0.35)
	_xp_fill.color = Color.WHITE
	tw.tween_property(_xp_fill, "color", UI.ACCENT, 0.45)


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
