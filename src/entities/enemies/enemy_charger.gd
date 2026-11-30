extends Enemy
class_name EnemyCharger
## Charger: walks in; with the player in range and in sight it plants and
## winds up (CHARGER_WINDUP), then dashes in a straight line at
## CHARGER_DASH_SPEED until the dash ends or a boulder stops it, and recovers.

enum State { WALK, WINDUP, DASH, RECOVER }

var state: State = State.WALK
var _t: float = 0.0
var _dash_dir: Vector3 = Vector3.ZERO


func _behave(delta: float, player: Node3D, to_player: Vector3, dist: float) -> Vector3:
	_t -= delta
	match state:
		State.WALK:
			var sees: bool = game == null or not game.has_method("has_line_of_sight") \
				or game.has_line_of_sight(global_position, player.global_position)
			if dist < Tuning.CHARGER_RANGE and sees and dist > 0.001:
				state = State.WINDUP
				_t = Tuning.CHARGER_WINDUP
				_dash_dir = to_player / dist
				rotation.y = atan2(_dash_dir.x, _dash_dir.z)
				if _anim:
					_anim.once("attack")
				return Vector3.ZERO
			return super._behave(delta, player, to_player, dist)
		State.WINDUP:
			if _t <= 0.0:
				state = State.DASH
				_t = Tuning.CHARGER_DASH_TIME
			return Vector3.ZERO
		State.DASH:
			var ahead := global_position + _dash_dir * (def.radius + 4.0)
			var blocked: bool = game != null and game.has_method("is_blocked_at") \
				and game.is_blocked_at(ahead.x, ahead.z)
			if _t <= 0.0 or blocked:
				state = State.RECOVER
				_t = Tuning.CHARGER_RECOVER
				return Vector3.ZERO
			return _dash_dir * Tuning.CHARGER_DASH_SPEED
		_:
			if _t <= 0.0:
				state = State.WALK
			return Vector3.ZERO


func _move_role() -> String:
	return "run" if state == State.DASH else "walk"
