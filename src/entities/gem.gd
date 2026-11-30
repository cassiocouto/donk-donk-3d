extends Node3D
class_name Gem
## XP pickup. Pops out of a dying enemy on a short arc (`pop`), then sits on the
## ground; once the player is within pickup radius it accelerates toward them
## and is collected on contact, granting XP.

const GEM_SCENE := "res://assets/props/gem.tscn"

var value: int = 1
var game: Node = null

var _speed: float = 0.0
var _pop_t: float = -1.0  # < 0: not popping
var _pop_from: Vector3
var _pop_to: Vector3


## Fly from where it spawned to a random nearby free spot on a small arc.
func pop() -> void:
	var a := randf() * TAU
	var d := randf_range(Tuning.GEM_POP_DIST_MIN, Tuning.GEM_POP_DIST_MAX)
	_pop_from = global_position
	_pop_to = global_position + Vector3(cos(a) * d, 0.0, sin(a) * d)
	if game and game.has_method("is_blocked_at") and game.is_blocked_at(_pop_to.x, _pop_to.z):
		_pop_to = _pop_from  # never land in a rock: just hop in place
	_pop_t = 0.0


func _ready() -> void:
	add_to_group("gem")
	var visual := load(GEM_SCENE)
	if visual:
		add_child(visual.instantiate())


func _physics_process(delta: float) -> void:
	if _pop_t >= 0.0:
		_advance_pop(delta)
		return
	var player: Node3D = game.get_player() if game else null
	if player == null or not is_instance_valid(player):
		return

	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()

	var radius: float = player.pickup_radius if "pickup_radius" in player else Tuning.PLAYER_PICKUP_RADIUS
	if dist <= radius:
		# Magnet: accelerate toward the player.
		_speed = minf(_speed + 600.0 * delta, 520.0)
		global_position += to_player.normalized() * _speed * delta

	# Ride the terrain surface.
	if game and game.has_method("terrain_height"):
		global_position.y = game.terrain_height(global_position.x, global_position.z)

	if dist <= Tuning.GEM_PICKUP_DISTANCE:
		if player.has_method("gain_xp"):
			player.gain_xp(value)
		queue_free()


func _advance_pop(delta: float) -> void:
	_pop_t += delta
	var k := minf(1.0, _pop_t / Tuning.GEM_POP_TIME)
	var p := _pop_from.lerp(_pop_to, 1.0 - (1.0 - k) * (1.0 - k))
	var ground: float = game.terrain_height(p.x, p.z) if game and game.has_method("terrain_height") \
		else p.y
	p.y = ground + 4.0 * Tuning.GEM_POP_HEIGHT * k * (1.0 - k)
	global_position = p
	if k >= 1.0:
		_pop_t = -1.0
