extends Enemy
class_name EnemyShaman
## Shaman: hangs back around SHAMAN_KEEP_DIST from the player (backing off
## when crowded, closing in when far) and every SHAMAN_PULSE seconds heals the
## enemies within SHAMAN_RADIUS by SHAMAN_HEAL of their max HP.

var _pulse: float = Tuning.SHAMAN_PULSE


func _behave(delta: float, player: Node3D, to_player: Vector3, dist: float) -> Vector3:
	_pulse -= delta
	if _pulse <= 0.0:
		_pulse = Tuning.SHAMAN_PULSE
		heal_pulse()
	if dist > Tuning.SHAMAN_KEEP_DIST * 1.3:
		return super._behave(delta, player, to_player, dist)
	if dist < Tuning.SHAMAN_KEEP_DIST and dist > 0.001:
		return -to_player / dist * speed
	return Vector3.ZERO


## Heal every hurt enemy in range (itself included). Returns how many it healed.
func heal_pulse() -> int:
	var healed := 0
	for e in get_tree().get_nodes_in_group("enemy"):
		var other := e as Enemy
		if other == null or other._dead or other.hp >= other.max_hp:
			continue
		var d := other.global_position - global_position
		d.y = 0.0
		if d.length() <= Tuning.SHAMAN_RADIUS:
			other.hp = minf(other.max_hp, other.hp + other.max_hp * Tuning.SHAMAN_HEAL)
			healed += 1
	if game and game.has_method("spawn_fx"):
		game.spawn_fx(FX.ring(global_position + Vector3(0, 2, 0), Color("#7cf2a0"),
			Tuning.SHAMAN_RADIUS, 0.45))
	if _anim:
		_anim.once("attack")
	return healed
