extends Node
## Carries state between screens (autoloaded as `RunState`).
##
## The chosen character survives Character Select -> Play -> Game Over -> Retry.
## The live run's stage (and the enemies following you through a gate) live
## here too. The last run's stats survive Play -> Game Over. Nothing here is
## persisted itself — `record_result` hands the run to SaveState, which keeps
## the bests on disk.

## The CharacterDef the player selected. Set by Character Select, read by Play.
var selected_character: Resource = null

## The live run. Reset by `begin_run()` when Play starts; survives stage swaps.
## Seconds into the run, across ALL stages. This is the `t` every difficulty
## curve in Tuning reads, so the ramp never resets when a new stage loads.
var run_time: float = 0.0
## Current stage number (1-based).
var stage: int = 1
## Enemies captured by the gate on the way out of a stage: [{hp, speed}, ...].
## Filled when the door closes, consumed when the next stage spawns them.
var carried_enemies: Array = []

## Stats from the most recently finished run, populated on death and read by the
## Game Over screen. (Bests across runs live in SaveState, on disk.)
var last_time_survived: float = 0.0
var last_level: int = 1
var last_kills: int = 0
var last_stage: int = 1
## Which bests the last run beat ({time, stage, level, kills} -> bool), from
## SaveState.record_run. Read by Game Over for its "new best" marks.
var last_beat: Dictionary = {}


## Fresh run: clock at 0, stage 1, nothing carried. Called by Play on entry.
func begin_run() -> void:
	run_time = 0.0
	stage = 1
	carried_enemies = []


func record_result(time_survived: float, level: int, kills: int, stage_reached: int = 1) -> void:
	last_time_survived = time_survived
	last_level = level
	last_kills = kills
	last_stage = stage_reached
	last_beat = SaveState.record_run(time_survived, level, kills, stage_reached)
