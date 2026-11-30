extends Enemy
class_name EnemyBomber
## Bomber: walks up to the player, stops, flashes for BOMBER_FUSE seconds and
## explodes (BOMBER_RADIUS / BOMBER_DAMAGE), dying without a gem. Kill it
## before the fuse runs out and it pops harmlessly — with its gem.

var fusing: bool = false
var _fuse: float = 0.0
var _blink: float = 0.0


func _behave(delta: float, player: Node3D, to_player: Vector3, dist: float) -> Vector3:
	if not fusing:
		if dist <= Tuning.BOMBER_TRIGGER:
			fusing = true
			_fuse = Tuning.BOMBER_FUSE
			if _anim:
				_anim.once("attack")
			return Vector3.ZERO
		return super._behave(delta, player, to_player, dist)
	_fuse -= delta
	_blink -= delta
	if _blink <= 0.0:
		_blink = Tuning.BOMBER_FUSE / 6.0
		_flash_t = _blink * 0.5
		_set_flash(true)
	if _fuse <= 0.0:
		_detonate()
	return Vector3.ZERO


func _detonate() -> void:
	explode(Tuning.BOMBER_RADIUS, Tuning.BOMBER_DAMAGE)
	if game and game.has_method("spawn_fx"):
		game.spawn_fx(FX.death(global_position + Vector3(0, 8, 0)))
	_dead = true
	queue_free()
