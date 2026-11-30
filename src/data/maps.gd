extends RefCounted
class_name Maps
## Single source of truth for the generated terrain maps.
##
## Both the game (Play, MenuBackdrop) and the generator (`tools/map_gen.gd`)
## use these paths and the variant count, so they can never drift. Each variant
## `i` is a pair: a visual scene (`terrain_<i>.tscn`) and its sampleable
## `TerrainData` (`terrain_<i>.tres`).
##
## Variants come in density tiers (`Tuning.MAP_DENSITY_TIERS`): variant `i`
## belongs to tier `i / PER_TIER`. Stage N draws from tier
## `Tuning.map_tier(N)`, so the boulders thicken as the run goes on.

## Variants generated per density tier.
const PER_TIER := 3
## How many density tiers there are.
const TIERS := 3
## How many terrain variants the generator produces / the game picks from.
const COUNT := PER_TIER * TIERS


static func scene_path(i: int) -> String:
	return "res://assets/env/terrain_%d.tscn" % i


static func data_path(i: int) -> String:
	return "res://assets/env/terrain_%d.tres" % i


## Density tier of variant `i`.
static func tier_of(i: int) -> int:
	return i / PER_TIER


## A random variant of any tier (menu backdrops, tests).
static func random_index() -> int:
	return randi() % COUNT


## A random variant for stage `stage`, from its density tier and never equal
## to `current` (so two stages in a row never share a layout).
static func random_for_stage(stage: int, current: int = -1) -> int:
	var base := Tuning.map_tier(stage) * PER_TIER
	var options: Array[int] = []
	for k in PER_TIER:
		if base + k != current:
			options.append(base + k)
	return options[randi() % options.size()]
