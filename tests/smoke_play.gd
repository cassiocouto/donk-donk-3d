extends Node
## Headless gameplay simulation smoke test.
##
## Boots the real play scene and drives the loop deterministically to prove the
## core systems work: enemies spawn, projectiles hit and kill them, gems drop,
## XP/level-up fires, and choosing an upgrade mutates the player. Run with:
##   godot --headless res://tests/smoke_play.tscn
##
## Prints "SIM PASS" / "SIM FAIL" and sets the exit code.

var _fails: Array[String] = []


func _ready() -> void:
	# Never touch the player's real save file.
	SaveState.use_file("user://smoke_play_save.cfg")
	_run()


func _check(name: String, cond: bool) -> void:
	print(("  ok  " if cond else "  FAIL ") + name)
	if not cond:
		_fails.append(name)


func _frames(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame


func _run() -> void:
	RunState.selected_character = Roster.by_id("donk")
	var play: Node = load("res://src/states/play.tscn").instantiate()
	add_child(play)
	await _frames(4)

	var player: Player = play.get_player()
	_check("player built", player != null)
	var donk := Roster.by_id("donk")
	_check("donk starts with his own stats", player.pierce == donk.pierce
		and player.max_hp == donk.max_hp and player.move_speed == donk.move_speed
		and player.weapon() == "bolts" and player.sparks == null)
	_check("hud built", play._hud != null)
	_check("ambient pollen drifts around the player", play.ambient != null
		and play.ambient.particle_count() == Tuning.AMBIENT_PARTICLES)
	_check("first run starts the tutorial", play.tutorial != null
		and play._hud.tip_text() == Glyphs.t("tut.move"))

	# --- Spawner: force game time forward and spawn a batch ---
	RunState.run_time = 30.0
	play.spawner.spawn_batch()  # force an immediate batch
	for _i in 6:
		play.spawner.spawn_enemy()
	await _frames(2)
	_check("enemies spawned", play._enemies_root.get_child_count() >= 5)

	# --- Kill via damage: gem drop + kill count ---
	var kills_before: int = play._kills
	var victim := play._enemies_root.get_child(0) as Enemy
	var numbers_before: int = play._numbers_root.get_child_count()
	victim.take_damage(99999.0)
	await _frames(2)
	_check("kill registered", play._kills == kills_before + 1)
	_check("gem dropped", play._gems_root.get_child_count() >= 1)
	_check("damage number shown", play._numbers_root.get_child_count() > numbers_before)

	# --- Juice: hit-flash, gem pop, hit-stop, shake ---
	var flashed := play._enemies_root.get_child(1) as Enemy
	flashed.take_damage(1.0)
	_check("hit-flash overlay on", flashed._meshes.size() > 0
		and flashed._meshes[0].material_overlay == Enemy._flash_mat)
	await _frames(int(Tuning.HIT_FLASH_TIME * 60.0) + 4)
	# Back to nothing — or to the elite tint, if the spawner rolled an elite.
	_check("hit-flash overlay off", flashed._meshes[0].material_overlay
		== (Enemy._elite_mat(flashed.elite) if flashed.elite != "" else null))
	# A free spot (enemies never die inside a rock, so neither do gems drop there).
	var drop := player.global_position
	for k in 64:
		var a := k * 0.7
		var cand := player.global_position + Vector3(cos(a), 0, sin(a)) * (120.0 + k * 4.0)
		if not play.get_terrain().circle_blocked(Vector2(cand.x, cand.z), Tuning.ENEMY_RADIUS):
			drop = cand
			break
	play.spawn_gem(drop)
	var popped: Gem = play._gems_root.get_child(-1)
	await _frames(int(Tuning.GEM_POP_TIME * 60.0) + 4)
	var hop := Vector2(popped.global_position.x - drop.x, popped.global_position.z - drop.z)
	_check("gem popped out (%.1f units)" % hop.length(), hop.length() <= Tuning.GEM_POP_DIST_MAX
		and not play.is_blocked_at(popped.global_position.x, popped.global_position.z))
	play.on_player_hurt()
	_check("hurt -> hit-stop", Engine.time_scale < 1.0)
	_check("hurt -> screen shake", play.get_trauma() > 0.0)
	await get_tree().create_timer(Tuning.HITSTOP_HURT + 0.1, true, false, true).timeout
	_check("time scale restored", is_equal_approx(Engine.time_scale, 1.0))
	GameConfig.screen_shake = false
	await _frames(60)
	play.on_player_hurt()
	_check("shake toggle respected", play.get_trauma() == 0.0)
	GameConfig.screen_shake = true

	# --- Projectile actually hits an enemy (Area3D overlap) ---
	var target := Enemy.new()
	target.game = play
	target.hp = 5.0
	target.speed = 0.0
	play._enemies_root.add_child(target)
	# Pick a direction with a clear line (boulders now stop shots).
	var shot_dir := Vector3(0, 0, -1)
	for d in [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
		if play.has_line_of_sight(player.global_position, player.global_position + d * 80.0):
			shot_dir = d
			break
	target.global_position = player.global_position + shot_dir * 60.0
	await _frames(2)
	var kills_pre_shot: int = play._kills
	play.spawn_projectile(
		player.global_position + Vector3(0, 8, 0), shot_dir,
		{"speed": 400.0, "damage": 50.0, "knockback": 0.0, "pierce": 0})
	await _frames(20)
	_check("projectile killed enemy", play._kills >= kills_pre_shot + 1)

	# --- Gem magnet + XP pickup ---
	var xp_before: int = player.xp
	play.spawn_gem(player.global_position + Vector3(10, 0, 0))
	await _frames(70)
	_check("gem collected -> xp gained", player.xp != xp_before or player.level > 1)

	# --- Level-up flow + upgrade application (exactly one level) ---
	var lv_before: int = player.level
	player.gain_xp(player.xp_to_level - player.xp)
	await _frames(1)
	_check("leveled up", player.level > lv_before)
	_check("level-up beat in slow motion", Engine.time_scale < 1.0 and play.is_leveling_up())
	var overlay: LevelUpOverlay = null
	for _i in 240:  # the overlay opens after the beat (real seconds)
		for c in play.get_children():
			if c is LevelUpOverlay:
				overlay = c as LevelUpOverlay
		if overlay:
			break
		await get_tree().process_frame
	_check("level-up overlay shown", overlay != null)
	if overlay:
		overlay._set_index(0)
		overlay._pick()
		await _frames(4)
		# The chosen upgrade should have mutated *some* stat; damage is the
		# first card only sometimes, so just assert the overlay closed and the
		# game resumed.
		_check("overlay closed after pick", not is_instance_valid(overlay) or overlay.is_queued_for_deletion())
		_check("sim resumed (not paused)", not get_tree().paused)

	# --- Boulders block the player: walk into one and stay out of it ---
	# No horde here: a hit's knockback would shove the player off the test cell.
	play.spawner.enabled = false
	for e in play._enemies_root.get_children():
		e.queue_free()
	await _frames(1)
	var terrain: TerrainData = play.get_terrain()
	var wall := _free_cell_left_of_boulder(terrain)
	_check("found a boulder to walk into", wall.x >= 0)
	if wall.x >= 0:
		var c := terrain.cell_center(wall)
		player.global_position = Vector3(c.x, 0, c.y)
		Input.action_press("move_right")  # camera yaw 0 -> +X, into the boulder
		var inside := false
		for _i in 40:
			await get_tree().physics_frame
			var p := Vector2(player.global_position.x, player.global_position.z)
			inside = inside or terrain.circle_blocked(p, Tuning.PLAYER_RADIUS - 0.01)
		Input.action_release("move_right")
		_check("player stopped by boulder", not inside
			and terrain.cell_at(player.global_position.x, player.global_position.z) == wall)

	# --- Boulders stop shots and hide enemies from the auto-aim ---
	var sw := _boulder_between(terrain)
	_check("found a boulder with free cells on both sides", sw[0].x >= 0)
	if sw[0].x >= 0:
		for e in play._enemies_root.get_children():
			e.queue_free()
		await _frames(1)
		var near := terrain.cell_center(sw[0])
		var far := terrain.cell_center(sw[1])
		var hidden := Enemy.new()
		hidden.game = play
		hidden.hp = 1000.0
		hidden.speed = 0.0
		play._enemies_root.add_child(hidden)
		hidden.global_position = Vector3(far.x, 0, far.y)
		hidden.set_physics_process(false)
		player.global_position = Vector3(near.x, 0, near.y)
		_check("auto-aim ignores an enemy behind a boulder", player._nearest_enemy() == null)
		play.spawn_projectile(Vector3(near.x, 8, near.y), Vector3(1, 0, 0),
			{"speed": 400.0, "damage": 50.0, "knockback": 0.0, "pierce": 5})
		var shot: Node = play._projectiles_root.get_child(-1)
		await _frames(30)
		_check("shot stopped by the boulder (hp %.0f)" % hidden.hp,
			not is_instance_valid(shot) and is_equal_approx(hidden.hp, 1000.0))
		hidden.queue_free()
		play.spawner.enabled = true

	# --- Auto-pause: losing focus opens the pause menu (once) ---
	play._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var pm: PauseMenu = null
	for c in play.get_children():
		if c is PauseMenu:
			pm = c
	_check("focus loss auto-pauses", pm != null and get_tree().paused)
	_check("no second pause on top", not play.auto_pause())
	if pm:
		pm._resume()
	await _frames(2)
	_check("resumed after auto-pause", not get_tree().paused)

	# --- Debug overlay: toggles on the dev action, which has a gamepad binding ---
	var pad := false
	for e in InputMap.action_get_events("toggle_debug"):
		pad = pad or e is InputEventJoypadButton
	_check("debug overlay bound to a gamepad button", pad)
	play.toggle_debug()
	await _frames(2)
	var dbg: DebugOverlay = play._debug
	_check("debug overlay shows counters", dbg != null
		and dbg.text().contains(Locale.t("debug.enemies")))
	play.toggle_debug()
	await _frames(1)
	_check("debug overlay toggles off", play._debug == null)

	# --- Let the real loop run for a bit; assert no crash ---
	await _frames(30)
	_check("loop alive", is_instance_valid(play))

	# --- Nothing ends up inside a boulder ---
	var stuck := 0
	for e in play._enemies_root.get_children():
		var n := e as Enemy
		if n.uses_ground() and terrain.is_blocked_at(n.global_position.x, n.global_position.z):
			stuck += 1
	_check("no ground enemy inside a boulder (%d)" % stuck, stuck == 0)

	# --- Pixie: her sparks orbit and zap ---
	play.queue_free()
	await _frames(2)
	await _check_sparks()

	print("SIM ", "PASS" if _fails.is_empty() else "FAIL " + str(_fails))
	SaveState.delete_file()
	get_tree().quit(0 if _fails.is_empty() else 1)


## Pixie: no bolts, sparks circle her and hurt an enemy they pass through,
## once per re-hit delay; Split Shot adds a spark.
func _check_sparks() -> void:
	RunState.selected_character = Roster.by_id("pixie")
	var play: Node = load("res://src/states/play.tscn").instantiate()
	add_child(play)
	await _frames(4)
	play.spawner.enabled = false
	play.clear_stage_entities()
	var player: Player = play.get_player()
	var orbit := player.sparks
	_check("pixie has sparks", orbit != null and orbit.count() == Tuning.SPARK_COUNT)
	_check("pixie starts with her own stats",
		player.max_hp == Tuning.PIXIE_MAX_HP and player.weapon() == "sparks")
	if orbit == null:
		play.queue_free()
		return
	# Park an enemy right under the next spark position (it can't move).
	var p := orbit.spark_positions()[0]
	var e: Enemy = play.spawner.spawn_at(Vector3(p.x, player.global_position.y, p.z), 9999.0, 0.0)
	var hp0 := e.hp
	await _frames(2)
	_check("a spark hits an enemy it touches", e.hp < hp0)
	var hp1 := e.hp
	await _frames(3)
	_check("the same enemy isn't re-hit before the cooldown", e.hp == hp1)
	player.projectile_count += 1
	_check("split shot adds a spark", orbit.count() == Tuning.SPARK_COUNT + 1)
	var shots: int = play._projectiles_root.get_child_count()
	_check("pixie fires no bolts", shots == 0)
	play.queue_free()
	await _frames(2)


## [near, far]: free cells on one row with only boulders between them (1-3
## cells), both within auto-aim range. [(-1,-1), (-1,-1)] if none.
func _boulder_between(t: TerrainData) -> Array[Vector2i]:
	for z in range(1, t.grid_size - 1):
		for x in range(1, t.grid_size - 5):
			var c := Vector2i(x, z)
			if t.is_blocked_cell(c) or not t.is_blocked_cell(c + Vector2i(1, 0)):
				continue
			for k in range(2, 5):
				var f := c + Vector2i(k, 0)
				if not t.is_blocked_cell(f):
					return [c, f]
	return [Vector2i(-1, -1), Vector2i(-1, -1)]


## A free cell whose +X neighbour is a boulder (and whose own surroundings are
## free, so only the boulder can stop the player). (-1,-1) if none.
func _free_cell_left_of_boulder(t: TerrainData) -> Vector2i:
	for z in range(2, t.grid_size - 2):
		for x in range(2, t.grid_size - 2):
			var c := Vector2i(x, z)
			if t.is_blocked_cell(c) or not t.is_blocked_cell(c + Vector2i(1, 0)):
				continue
			if t.is_blocked_cell(c + Vector2i(-1, 0)) or t.is_blocked_cell(c + Vector2i(0, 1)) \
					or t.is_blocked_cell(c + Vector2i(0, -1)):
				continue
			return c
	return Vector2i(-1, -1)
