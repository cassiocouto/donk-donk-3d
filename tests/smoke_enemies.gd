extends Node
## Headless test for the horde: every EnemyDef spawns, moves, takes damage and
## dies (dropping its gem); each behaviour does its thing (spitter shots that
## rocks stop, splitter splits, bomber blows up, charger dashes, shaman heals,
## bat crosses boulders, burrower is untargetable until it surfaces); elites
## get their modifier; the spawner's unlock table and boulder-free placement.
## Run:
##   godot --headless res://tests/smoke_enemies.tscn
##
## Prints "ENEMIES PASS" / "ENEMIES FAIL" and sets the exit code.

var _fails: Array[String] = []
var play: Node
var player: Player
var terrain: TerrainData


func _ready() -> void:
	SaveState.use_file("user://smoke_enemies_save.cfg")
	SaveState.finish_tutorial()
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
	RunState.stage = 1
	play = load("res://src/states/play.tscn").instantiate()
	add_child(play)
	await _frames(4)
	play.spawner.enabled = false
	play.clear_stage_entities()
	player = play.get_player()
	terrain = play.get_terrain()
	player.max_hp = 1.0e6
	player.heal(1.0e6)
	player.attack_range = 0.0  # a target dummy: never shoots back
	RunState.run_time = 60.0

	await _check_every_type()
	await _check_spitter()
	await _check_splitter()
	await _check_bomber()
	await _check_charger()
	await _check_shaman()
	await _check_bat()
	await _check_burrower()
	await _check_elites()
	await _check_spawner()

	play.queue_free()
	await _frames(2)
	print("ENEMIES ", "PASS" if _fails.is_empty() else "FAIL " + str(_fails))
	SaveState.delete_file()
	get_tree().quit(0 if _fails.is_empty() else 1)


## A free point `dist` away from the player, with line of sight to them.
func _spot(dist: float) -> Vector3:
	var c := player.global_position
	for i in 64:
		var a := TAU * i / 64.0
		var p := c + Vector3(cos(a), 0, sin(a)) * dist
		if absf(p.x) > Tuning.ARENA_HALF_SIZE - 40.0 or absf(p.z) > Tuning.ARENA_HALF_SIZE - 40.0:
			continue
		if terrain.circle_blocked(Vector2(p.x, p.z), 14.0):
			continue
		if terrain.segment_clear(Vector2(p.x, p.z), Vector2(c.x, c.z)):
			return p
	return c + Vector3(dist, 0, 0)


func _spawn(id: String, dist: float, elite: String = "") -> Enemy:
	return play.spawner.spawn_type(Enemies.by_id(id), _spot(dist), elite)


func _reset() -> void:
	play.clear_stage_entities()
	await _frames(1)
	player._iframes = 0.0
	player.heal(1.0e6)


func _check_every_type() -> void:
	for def in Enemies.all():
		await _reset()
		var e := _spawn(def.id, 260.0)
		await _frames(2)
		_check("%s spawns with its model and a walk cycle" % def.id, e._model != null
			and e._anim != null and e._anim.has("walk"))
		var p0 := e.global_position
		await _frames(30)
		_check("%s moves" % def.id, e.global_position.distance_to(p0) > 3.0)
		var hp0 := e.hp
		e.take_damage(1.0)
		_check("%s takes damage" % def.id, e.hp < hp0)
		var gems: int = play._gems_root.get_child_count()
		e.take_damage(1.0e6)
		await _frames(2)
		_check("%s dies and drops a gem" % def.id, not is_instance_valid(e)
			and play._gems_root.get_child_count() > gems)


