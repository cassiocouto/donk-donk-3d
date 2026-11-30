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
	"res://src/states/credits.tscn",
]


func _ready() -> void:
	# Never touch the player's real save file.
	SaveState.use_file("user://smoke_menus_save.cfg")
	_run()


## Press + release an input action through the real input pipeline.
func _press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame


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
	# Settings from the main menu: pad/keyboard actions change real settings.
	menu._index = 1
	await _press("ui_confirm_key")
	var st: SettingsMenu = menu.settings
	ok = _expect("main menu opens settings", st != null) and ok
	if st:
		var retro_before := GameConfig.retro_lowres
		await _press("move_down")  # fullscreen
		await _press("move_down")  # retro
		await _press("ui_confirm_key")
		ok = _expect("retro toggled", GameConfig.retro_lowres != retro_before) and ok
		await _press("move_down")  # shake
		await _press("move_right")
		ok = _expect("shake toggled off", not GameConfig.screen_shake) and ok
		await _press("move_down")  # master
		await _press("move_down")  # music
		await _press("move_left")
		ok = _expect("music volume stepped (%.2f)" % GameConfig.get_volume("Music"),
			absf(GameConfig.get_volume("Music") - (1.0 - Tuning.SETTINGS_VOLUME_STEP)) < 0.01) \
			and ok
		st.index = 0
		await _press("move_right")
		ok = _expect("language changed", Locale.current() == "pt_BR"
			and st._title.text == Locale.t("settings.title")) and ok
		await _press("move_down")
		ok = _expect("menu ignores input under settings", menu._index == 1
			and st.index == 1) and ok
		var cf := ConfigFile.new()
		ok = _expect("settings saved to disk", cf.load(SaveState.path) == OK
			and cf.get_value("settings", "screen_shake") == false) and ok
		await _press("back")
		ok = _expect("back closes settings", menu.settings == null
			and not is_instance_valid(st)) and ok
		GameConfig.set_screen_shake(true)
		GameConfig.set_retro_lowres(retro_before)
		GameConfig.set_volume("Music", 1.0)

	# Pause menu -> Settings -> back -> Resume.
	var pm := PauseMenu.new()
	add_child(pm)
	await get_tree().process_frame
	var resumed := [false]
	pm.resumed.connect(func(): resumed[0] = true)
	await _press("move_down")
	await _press("ui_confirm_key")
	ok = _expect("pause opens settings", pm.settings != null) and ok
	await _press("back")
	ok = _expect("settings back to pause", pm.settings == null and is_instance_valid(pm)) and ok
	await _press("move_up")
	await _press("ui_confirm_key")
	ok = _expect("resume from the list", resumed[0]) and ok

	# Game Over marks the stats this run beat, and shows the best run.
	RunState.record_result(61.0, 3, 20, 2)
	var go: Node = load("res://src/states/game_over.tscn").instantiate()
	add_child(go)
	await get_tree().process_frame
	ok = _expect("game over marks a new best",
		go._stat_labels["time"]["mark"].text == Locale.t("gameover.new_best")) and ok
	ok = _expect("game over shows the best run", go._best_label.text.contains("01:01")) and ok
	go.queue_free()

	# Character Select explains how to unlock a locked fighter.
	var cs: Node = load("res://src/states/character_select.tscn").instantiate()
	add_child(cs)
	await get_tree().process_frame
	var frost_i := Roster.all().map(func(d): return d.id).find("frost")
	cs._set_index(frost_i)
	ok = _expect("locked fighter shows its unlock condition",
		cs._locked_label.text.contains(str(Tuning.FROST_UNLOCK_STAGE))) and ok
	cs.queue_free()
	await get_tree().process_frame

	# Release builds offer only the finished fighters; Select shows each
	# fighter's signature weapon and stats.
	var release_ids := Roster.playable(false).map(func(d): return d.id)
	ok = _expect("release roster = finished fighters", release_ids == ["donk", "pixie"]) and ok
	var wt: String = CharacterSelect.weapon_text(Roster.by_id("pixie"))
	ok = _expect("select shows the signature weapon", wt.contains(Locale.t("weapon.sparks"))
		and wt.contains(str(int(Tuning.PIXIE_MAX_HP)))) and ok

	# Credits: the licence page carries the engine's MIT notice.
	var cr: Node = load("res://src/states/credits.tscn").instantiate()
	add_child(cr)
	await get_tree().process_frame
	await _press("ui_confirm_key")
	ok = _expect("credits flip to the licence page", cr.showing_licenses) and ok
	ok = _expect("licence page has the Godot MIT text",
		cr._license_label.text.contains("Permission is hereby granted")) and ok
	await _press("back")
	ok = _expect("back to the credits", not cr.showing_licenses) and ok
	cr.queue_free()
	await get_tree().process_frame

	var t := Glyphs.t("play.hint")
	ok = _expect("no unfilled placeholder in prompts", not t.contains("{")) and ok
	menu.queue_free()
	await get_tree().process_frame

	print("SMOKE ", "PASS" if ok else "FAIL")
	SaveState.delete_file()
	get_tree().quit(0 if ok else 1)
