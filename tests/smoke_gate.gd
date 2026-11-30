extends Node
## Headless test for the stage gate and the stage transition.
##
## Drives the real play scene: the interact action (gamepad A / F) activates
## the gate only inside its zone, charge only advances with the player inside,
## the spawner multiplies while charging, closing the READY gate swaps the
## stage, and exactly the enemies inside the zone at that moment come along
## (with bonus HP) while level, upgrades and HP are kept. The new stage is a
## different map, the run clock (RunState.run_time) keeps counting, the spawner
## ramp reads that total time and never drops enemies on boulders, and a
## second gate works the same way. Closing pauses the sim, vacuums the gems on
## the floor (their XP is granted in the next stage) and opens a stage-clear
## summary that the interact button dismisses. Run:
##   godot --headless res://tests/smoke_gate.tscn
##
## Prints "GATE PASS" / "GATE FAIL" and sets the exit code.

const CARRY_HP := 40.0

var _fails: Array[String] = []


func _ready() -> void:
	# Never touch the player's real save file.
	SaveState.use_file("user://smoke_gate_save.cfg")
	_run()


func _check(name: String, cond: bool) -> void:
	print(("  ok  " if cond else "  FAIL ") + name)
	if not cond:
		_fails.append(name)


func _frames(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame


## Press + release the interact action through the real input pipeline.
## Press and release `interact`. Parsed events are delivered once per PROCESS
## frame; after a heavy frame the physics loop can run several steps in one
## go, so waiting on physics frames alone may return before the press lands.
func _interact() -> void:
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _idle(2)
	var up := InputEventAction.new()
	up.action = "interact"
	up.pressed = false
	Input.parse_input_event(up)
	await _idle(2)


func _idle(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


## Wait (real frames, the sim is paused) until the stage-clear summary is up and
## taking input. Returns it, or null after ~4 s.
func _wait_summary(play: Node) -> StageSummary:
	for _i in 240:
		var s: StageSummary = play.director.summary
		if s != null and is_instance_valid(s) and s.accepts_input():
			return s
		await get_tree().process_frame
	return null


func _place(n: Node3D, p: Vector3) -> void:
	n.global_position = p


func _run() -> void:
	# Controller-first: interact must have a gamepad binding.
	var has_pad := false
	for e in InputMap.action_get_events("interact"):
		if e is InputEventJoypadButton:
			has_pad = true
	_check("interact is bound to a gamepad button", has_pad)

	RunState.selected_character = Roster.by_id("donk")
	var play: Node = load("res://src/states/play.tscn").instantiate()
	add_child(play)
	await _frames(4)
	play.spawner.enabled = false
	play.clear_stage_entities()
	await _frames(1)

	var player: Player = play.get_player()
	var gate: Gate = play.get_gate()
	_check("gate built", gate != null)
	_check("hud shows stage 1", play._hud._stage_label.text.ends_with(" 1"))
	_check("starts idle", gate.state == Gate.State.IDLE)
	var gp := gate.global_position

	# Interact far away: nothing happens.
	await _interact()
	_check("interact outside the zone does nothing", gate.state == Gate.State.IDLE)

	# Walk in, interact: charging, and the spawner is under pressure.
	_place(player, gp + Vector3(20, 0, 0))
	await _frames(2)
	_check("prompt offers activation", play._hud.gate_prompt_text() == Glyphs.t("gate.activate"))
	await _interact()
	_check("interact inside starts charging", gate.state == Gate.State.CHARGING)
	await _frames(2)
	_check("first run: tutorial explains the charge",
		play.tutorial != null and play._hud.tip_text() == Glyphs.t("tut.charge"))
	_check("spawn multiplied while charging",
		is_equal_approx(play.spawner.multiplier(), Tuning.GATE_SPAWN_MULT))

	# Step outside: the charge must not move.
	_place(player, gp + Vector3(Tuning.GATE_RADIUS + 60.0, 0, 0))
	await _frames(1)
	var before := gate.charge
	gate.advance(Tuning.GATE_CHARGE_TIME)
	_check("charge holds while outside (%.2f)" % gate.charge, gate.charge == before)
	await _frames(2)
	_check("prompt says get back", play._hud.gate_prompt_text() == Locale.t("gate.return"))

	# Back inside: charge fills to READY.
	_place(player, gp + Vector3(10, 0, 0))
	await _frames(1)
	gate.advance(Tuning.GATE_CHARGE_TIME * 0.5)
	_check("charge advances inside (%.2f)" % gate.charge, absf(gate.charge - 0.5) < 0.01)
	gate.advance(Tuning.GATE_CHARGE_TIME * 0.6)
	_check("gate ready", gate.state == Gate.State.READY)
	await _frames(2)
	_check("tutorial explains closing the door", play._hud.tip_text() == Glyphs.t("tut.close"))
	_check("spawn back to normal when ready", is_equal_approx(play.spawner.multiplier(), 1.0))

	# Stage the horde: 3 inside the zone, 2 just outside. Freeze them in place.
	var inside: Array[Enemy] = []
	var r := Tuning.GATE_RADIUS
	for off in [Vector3(30, 0, 30), Vector3(-40, 0, 10), Vector3(0, 0, -50)]:
		inside.append(play.spawner.spawn_at(gp + off, CARRY_HP, 0.0))
	for off in [Vector3(r + 40.0, 0, 0), Vector3(0, 0, r + 50.0)]:
		play.spawner.spawn_at(gp + off, CARRY_HP, 0.0)
	for e in play._enemies_root.get_children():
		(e as Enemy).set_physics_process(false)  # no drifting in/out of the ring

	# Run state that must survive the swap.
	var old_variant: int = play.director.variant
	RunState.run_time = 123.0
	player.level = 4
	player.damage = 77.0
	player.hp = 63.0
	var old_gate := gate
	# Gems left on the floor are vacuumed at the door, not lost.
	for k in 3:
		play.spawn_gem(gp + Vector3(-60.0 - k * 10.0, 0, 40))
	await _frames(1)
	var xp_before := player.xp

	await _interact()
	_check("door close pauses the sim", get_tree().paused and RunState.stage == 1)
	var summary := await _wait_summary(play)
	_check("stage-clear summary opens", summary != null)
	if summary:
		_check("summary counts followers (%d)" % summary.stats["followers"],
			summary.stats["followers"] == inside.size())
		_check("summary counts vacuumed gems (%d)" % summary.stats["gems"],
			summary.stats["gems"] == 3 * Tuning.GEM_VALUE)
		_check("summary stage 1", summary.stats["stage"] == 1)
	_check("gems gone from the floor", play._gems_root.get_children().all(
		func(g): return g.is_queued_for_deletion()))
	await _interact()
	await _frames(3)

	_check("sim resumed", not get_tree().paused)
	_check("vacuumed gems granted as xp", player.xp == xp_before + 3 * Tuning.GEM_VALUE)
	_check("stage advanced to 2", RunState.stage == 2)
	await _frames(2)
	_check("stage 2 finishes the tutorial (saved)", SaveState.tutorial_done
		and not is_instance_valid(play.tutorial))
	_check("hud shows stage 2", play._hud._stage_label.text.ends_with(" 2"))
	var t: TerrainData = play.get_terrain()
	var new_gate: Gate = play.get_gate()
	_check("old gate gone, fresh idle gate", not is_instance_valid(old_gate)
		and new_gate != null and new_gate.state == Gate.State.IDLE)
	_check("player on the new start cell",
		t.cell_at(player.global_position.x, player.global_position.z) == t.start_cell)
	_check("level kept", player.level == 4)
	_check("upgrades kept", is_equal_approx(player.damage, 77.0))
	_check("hp kept", is_equal_approx(player.hp, 63.0))

	var enemies: Array = play._enemies_root.get_children()
	var all_carried := true
	var hp_ok := true
	var on_rock := 0
	for e in enemies:
		var en := e as Enemy
		all_carried = all_carried and en.carried
		hp_ok = hp_ok and is_equal_approx(en.hp, CARRY_HP * Tuning.GATE_CARRY_HP_MULT)
		if t.is_blocked_at(en.global_position.x, en.global_position.z):
			on_rock += 1
	_check("exactly the %d enemies inside the zone came along (%d)" % [
		inside.size(), enemies.size()], enemies.size() == inside.size() and all_carried)
	_check("followers got bonus hp", hp_ok)
	_check("no follower on a boulder", on_rock == 0)
	_check("carried list consumed", RunState.carried_enemies.is_empty())

	# Stage 2 is a different map, and the run clock did not reset.
	_check("new map variant (%d -> %d)" % [old_variant, play.director.variant],
		play.director.variant != old_variant)
	_check("stage 2 map from density tier %d" % Tuning.map_tier(2),
		Maps.tier_of(play.director.variant) == Tuning.map_tier(2))
	_check("run clock kept (%.1f)" % RunState.run_time, RunState.run_time >= 123.0)
	await _frames(10)
	_check("run clock keeps counting", RunState.run_time > 123.0)
	_check("hud time is the run time", play._hud._time_label.text == "02:03")

	# The ramp reads total run time, and spawns never land on boulders.
	var hp_at := Tuning.enemy_hp(RunState.run_time)
	var on_rock2 := 0
	var spawned := 0
	var hp_ramp := true
	for _i in 150:
		var e := play.spawner.spawn_enemy() as Enemy
		if e == null:
			continue
		spawned += 1
		var want := hp_at * e.def.hp * (Tuning.ELITE_ARMOURED_HP if e.elite == "armoured" else 1.0)
		hp_ramp = hp_ramp and absf(e.hp - want) < 1.0
		if e.uses_ground() and t.circle_blocked(
				Vector2(e.global_position.x, e.global_position.z), e.def.radius - 0.01):
			on_rock2 += 1
	_check("spawner placed %d enemies, none on a boulder" % spawned,
		spawned > 100 and on_rock2 == 0)
	_check("spawned hp follows the total run time (x type, x elite)", hp_ramp)

	# A second gate: stage 2 -> 3 works the same way.
	play.clear_stage_entities()
	await _frames(1)
	var g2: Gate = play.get_gate()
	_place(player, g2.global_position + Vector3(5, 0, 0))
	await _frames(2)
	await _interact()
	g2.advance(Tuning.GATE_CHARGE_TIME + 1.0)
	await _interact()
	var s2 := await _wait_summary(play)
	_check("second summary opens", s2 != null and s2.stats["stage"] == 2)
	await _interact()
	await _frames(3)
	_check("second gate -> stage 3", RunState.stage == 3 and play.get_gate() != g2)
	var frost := Roster.by_id("frost")
	_check("frost unlocked iff stage %d reached (saved)" % Tuning.FROST_UNLOCK_STAGE,
		SaveState.is_available(frost) == (RunState.stage >= Tuning.FROST_UNLOCK_STAGE))
	_check("unlock toast on the HUD", RunState.stage != Tuning.FROST_UNLOCK_STAGE
		or play._hud.toast_text().contains(Locale.t(frost.name_key)))
	_check("nobody inside -> nobody followed", play._enemies_root.get_child_count() == 0)

	play.queue_free()
	await _frames(2)
	print("GATE ", "PASS" if _fails.is_empty() else "FAIL " + str(_fails))
	SaveState.delete_file()
	get_tree().quit(0 if _fails.is_empty() else 1)
