extends CanvasLayer
class_name PauseMenu
## Pause overlay. Pauses the sim and offers Resume (Esc) / Quit to Menu (Q).
## Emits `resumed` when dismissed; the play scene owns the actual pause state.

signal resumed


func _ready() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	root.add_child(UI.veil(0.7))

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

	box.add_child(UI.label(Locale.t("pause.title"), 44, UI.ACCENT))
	box.add_child(UI.label(Glyphs.t("pause.resume"), 26, UI.TEXT))
	box.add_child(UI.label(Glyphs.t("pause.quit"), 26, UI.DIM))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_confirm_key") \
			or event.is_action_pressed("back"):
		# Consume it, so the same press (A) can't also reach gameplay as
		# "interact" once the game unpauses.
		get_viewport().set_input_as_handled()
		resumed.emit()
		queue_free()
	elif event.is_action_pressed("quit_to_menu"):
		get_tree().paused = false
		SceneManager.change_to(SceneManager.MAIN_MENU)
