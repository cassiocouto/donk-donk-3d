extends Enemy
class_name EnemyFlyer
## Bat: flies straight at the player, over boulders — no mask, no flow field.
## Its body (hit sphere and model) rides BAT_FLY_HEIGHT above the ground, low
## enough that shots fired across open ground still connect.


func _setup() -> void:
	if _model:
		_model.position.y += Tuning.BAT_FLY_HEIGHT


func _hit_height() -> float:
	return Tuning.BAT_FLY_HEIGHT * 0.7


func uses_ground() -> bool:
	return false
