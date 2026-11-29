extends RefCounted
class_name Maps
## Single source of truth for the generated terrain maps.
##
## Both the game (Play, MenuBackdrop) and the generator (`tools/map_gen.gd`)
## use these paths and the variant count, so they can never drift. Each variant
## `i` is a pair: a visual scene (`terrain_<i>.tscn`) and its sampleable
## `TerrainData` (`terrain_<i>.tres`).

## How many terrain variants the generator produces / the game picks from.
const COUNT := 3


static func scene_path(i: int) -> String:
	return "res://assets/env/terrain_%d.tscn" % i


static func data_path(i: int) -> String:
	return "res://assets/env/terrain_%d.tres" % i


## A random variant index (used per run). Deterministic callers can pass their
## own index instead.
static func random_index() -> int:
	return randi() % COUNT


## A random variant different from `current` (the next stage's map), so two
## stages in a row never share a layout.
static func random_other(current: int) -> int:
	if COUNT < 2:
		return 0
	return (current + 1 + randi() % (COUNT - 1)) % COUNT
