extends Node
## Headless test for the enemy flow field and horde steering.
##
## 1. On every map variant and several targets, following FlowField.next_cell
##    from EVERY free cell arrives at the target, and every step is a legal
##    move (adjacent, free, never cutting a boulder corner).
## 2. In the real play scene, an enemy with no line of sight to the player
##    (a boulder in the way) walks around it and reaches the player.
## 3. The field follows the player's cell; two stacked blobs separate.
## Run:
##   godot --headless res://tests/smoke_flow.tscn
##
## Prints "FLOW PASS" / "FLOW FAIL" and sets the exit code.

var _fails: Array[String] = []


func _ready() -> void:
	# Never touch the player's real save file.
	SaveState.use_file("user://smoke_flow_save.cfg")
	_run()


func _check(name: String, cond: bool) -> void:
	print(("  ok  " if cond else "  FAIL ") + name)
	if not cond:
		_fails.append(name)


func _frames(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame


func _run() -> void:
	for i in Maps.COUNT:
		_verify_field(i)
	await _verify_in_play()
	print("FLOW ", "PASS" if _fails.is_empty() else "FAIL " + str(_fails))
	SaveState.delete_file()
	get_tree().quit(0 if _fails.is_empty() else 1)


# ---------------------------------------------------------------------------
# 1) Following the field from any free cell reaches the target
# ---------------------------------------------------------------------------

func _verify_field(i: int) -> void:
	var t: TerrainData = load(Maps.data_path(i))
	var field := FlowField.new(t)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + i
	var targets: Array[Vector2i] = [t.start_cell, t.gate_cell]
	while targets.size() < 5:
		var c := Vector2i(rng.randi_range(0, t.grid_size - 1), rng.randi_range(0, t.grid_size - 1))
		if not t.is_blocked_cell(c):
			targets.append(c)

	var free_cells: Array[Vector2i] = []
	for idx in t.cell_count():
		var c := t.index_cell(idx)
		if not t.is_blocked_cell(c):
			free_cells.append(c)

	for target in targets:
		field.rebuild(target)
		var bad_steps := 0
		var lost := 0
		for start in free_cells:
			var c := start
			var steps := 0
			while c != target and steps <= free_cells.size():
				var n := field.next_cell(c)
				if not _legal_step(t, c, n):
					bad_steps += 1
					break
				c = n
				steps += 1
			if c != target:
				lost += 1
		_check("variant %d -> %s: all %d free cells arrive (lost %d, illegal %d)" % [
			i, target, free_cells.size(), lost, bad_steps], lost == 0 and bad_steps == 0)


## One step must move to a different, adjacent (8-way), free cell, and a
## diagonal step must not squeeze between two boulders' corners.
func _legal_step(t: TerrainData, a: Vector2i, b: Vector2i) -> bool:
	var d := b - a
	if a == b or absi(d.x) > 1 or absi(d.y) > 1 or t.is_blocked_cell(b):
		return false
	if d.x != 0 and d.y != 0:
		return not t.is_blocked_cell(Vector2i(b.x, a.y)) \
			and not t.is_blocked_cell(Vector2i(a.x, b.y))
	return true


# ---------------------------------------------------------------------------
# 2) + 3) Steering in the live play scene
# ---------------------------------------------------------------------------

func _verify_in_play() -> void:
	RunState.selected_character = Roster.by_id("donk")
	var play: Node = load("res://src/states/play.tscn").instantiate()
	add_child(play)
	await _frames(4)
	var t: TerrainData = play.get_terrain()
	var player: Player = play.get_player()
	play.spawner.enabled = false  # keep the spawner out of the way
	for e in play._enemies_root.get_children():
		e.free()

	# The field targets the player's cell, and follows it when they move.
	var pc := t.cell_at(player.global_position.x, player.global_position.z)
	_check("field targets player cell", play.director.flow.target == pc)
	var moved := _free_neighbour(t, pc)
	var mc := t.cell_center(moved)
	player.global_position = Vector3(mc.x, player.global_position.y, mc.y)
	await get_tree().create_timer(Tuning.FLOW_REFRESH * 2.0).timeout
	_check("field follows player to %s" % moved, play.director.flow.target == moved)
	pc = moved

	# An enemy behind a boulder (no line of sight) must path around it.
	var from := _hidden_cell(t, play.director.flow, pc)
	_check("found a cell with no line of sight (%s)" % from, from.x >= 0)
	if from.x >= 0:
		var e := _spawn(play, t.cell_center(from), 260.0)
		var best := INF
		for _i in 360:
			await get_tree().physics_frame
			if not is_instance_valid(e):
				break
			var d := Vector2(e.global_position.x - player.global_position.x,
				e.global_position.z - player.global_position.z).length()
			best = minf(best, d)
			if d < 20.0:
				break
		_check("enemy pathed around boulders to the player (closest %.0f)" % best, best < 20.0)
		if is_instance_valid(e):
			e.free()

	# Separation: two blobs dropped on the same spot drift apart.
	var spot := t.cell_center(pc) + Vector2(0, 0)
	player.global_position.x += 400.0  # far enough to not matter
	var a := _spawn(play, spot, 0.0)
	var b := _spawn(play, spot, 0.0)
	await _frames(30)
	var gap := a.global_position.distance_to(b.global_position)
	_check("stacked blobs separate (gap %.1f)" % gap, gap > 5.0)

	play.queue_free()
	await _frames(2)


func _spawn(play: Node, at: Vector2, speed: float) -> Enemy:
	var e := Enemy.new()
	e.game = play
	e.hp = 1.0e9
	e.speed = speed
	play._enemies_root.add_child(e)
	e.global_position = Vector3(at.x, play.terrain_height(at.x, at.y), at.y)
	return e


func _free_neighbour(t: TerrainData, c: Vector2i) -> Vector2i:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if not t.is_blocked_cell(c + d):
			return c + d
	return c


## A free cell 8..30 field-steps from `target` whose straight line to the
## target crosses a boulder. (-1,-1) if none.
func _hidden_cell(t: TerrainData, field: FlowField, target: Vector2i) -> Vector2i:
	var tc := t.cell_center(target)
	for idx in t.cell_count():
		var c := t.index_cell(idx)
		var d := field.distance(c)
		if d < 8 or d > 30:
			continue
		if not t.segment_clear(t.cell_center(c), tc):
			return c
	return Vector2i(-1, -1)
