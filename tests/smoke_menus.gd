extends Node
## Headless smoke test for the menu screens.
##
## Runs as a real scene (so autoloads are present). Instantiates each menu
## screen, lets it live for a few frames, and asserts it builds without script
## errors. Run with:
##   godot --headless res://tests/smoke_menus.tscn
##
## Prints "SMOKE PASS" / "SMOKE FAIL" and sets the process exit code.

const SCENES := [
	"res://src/states/splash.tscn",
	"res://src/states/main_menu.tscn",
	"res://src/states/character_select.tscn",
	"res://src/states/game_over.tscn",
]


func _ready() -> void:
	# Never touch the player's real save file.
	SaveState.use_file("user://smoke_menus_save.cfg")
	_run()


func _expect(name: String, cond: bool) -> bool:
	print(("  ok  " if cond else "  FAIL ") + name)
	return cond


func _run() -> void:
	var ok := true
	for path in SCENES:
		var packed: PackedScene = load(path)
		if packed == null:
			print("  FAIL load ", path)
			ok = false
			continue
		var inst := packed.instantiate()
		add_child(inst)
		for _i in 12:
			await get_tree().process_frame
		print("  ok  ", path, "  (", inst.get_child_count(), " children)")
		inst.queue_free()
		await get_tree().process_frame

	# Exercise the localization toggle path too.
	Locale.cycle()
	Locale.cycle()

	# Prompts follow the last-used device (controller-first).
	var menu: Node = load("res://src/states/main_menu.tscn").instantiate()
	add_child(menu)
	await get_tree().process_frame
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_LEFT_SHOULDER
	pad.pressed = true
	Input.parse_input_event(pad)
	await get_tree().process_frame
	ok = _expect("pad press -> gamepad prompts", Glyphs.gamepad
		and Glyphs.name_of("confirm") == Locale.t("glyph.pad.confirm")
		and menu._hint.text == Glyphs.t("menu.hint")
		and menu._hint.text.contains(Locale.t("glyph.pad.confirm"))) and ok
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SHIFT
	key.pressed = true
	Input.parse_input_event(key)
	await get_tree().process_frame
	ok = _expect("key press -> keyboard prompts", not Glyphs.gamepad
		and menu._hint.text.contains(Locale.t("glyph.kb.confirm"))) and ok
	var t := Glyphs.t("play.hint")
	ok = _expect("no unfilled placeholder in prompts", not t.contains("{")) and ok
	menu.queue_free()
	await get_tree().process_frame

	print("SMOKE ", "PASS" if ok else "FAIL")
	SaveState.delete_file()
	get_tree().quit(0 if ok else 1)
