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

	print("SMOKE ", "PASS" if ok else "FAIL")
	SaveState.delete_file()
	get_tree().quit(0 if ok else 1)
