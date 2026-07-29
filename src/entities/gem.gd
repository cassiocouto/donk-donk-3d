extends Node3D
class_name Gem
## XP pickup. Sits where an enemy died; once the player is within pickup radius
## it accelerates toward them and is collected on contact, granting XP.

const GEM_SCENE := "res://assets/props/gem.tscn"

var value: int = 1
var game: Node = null

var _speed: float = 0.0


func _ready() -> void:
	add_to_group("gem")
	var visual := load(GEM_SCENE)
	if visual:
		add_child(visual.instantiate())


func _physics_process(delta: float) -> void:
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
