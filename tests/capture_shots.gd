extends Node
## Dev-only: render each major screen and save a screenshot. Run under a real
## GL context (e.g. xvfb-run) to visually sanity-check the game:
##   xvfb-run -a godot --rendering-driver opengl3 res://tests/capture_shots.tscn
## Screenshots go to the path in OUT (override via the CAPTURE_DIR env var).

const OUT_DEFAULT := "user://"


func _ready() -> void:
	_run()


func _out_dir() -> String:
	var d := OS.get_environment("CAPTURE_DIR")
	return d if not d.is_empty() else OUT_DEFAULT


func _shoot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out_dir().path_join(name + ".png")
	img.save_png(path)
	print("saved ", path)


func _run() -> void:
	RunState.selected_character = Roster.by_id("pixie")
	var screens := {
		"01_main_menu": "res://src/states/main_menu.tscn",
		"02_character_select": "res://src/states/character_select.tscn",
		"03_play": "res://src/states/play.tscn",
		"04_game_over": "res://src/states/game_over.tscn",
	}
	# Give Game Over some stats to show.
	RunState.record_result(83.0, 7, 142)

	for name in screens:
		var inst: Node = load(screens[name]).instantiate()
		add_child(inst)
		for _i in 30:
			await get_tree().process_frame
		await _shoot(name)
		inst.queue_free()
		await get_tree().process_frame

	print("CAPTURE DONE")
	get_tree().quit()
