extends Control
## Splash screen: dark backdrop, fading-in logo, tagline and a blinking
## "press any key". Auto-advances after a few seconds; any key/click skips.

const AUTO_ADVANCE := 6.0

var _prompt: Label
var _elapsed: float = 0.0
var _advanced: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 24)
	# Center the VBox on screen.
	box.anchor_left = 0.5
	box.anchor_top = 0.5
	box.anchor_right = 0.5
	box.anchor_bottom = 0.5
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(box)

	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/logo.png")
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(560, 320)
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.modulate.a = 0.0
	box.add_child(logo)

	var tagline := UI.label(Locale.t("splash.tagline"), 26, UI.DIM)
	box.add_child(tagline)

	_prompt = UI.label(Locale.t("splash.prompt_pad" if Glyphs.gamepad else "splash.prompt"),
		22, UI.ACCENT)
	box.add_child(_prompt)

	# Fade the logo in.
	var tw := create_tween()
	tw.tween_property(logo, "modulate:a", 1.0, 1.2)


func _process(delta: float) -> void:
	_elapsed += delta
	# Blink the prompt.
	if _prompt:
		_prompt.modulate.a = 0.35 + 0.65 * (0.5 + 0.5 * sin(_elapsed * 4.0))
	if _elapsed >= AUTO_ADVANCE:
		_advance()


func _unhandled_input(event: InputEvent) -> void:
	if _advanced:
		return
	if (event is InputEventKey and event.pressed) \
			or (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventJoypadButton and event.pressed):
		_advance()


func _advance() -> void:
	if _advanced:
		return
	_advanced = true
	SceneManager.change_to(SceneManager.MAIN_MENU)
