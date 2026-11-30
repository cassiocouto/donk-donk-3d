extends RefCounted
class_name Enemies
## The enemy roster — the single source of truth for enemy types, like
## `Roster` is for fighters. Numbers live in `Tuning.ENEMY_TYPES`; this file
## adds each type's behaviour and builds the `EnemyDef`s. The generator builds
## `assets/enemies/<id>.tscn` for every entry.
##
## The ten: blob (the basic walker), runner (fast, fragile, in packs), brute
## (slow tank, shrugs off knockback), spitter (stops at range and lobs shots),
## splitter (breaks into two splitlings), bat (flies over rocks), charger
## (winds up and dashes), bomber (stops beside you and explodes), shaman (heals
## the horde from a distance), burrower (tunnels under rocks, surfaces near you).

## id -> behaviour. Order is the order types unlock in.
const TYPES := {
	"blob": "walker",
	"runner": "walker",
	"spitter": "spitter",
	"brute": "walker",
	"splitter": "walker",
	"bat": "flyer",
	"charger": "charger",
	"bomber": "bomber",
	"shaman": "shaman",
	"burrower": "burrower",
	"splitling": "walker",
}

## What each splitting type breaks into.
const SPLITS := {"splitter": "splitling"}

## behaviour -> script of the Enemy subclass that drives it (loaded on use, so
## the subclasses can reference `Enemies` without a preload cycle).
const SCRIPTS := {
	"walker": "res://src/entities/enemy.gd",
	"spitter": "res://src/entities/enemies/enemy_spitter.gd",
	"flyer": "res://src/entities/enemies/enemy_flyer.gd",
	"charger": "res://src/entities/enemies/enemy_charger.gd",
	"bomber": "res://src/entities/enemies/enemy_bomber.gd",
	"shaman": "res://src/entities/enemies/enemy_shaman.gd",
	"burrower": "res://src/entities/enemies/enemy_burrower.gd",
}

## Elite modifiers (see Enemy.make_elite).
const ELITES: Array[String] = ["armoured", "fast", "explosive"]

static var _cache: Dictionary = {}


## Every type, in unlock order (splitling last; it never spawns on its own).
static func all() -> Array[EnemyDef]:
	var list: Array[EnemyDef] = []
	for id in TYPES:
		list.append(by_id(id))
	return list


static func by_id(id: String) -> EnemyDef:
	if _cache.has(id):
		return _cache[id]
	if not TYPES.has(id):
		return null
	var n: Dictionary = Tuning.ENEMY_TYPES[id]
	var d := EnemyDef.new()
	d.id = id
	d.behaviour = TYPES[id]
	d.hp = n.hp
	d.speed = n.speed
	d.damage = n.damage
	d.xp = n.xp
	d.radius = n.radius
	d.resist = n.resist
	d.first_stage = n.first_stage
	d.first_time = n.first_time
	d.weight = n.weight
	d.pack = n.pack
	d.split_into = SPLITS.get(id, "")
	_cache[id] = d
	return d


## A new, not-yet-added enemy node driven by `def`'s behaviour.
static func instance(def: EnemyDef) -> Enemy:
	var e: Enemy = (load(SCRIPTS[def.behaviour]) as GDScript).new()
	e.def = def
	return e


## Types the spawner may pick at stage `stage`, run time `t`.
static func unlocked(stage: int, t: float) -> Array[EnemyDef]:
	var list: Array[EnemyDef] = []
	for d in all():
		if d.unlocked(stage, t):
			list.append(d)
	return list


## Weighted random pick among the unlocked types (blob if none).
static func pick(stage: int, t: float, rng_value: float) -> EnemyDef:
	var list := unlocked(stage, t)
	if list.is_empty():
		return by_id("blob")
	var total := 0.0
	for d in list:
		total += d.weight
	var r := rng_value * total
	for d in list:
		r -= d.weight
		if r <= 0.0:
			return d
	return list[list.size() - 1]
