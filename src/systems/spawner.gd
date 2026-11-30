extends Node
class_name Spawner
## The enemy spawner and its difficulty ramp, extracted from the play scene.
##
## Every `Tuning.spawn_interval(t)` seconds it drops a batch of
## `Tuning.batch_size(t)` spawns (each a weighted pick of the unlocked enemy
## types, sometimes an elite, sometimes a pack) on a ring around the player — multiplied by
## `Tuning.GATE_SPAWN_MULT` while the stage gate is charging. Spawn points that
## land on a boulder are re-rolled. `t` is the run clock (`game.get_run_time()`).

## Set false to stop spawning (tests, transitions). Carried enemies still spawn.
var enabled: bool = true

var game: Node = null
var enemies_root: Node3D

var _spawn_t: float = 0.0
## Spawns owed by the current batch, paid out at most SPAWN_MAX_PER_FRAME a
## frame: instancing a rigged model costs ~0.6-1.4 ms, so a late-game batch of
## ~45 at once would hitch.
var _pending: int = 0


func _ready() -> void:
	_spawn_t = Tuning.spawn_interval(_t())


func _process(delta: float) -> void:
	if not enabled:
		_pending = 0
		return
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = Tuning.spawn_interval(_t())
		_pending += batch_count()
	var n := mini(_pending, Tuning.SPAWN_MAX_PER_FRAME)
	_pending -= n
	for _i in n:
		if enemies_root.get_child_count() >= Tuning.MAX_ENEMIES:
			_pending = 0
			break
		spawn_enemy()


## How many spawns the next batch holds (gate pressure included).
func batch_count() -> int:
	return ceili(Tuning.batch_size(_t()) * multiplier())


## Spawns still queued from the current batch.
func pending() -> int:
	return _pending


func _t() -> float:
	return game.get_run_time() if game else 0.0


## Current batch multiplier (the gate's charging pressure).
func multiplier() -> float:
	var gate: Gate = game.get_gate() if game and game.has_method("get_gate") else null
	return Tuning.GATE_SPAWN_MULT if gate and gate.is_charging() else 1.0


## Spawn a whole batch right now (respecting MAX_ENEMIES), bypassing the
## per-frame spread — for tests and scripted moments. Returns how many spawned.
func spawn_batch() -> int:
	var count := batch_count()
	var spawned := 0
	for i in count:
		if enemies_root.get_child_count() >= Tuning.MAX_ENEMIES:
			break
		if spawn_enemy() != null:
			spawned += 1
	return spawned


## One spawn on the ring around the player: a type picked by weight among
## those unlocked for this stage and run time (see Tuning.ENEMY_TYPES), maybe
## an elite, plus the rest of its pack nearby. Returns the first enemy, or null
## if every try landed on a boulder.
func spawn_enemy() -> Enemy:
	var player: Node3D = game.get_player()
	var t := _t()
	var def := Enemies.pick(RunState.stage, t, randf())
	var pos: Variant = _free_point_on_ring(player.global_position,
		Tuning.SPAWN_RING_MIN, Tuning.SPAWN_RING_MAX, def.radius)
	if pos == null:
		return null
	var elite := ""
	if randf() < Tuning.elite_chance(RunState.stage):
		elite = Enemies.ELITES[randi() % Enemies.ELITES.size()]
	var first := spawn_type(def, pos, elite)
	for _i in def.pack - 1:
		if enemies_root.get_child_count() >= Tuning.MAX_ENEMIES:
			break
		var near: Variant = _free_point_on_ring(pos, Tuning.SPAWN_PACK_SPREAD * 0.4,
			Tuning.SPAWN_PACK_SPREAD, def.radius)
		if near != null:
			spawn_type(def, near)
	return first


## One enemy of `def` at `pos` on the current time ramp (optionally elite).
func spawn_type(def: EnemyDef, pos: Vector3, elite: String = "") -> Enemy:
	var t := _t()
	return spawn_at(pos, Tuning.enemy_hp(t) * def.hp, Tuning.enemy_speed(t) * def.speed,
		def, elite)


## Re-spawn enemies carried through the gate around `centre` — same type and
## elite modifier, remaining HP times GATE_CARRY_HP_MULT. Returns them.
func spawn_carried(carried: Array, centre: Vector3) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for c in carried:
		var def := Enemies.by_id(c.get("id", "blob"))
		var pos: Variant = _free_point_on_ring(
			centre, Tuning.GATE_CARRY_RING_MIN, Tuning.GATE_CARRY_RING_MAX, def.radius)
		if pos == null:
			pos = centre  # never drop a follower; the escape rule frees it
		# The elite's look and death blast come along; its stats are already in
		# the carried hp/speed, so they aren't applied twice.
		var e := spawn_at(pos, c["hp"] * Tuning.GATE_CARRY_HP_MULT, c["speed"], def,
			c.get("elite", ""), false)
		e.carried = true
		out.append(e)
	return out


## Add an enemy (`def` defaults to the blob) with exactly this hp and speed.
func spawn_at(pos: Vector3, hp: float, speed: float, def: EnemyDef = null,
		elite: String = "", elite_stats: bool = true) -> Enemy:
	if def == null:
		def = Enemies.by_id("blob")
	var enemy := Enemies.instance(def)
	enemy.game = game
	enemy.hp = hp
	enemy.max_hp = hp
	enemy.speed = speed
	if elite != "":
		enemy.make_elite(elite, elite_stats)
	enemies_root.add_child(enemy)
	pos.y = game.terrain_height(pos.x, pos.z)
	enemy.global_position = pos
	return enemy


## A random point on the ring [r_min, r_max] around `centre`, inside the arena
## and clear of boulders for a body of `radius`; null after
## Tuning.SPAWN_PLACEMENT_TRIES misses.
func _free_point_on_ring(centre: Vector3, r_min: float, r_max: float,
		radius: float = Tuning.ENEMY_RADIUS) -> Variant:
	var terrain: TerrainData = game.get_terrain()
	var lim := Tuning.ARENA_HALF_SIZE - 20.0
	for _try in Tuning.SPAWN_PLACEMENT_TRIES:
		var angle := randf() * TAU
		var dist := randf_range(r_min, r_max)
		var pos := centre + Vector3(cos(angle) * dist, 0, sin(angle) * dist)
		pos.x = clampf(pos.x, -lim, lim)
		pos.z = clampf(pos.z, -lim, lim)
		if terrain == null \
				or not terrain.circle_blocked(Vector2(pos.x, pos.z), radius):
			return pos
	return null
