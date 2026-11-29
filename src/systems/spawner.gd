extends Node
class_name Spawner
## The enemy spawner and its difficulty ramp, extracted from the play scene.
##
## Every `Tuning.spawn_interval(t)` seconds it drops a batch of
## `Tuning.batch_size(t)` enemies on a ring around the player — multiplied by
## `Tuning.GATE_SPAWN_MULT` while the stage gate is charging. Spawn points that
## land on a boulder are re-rolled. `t` is the run clock (`game.get_run_time()`).

## Set false to stop spawning (tests, transitions). Carried enemies still spawn.
var enabled: bool = true

var game: Node = null
var enemies_root: Node3D

var _spawn_t: float = 0.0


func _ready() -> void:
	_spawn_t = Tuning.spawn_interval(_t())


func _process(delta: float) -> void:
	if not enabled:
		return
	_spawn_t -= delta
	if _spawn_t > 0.0:
		return
	_spawn_t = Tuning.spawn_interval(_t())
	spawn_batch()


func _t() -> float:
	return game.get_run_time() if game else 0.0


## Current batch multiplier (the gate's charging pressure).
func multiplier() -> float:
	var gate: Gate = game.get_gate() if game and game.has_method("get_gate") else null
	return Tuning.GATE_SPAWN_MULT if gate and gate.is_charging() else 1.0


## Spawn one batch now (respecting MAX_ENEMIES). Returns how many spawned.
func spawn_batch() -> int:
	var count := ceili(Tuning.batch_size(_t()) * multiplier())
	var spawned := 0
	for i in count:
		if enemies_root.get_child_count() >= Tuning.MAX_ENEMIES:
			break
		if spawn_enemy() != null:
			spawned += 1
	return spawned


## One enemy on the spawn ring around the player, or null if every try landed
## on a boulder.
func spawn_enemy() -> Enemy:
	var player: Node3D = game.get_player()
	var pos: Variant = _free_point_on_ring(player.global_position,
		Tuning.SPAWN_RING_MIN, Tuning.SPAWN_RING_MAX)
	if pos == null:
		return null
	var t := _t()
	return spawn_at(pos, Tuning.enemy_hp(t), Tuning.enemy_speed(t))


## Re-spawn enemies carried through the gate around `centre`, each with its
## remaining HP times GATE_CARRY_HP_MULT. Returns the enemies spawned.
func spawn_carried(carried: Array, centre: Vector3) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for c in carried:
		var pos: Variant = _free_point_on_ring(
			centre, Tuning.GATE_CARRY_RING_MIN, Tuning.GATE_CARRY_RING_MAX)
		if pos == null:
			pos = centre  # never drop a follower; the escape rule frees it
		var e := spawn_at(pos, c["hp"] * Tuning.GATE_CARRY_HP_MULT, c["speed"])
		e.carried = true
		out.append(e)
	return out


func spawn_at(pos: Vector3, hp: float, speed: float) -> Enemy:
	var enemy := Enemy.new()
	enemy.game = game
	enemy.hp = hp
	enemy.speed = speed
	enemies_root.add_child(enemy)
	pos.y = game.terrain_height(pos.x, pos.z)
	enemy.global_position = pos
	return enemy


## A random point on the ring [r_min, r_max] around `centre`, inside the arena
## and clear of boulders; null after Tuning.SPAWN_PLACEMENT_TRIES misses.
func _free_point_on_ring(centre: Vector3, r_min: float, r_max: float) -> Variant:
	var terrain: TerrainData = game.get_terrain()
	var lim := Tuning.ARENA_HALF_SIZE - 20.0
	for _try in Tuning.SPAWN_PLACEMENT_TRIES:
		var angle := randf() * TAU
		var dist := randf_range(r_min, r_max)
		var pos := centre + Vector3(cos(angle) * dist, 0, sin(angle) * dist)
		pos.x = clampf(pos.x, -lim, lim)
		pos.z = clampf(pos.z, -lim, lim)
		if terrain == null \
				or not terrain.circle_blocked(Vector2(pos.x, pos.z), Tuning.ENEMY_RADIUS):
			return pos
	return null
