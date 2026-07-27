extends Node
## Carries state between screens (autoloaded as `RunState`).
##
## The chosen character survives Character Select -> Play -> Game Over -> Retry.
## The last run's stats survive Play -> Game Over. Nothing here is persisted to
## disk; it is purely the baton passed between scenes.

## The CharacterDef the player selected. Set by Character Select, read by Play.
var selected_character: Resource = null

## Stats from the most recently finished run, populated on death and read by the
## Game Over screen.
var last_time_survived: float = 0.0
var last_level: int = 1
var last_kills: int = 0


func record_result(time_survived: float, level: int, kills: int) -> void:
	last_time_survived = time_survived
	last_level = level
	last_kills = kills