func _check_spitter() -> void:
	await _reset()
	var e := _spawn("spitter", 150.0)
	var fired := false
	for _i in 120:
		await _frames(1)
		if play._enemy_shots_root.get_child_count() > 0:
			fired = true
			break
	_check("spitter stops at range and fires", fired and e.global_position.distance_to(
		player.global_position) > Tuning.SPITTER_RANGE * 0.5)
	# A shot that reaches the player hurts them.
	await _reset()
	var hp0 := player.hp
	var shot: EnemyShot = play.spawn_enemy_shot(player.global_position + Vector3(-20, 14, 0),
		Vector3.RIGHT)
	await _frames(20)
	_check("an enemy shot hurts the player", player.hp < hp0 and not is_instance_valid(shot))
	# A shot flying into a boulder splats on it.
	var rock := _a_blocked_cell()
	var at := terrain.cell_center(rock)
	var shot2: EnemyShot = play.spawn_enemy_shot(Vector3(at.x - terrain.cell_size, 30, at.y),
		Vector3.RIGHT)
	await _frames(30)
	_check("boulders stop enemy shots", not is_instance_valid(shot2))


func _check_splitter() -> void:
	await _reset()
	var e := _spawn("splitter", 200.0)
	await _frames(1)
	e.take_damage(1.0e6)
	await _frames(2)
	var kids := 0
	for c in play._enemies_root.get_children():
		if c is Enemy and (c as Enemy).def.id == "splitling":
			kids += 1
	_check("splitter breaks into %d splitlings (%d)" % [Tuning.SPLIT_COUNT, kids],
		kids == Tuning.SPLIT_COUNT)


func _check_bomber() -> void:
	await _reset()
	var e: EnemyBomber = _spawn("bomber", 30.0)
	var hp0 := player.hp
	var gems: int = play._gems_root.get_child_count()
	for _i in 180:
		await _frames(1)
		if not is_instance_valid(e):
			break
	_check("bomber fuses and explodes next to the player", not is_instance_valid(e)
		and player.hp < hp0)
	_check("an exploded bomber leaves no gem", play._gems_root.get_child_count() == gems)


func _check_charger() -> void:
	await _reset()
	var e: EnemyCharger = _spawn("charger", 150.0)
	var dashed := false
	for _i in 180:
		await _frames(1)
		if not is_instance_valid(e):
			break
		if e.state == EnemyCharger.State.DASH:
			dashed = true
			break
	_check("charger winds up and dashes", dashed)


func _check_shaman() -> void:
	await _reset()
	var s: EnemyShaman = _spawn("shaman", 200.0)
	var b: Enemy = play.spawner.spawn_type(Enemies.by_id("blob"),
		s.global_position + Vector3(10, 0, 0))
	await _frames(1)
	b.hp = b.max_hp * 0.3
	var before := b.hp
	var healed := s.heal_pulse()
	_check("shaman heals hurt neighbours", healed >= 1 and b.hp > before and b.hp <= b.max_hp)


func _check_bat() -> void:
	await _reset()
	var rock := _a_blocked_cell()
	var at := terrain.cell_center(rock)
	var bat: Enemy = play.spawner.spawn_type(Enemies.by_id("bat"), Vector3(at.x, 0, at.y))
	await _frames(5)
	_check("bat ignores boulders (flies over them)", not bat.uses_ground()
		and is_instance_valid(bat))


func _check_burrower() -> void:
	await _reset()
	var e: EnemyBurrower = _spawn("burrower", 260.0)
	await _frames(2)
	_check("burrower starts underground: untargetable, harmless", e.burrowed
		and not e.is_in_group("enemy") and not e.monitorable and not e.can_touch())
	var surfaced := false
	for _i in 600:
		await _frames(1)
		if not e.burrowed:
			surfaced = true
			break
	_check("burrower surfaces near the player on a free spot", surfaced
		and e.is_in_group("enemy") and e.global_position.distance_to(player.global_position)
		<= Tuning.BURROW_SURFACE_DIST + 5.0
		and not terrain.circle_blocked(Vector2(e.global_position.x, e.global_position.z),
			e.def.radius))


