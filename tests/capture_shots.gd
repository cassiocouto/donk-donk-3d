extends Node
## Dev-only: render each major screen and save a screenshot. Run under a real
## GL context (e.g. xvfb-run) to visually sanity-check the game:
##   xvfb-run -a godot --rendering-driver opengl3 res://tests/capture_shots.tscn
## Screenshots go to the path in OUT (override via the CAPTURE_DIR env var).

const OUT_DEFAULT := "user://"


func _ready() -> void:
	SaveState.use_file("user://capture_save.cfg")  # not the real save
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
	}
	for name in screens:
		var inst: Node = load(screens[name]).instantiate()
		add_child(inst)
		for _i in 30:
			await get_tree().process_frame
		await _shoot(name)
		inst.queue_free()
		await get_tree().process_frame

	# Settings over the main menu, and the credits.
	var menu: Node = load("res://src/states/main_menu.tscn").instantiate()
	add_child(menu)
	for _i in 10:
		await get_tree().process_frame
	menu.settings = SettingsMenu.new()
	menu.add_child(menu.settings)
	menu.settings.index = 2
	for _i in 20:
		await get_tree().process_frame
	await _shoot("07_settings")
	menu.queue_free()
	var credits: Node = load("res://src/states/credits.tscn").instantiate()
	add_child(credits)
	for _i in 30:
		await get_tree().process_frame
	await _shoot("08_credits")
	credits.queue_free()
	await get_tree().process_frame

	await _shoot_play()

	# Give Game Over some stats to show.
	RunState.record_result(283.0, 14, 642, 3)
	var over: Node = load("res://src/states/game_over.tscn").instantiate()
	add_child(over)
	for _i in 30:
		await get_tree().process_frame
	await _shoot("04_game_over")
	over.queue_free()
	await get_tree().process_frame

	SaveState.delete_file()
	print("CAPTURE DONE")
	get_tree().quit()


## Posed gameplay moments in the real play scene:
##   03_play        — mid-run, the horde flowing around a boulder cluster;
##   05_gate        — charging the gate (beam, ring, charge bar), horde closing in;
##   06_stage_clear — the door closed: the stage-clear summary.
func _shoot_play() -> void:
	var play: Node = load("res://src/states/play.tscn").instantiate()
	add_child(play)
	for _i in 10:
		await get_tree().physics_frame
	play.spawner.enabled = false
	play.clear_stage_entities()
	var t: TerrainData = play.get_terrain()
	var player: Player = play.get_player()
	player.max_hp = 1.0e6  # posing, not playing: don't die mid-shot
	player.heal(1.0e6)
	player.xp_to_level = 1 << 30  # ...and don't level up (white flash) mid-shot
	RunState.run_time = 95.0

	# 03: next to the rockiest open cell, enemies converging from all sides.
	var c := t.cell_center(_rocky_cell(t))
	player.global_position = Vector3(c.x, play.terrain_height(c.x, c.y), c.y)
	play.snap_camera()
	_surround(play, player.global_position, 140.0, 320.0, 45)
	for _i in 50:
		await get_tree().physics_frame
	await _shoot("03_play")

	# 05: inside the gate ring, 60% charged, the horde piling in.
	play.clear_stage_entities()
	var gate: Gate = play.get_gate()
	# Put the camera on the map-centre side of the gate so it looks across the
	# arena rather than toward the nearest wall.
	var inward := Vector3(-gate.global_position.x, 0, -gate.global_position.z).normalized()
	play._camera_yaw = atan2(inward.x, inward.z)
	player.global_position = gate.global_position + inward * 55.0
	play.snap_camera()
	await get_tree().physics_frame
	gate.interact()
	gate.advance(Tuning.GATE_CHARGE_TIME * 0.6)
	_surround(play, gate.global_position, 150.0, 330.0, 50)
	for _i in 40:
		await get_tree().physics_frame
	await _shoot("05_gate")

	# 06: finish the charge, close the door, wait for the summary.
	gate.advance(Tuning.GATE_CHARGE_TIME)
	play.spawn_gem(player.global_position + Vector3(40, 0, 20))
	gate.interact()
	for _i in 240:
		await get_tree().process_frame
		var s: StageSummary = play.director.summary
		if s and s.accepts_input():
			break
	await _shoot("06_stage_clear")
	get_tree().paused = false

	play.queue_free()
	await get_tree().process_frame


## Spawn `n` enemies at free points on a ring around `centre`.
func _surround(play: Node, centre: Vector3, r_min: float, r_max: float, n: int) -> void:
	var t: TerrainData = play.get_terrain()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var placed := 0
	for _try in n * 10:
		if placed >= n:
			break
		var a := rng.randf() * TAU
		var d := rng.randf_range(r_min, r_max)
		var p := centre + Vector3(cos(a) * d, 0, sin(a) * d)
		if t.circle_blocked(Vector2(p.x, p.z), Tuning.ENEMY_RADIUS):
			continue
		# The whole roster (as late in a run), a few of them elite.
		var def := Enemies.pick(4, 600.0, rng.randf())
		var elite: String = Enemies.ELITES[placed % 3] if placed % 9 == 4 else ""
		var e: Enemy = play.spawner.spawn_type(def, p, elite)
		e.speed = 70.0
		placed += 1


## The free cell (with a clear 3x3 around it) that has the most boulders
## within 6 cells — a good spot to show off the obstacles.
func _rocky_cell(t: TerrainData) -> Vector2i:
	var best := t.start_cell
	var best_n := -1
	for z in range(8, t.grid_size - 8):
		for x in range(8, t.grid_size - 8):
			var c := Vector2i(x, z)
			var clear := true
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					clear = clear and not t.is_blocked_cell(c + Vector2i(dx, dz))
			if not clear:
				continue
			var n := 0
			for dz in range(-6, 7):
				for dx in range(-6, 7):
					if t.is_blocked_cell(c + Vector2i(dx, dz)):
						n += 1
			if n > best_n:
				best_n = n
				best = c
	return best
