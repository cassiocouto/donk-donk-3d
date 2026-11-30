extends CanvasLayer
class_name StageSummary
## Stage-clear summary, shown between the door closing and the next stage (the
## sim is paused meanwhile). Lists the stage's time, kills, followers and the
## gems vacuumed at the door; A / Enter / F continues. Input is ignored for
## Tuning.STAGE_SUMMARY_INPUT_DELAY so a mashed button can't skip it unread.
## Emits `continued`, then frees itself.

signal continued

## {stage, time, kills, followers, gems} — see StageDirector._on_gate_closed.
var stats: Dictionary = {}

var _age: float = 0.0


func setup(p_stats: Dictionary) -> void:
	stats = p_stats


func _ready() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.add_child(UI.veil(0.72))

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

	box.add_child(UI.label(Locale.t("summary.title", {"n": stats.get("stage", 1)}), 48,
		Color("#60ff90")))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 48)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	var s := int(stats.get("time", 0.0))
	_row(grid, "summary.time", "%02d:%02d" % [s / 60, s % 60])
	_row(grid, "summary.kills", str(stats.get("kills", 0)))
	_row(grid, "summary.followers", str(stats.get("followers", 0)))
	_row(grid, "summary.gems", "+%d XP" % stats.get("gems", 0))

	box.add_child(UI.label(Locale.t("summary.continue"), 26, UI.ACCENT))

	# Fade in (the sim is paused, so the tween must run regardless).
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.25)


func _row(grid: GridContainer, key: String, value: String) -> void:
	var k := UI.label(Locale.t(key), 26, UI.DIM)
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	grid.add_child(k)
	var v := UI.label(value, 26, UI.TEXT)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	grid.add_child(v)


func _process(delta: float) -> void:
	_age += delta


## Accepting input yet? (tests poll this before pressing continue)
func accepts_input() -> bool:
	return _age >= Tuning.STAGE_SUMMARY_INPUT_DELAY


func _unhandled_input(event: InputEvent) -> void:
	if not accepts_input():
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_confirm_key") \
			or event.is_action_pressed("ui_accept"):
		# Consume it, so the same press can't reach the next stage's gate.
		get_viewport().set_input_as_handled()
		continued.emit()
		queue_free()