func _check_elites() -> void:
	await _reset()
	var base := Enemies.by_id("blob")
	var a := _spawn("blob", 260.0, "armoured")
	var f := _spawn("blob", 260.0, "fast")
	await _frames(1)
	var hp := Tuning.enemy_hp(RunState.run_time) * base.hp
	var sp := Tuning.enemy_speed(RunState.run_time) * base.speed
	_check("armoured elite: more hp", absf(a.hp - hp * Tuning.ELITE_ARMOURED_HP) < 1.0)
	_check("fast elite: more speed", absf(f.speed - sp * Tuning.ELITE_FAST_SPEED) < 1.0)
	_check("elites are bigger and tinted", a._model.scale.x > 1.0
		and a._meshes.size() > 0 and a._meshes[0].material_overlay != null)
	var gems_before: int = play._gems_root.get_child_count()
	a.take_damage(1.0e6)
	await _frames(2)
	var gem := play._gems_root.get_child(play._gems_root.get_child_count() - 1) as Gem
	_check("elites drop richer gems", play._gems_root.get_child_count() > gems_before
		and gem.value == base.xp * Tuning.ELITE_XP_MULT)
	await _reset()
	var x := _spawn("blob", 30.0, "explosive")
	await _frames(1)
	var hp0 := player.hp
	x.take_damage(1.0e6)
	await _frames(2)
	_check("explosive elite blasts the player on death", player.hp < hp0)
	# Followers keep their type and modifier through the gate.
	await _reset()
	var follow: Array[Enemy] = play.spawner.spawn_carried(
		[{"id": "brute", "hp": 50.0, "speed": 30.0, "elite": "fast"}], player.global_position)
	await _frames(1)
	var c := follow[0]
	_check("a carried follower keeps its type, modifier and stats", c.def.id == "brute"
		and c.elite == "fast" and absf(c.speed - 30.0) < 0.01 and c.carried)


func _check_spawner() -> void:
	var ids := func(list: Array) -> Array:
		return list.map(func(d): return d.id)
	_check("stage 1 at the start: only blobs", ids.call(Enemies.unlocked(1, 0.0)) == ["blob"])
	_check("stage 1 adds runners then spitters over time",
		ids.call(Enemies.unlocked(1, 100.0)) == ["blob", "runner", "spitter"])
	var late: Array = ids.call(Enemies.unlocked(4, 300.0))
	_check("by stage 4 all ten types spawn (%d)" % late.size(), late.size() == 10
		and not "splitling" in late)
	RunState.stage = 4
	play.clear_stage_entities()
	var bad := 0
	var made := 0
	var kinds := {}
	for _i in 120:
		var e: Enemy = play.spawner.spawn_enemy()
		if e == null:
			continue
		made += 1
		kinds[e.def.id] = true
		if e.uses_ground() and terrain.circle_blocked(
				Vector2(e.global_position.x, e.global_position.z), e.def.radius - 0.01):
			bad += 1
	_check("spawner mixes types (%d kinds over %d spawns)" % [kinds.size(), made],
		kinds.size() >= 5)
	_check("spawner never puts a ground enemy on a boulder", made > 50 and bad == 0)
	# A big batch is paid out a few per frame, not all at once.
	play.clear_stage_entities()
	play.spawner._pending = Tuning.SPAWN_MAX_PER_FRAME * 3
	play.spawner.enabled = true
	# process_frame fires before the nodes' _process: the second resume is
	# right after exactly one spawner tick.
	await get_tree().process_frame
	await get_tree().process_frame
	var first: int = play._enemies_root.get_child_count()
	await get_tree().process_frame
	await get_tree().process_frame
	play.spawner.enabled = false
	_check("a batch is spread over frames (%d in the first frame)" % first,
		first > 0 and first <= Tuning.SPAWN_MAX_PER_FRAME * 4)  # 4 = biggest pack
	RunState.stage = 1


func _a_blocked_cell() -> Vector2i:
	for z in range(4, terrain.grid_size - 4):
		for x in range(4, terrain.grid_size - 4):
			if terrain.is_blocked_cell(Vector2i(x, z)):
				return Vector2i(x, z)
	return Vector2i(0, 0)
