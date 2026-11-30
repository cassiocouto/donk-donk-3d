extends CanvasLayer
class_name DebugOverlay
## Dev overlay toggled with F3 / gamepad Back (debug builds only): FPS, draw
## calls, entity counts, flow-field rebuilds, the current map and its density
## tier, and the engine time scale (hit-stop / slow motion). Reads the play
## scene's `debug_stats()` a few times a second; never touches gameplay.

var game: Node = null

var _label: Label
var _t: float = 0.0


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	var panel := PanelContainer.new()
	panel.position = Vector2(20, 112)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.6)
	bg.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", bg)
	add_child(panel)
	_label = UI.label("", 16, Color("#a0ffa0"))
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	panel.add_child(_label)
	refresh()


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = Tuning.DEBUG_REFRESH
		refresh()


func refresh() -> void:
	var s: Dictionary = game.debug_stats() if game else {}
	var v: int = s.get("variant", -1)
	var lines := [
		"%s  %d" % [Locale.t("debug.fps"), Engine.get_frames_per_second()],
		"%s  %d" % [Locale.t("debug.draw_calls"),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)],
		"%s  %d" % [Locale.t("debug.enemies"), s.get("enemies", 0)],
		"%s  %d" % [Locale.t("debug.projectiles"), s.get("projectiles", 0)],
		"%s  %d" % [Locale.t("debug.gems"), s.get("gems", 0)],
		"%s  %d" % [Locale.t("debug.flow"), s.get("flow", 0)],
		"%s  %d (%d)" % [Locale.t("debug.map"), v, Maps.tier_of(v) if v >= 0 else -1],
		"%s  %.2f" % [Locale.t("debug.time_scale"), Engine.time_scale],
	]
	_label.text = "\n".join(lines)


## The overlay's current text (tests).
func text() -> String:
	return _label.text
