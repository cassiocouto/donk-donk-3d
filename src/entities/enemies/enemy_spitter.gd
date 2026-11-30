extends Enemy
class_name EnemySpitter
## Spitter: walks in until it has the player in range AND in sight, then
## plants itself and lobs a glob every SPITTER_COOLDOWN seconds. Boulders
## block both its view and its shots, so rocks are cover.

var _cool: float = 0.0


func _behave(delta: float, player: Node3D, to_player: Vector3, dist: float) -> Vector3:
	_cool -= delta
	var sees: bool = game == null or not game.has_method("has_line_of_sight") \
		or game.has_line_of_sight(global_position, player.global_position)
	if dist > Tuning.SPITTER_RANGE or not sees:
		return super._behave(delta, player, to_player, dist)
	if _cool <= 0.0 and dist > 0.001 and game and game.has_method("spawn_enemy_shot"):
		_cool = Tuning.SPITTER_COOLDOWN
		game.spawn_enemy_shot(global_position + Vector3(0, 14, 0), to_player / dist)
		if _anim:
			_anim.once("attack", 1.5)
	return Vector3.ZERO
