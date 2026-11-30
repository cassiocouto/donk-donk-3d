extends Enemy
class_name EnemyBurrower
## Burrower: travels underground — invisible, untargetable, harmless, straight
## under the boulders at BURROW_SPEED_MULT x speed — and surfaces on a free
## spot within BURROW_SURFACE_DIST of the player, then fights as a walker.

var burrowed: bool = true
var _dust: float = 0.0


func _setup() -> void:
	_set_burrowed(true)


func _set_burrowed(on: bool) -> void:
	burrowed = on
	monitorable = not on
	if _model:
		_model.visible = not on
	if on:
		remove_from_group("enemy")
	else:
		add_to_group("enemy")


func uses_ground() -> bool:
	return not burrowed


func can_touch() -> bool:
	return not burrowed


func _behave(delta: float, player: Node3D, to_player: Vector3, dist: float) -> Vector3:
	if not burrowed:
		return super._behave(delta, player, to_player, dist)
	_dust -= delta
	if _dust <= 0.0 and game and game.has_method("spawn_fx"):
		_dust = 0.35
		game.spawn_fx(FX.chip(global_position + Vector3(0, 2, 0)))
	var free: bool = game == null or not game.has_method("get_terrain") or game.get_terrain() == null \
		or not game.get_terrain().circle_blocked(
			Vector2(global_position.x, global_position.z), def.radius)
	if dist <= Tuning.BURROW_SURFACE_DIST and free:
		_surface()
		return Vector3.ZERO
	return (to_player / maxf(dist, 0.001)) * speed * Tuning.BURROW_SPEED_MULT


func _surface() -> void:
	_set_burrowed(false)
	if game and game.has_method("spawn_fx"):
		game.spawn_fx(FX.death(global_position + Vector3(0, 4, 0)))
		game.spawn_fx(FX.ring(global_position + Vector3(0, 2, 0), Color("#a07a4a"), 30.0, 0.3))
	if _anim:
		_anim.once("attack")
