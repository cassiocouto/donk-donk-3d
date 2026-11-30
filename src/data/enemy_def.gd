extends Resource
class_name EnemyDef
## One enemy type: identity, behaviour and numbers. Pure data, built by
## `Enemies` from `Tuning.ENEMY_TYPES` and consumed by the spawner, the enemy
## entity and the generator (which builds `assets/enemies/<id>.tscn`).

@export var id: String = ""
## Which Enemy subclass drives it (see `Enemies.SCRIPTS`).
@export var behaviour: String = "walker"
## Multipliers on the time ramp / base numbers (see Tuning.ENEMY_TYPES).
@export var hp: float = 1.0
@export var speed: float = 1.0
@export var damage: float = 1.0
@export var xp: int = 1
@export var radius: float = 9.0
## Share of incoming knockback cancelled (0 = none, 1 = immovable).
@export var resist: float = 0.0
## Spawn rules.
@export var first_stage: int = 1
@export var first_time: float = 0.0
@export var weight: float = 1.0
@export var pack: int = 1
## What it breaks into on death ("" = nothing).
@export var split_into: String = ""


## Path of the generated model scene (real art wrapper or placeholder).
func model_path() -> String:
	return "res://assets/enemies/%s.tscn" % id


## Spawns at stage `stage` after `t` seconds of run time.
func unlocked(stage: int, t: float) -> bool:
	return weight > 0.0 and stage >= first_stage and t >= first_time
