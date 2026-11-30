extends RefCounted
class_name Roster
## The character roster — the single source of truth for the fighter list.
##
## Both the game and the placeholder generator call `Roster.all()` (screens
## use `Roster.playable()`, which hides unfinished fighters in release), so the
## selection grid, the gameplay avatars and the generated assets are always in
## lockstep. To add a fighter: add an entry here, add its `char.*` strings to
## `locales/translations.csv`, and re-run the generator. Order == grid order.

## Grid dimensions used by Character Select when laying the roster out.
const GRID_COLUMNS := 3


## Returns the ordered roster. Rebuilt on each call so callers can freely
## mutate their copies (e.g. runtime unlocks) without side effects.
static func all() -> Array[CharacterDef]:
	var list: Array[CharacterDef] = []
	# Donk: tough and slow; heavy bolts that pierce and shove.
	var donk := CharacterDef.new(
		"donk", "char.donk.name", "char.donk.role", "char.donk.blurb",
		Color("#e0a878"), Color("#7a4a2b"), Color("#f2c94c"), true)
	donk.max_hp = Tuning.DONK_MAX_HP
	donk.move_speed = Tuning.DONK_MOVE_SPEED
	donk.damage = Tuning.DONK_DAMAGE
	donk.attack_cooldown = Tuning.DONK_ATTACK_COOLDOWN
	donk.pierce = Tuning.DONK_PIERCE
	donk.knockback = Tuning.DONK_KNOCKBACK
	donk.weapon = "bolts"
	donk.finished = true
	list.append(donk)
	# Pixie: fragile and quick; sparks orbit her instead of shots.
	var pixie := CharacterDef.new(
		"pixie", "char.pixie.name", "char.pixie.role", "char.pixie.blurb",
		Color("#f0c0a0"), Color("#6a4a8a"), Color("#c890f0"), true)
	pixie.max_hp = Tuning.PIXIE_MAX_HP
	pixie.move_speed = Tuning.PIXIE_MOVE_SPEED
	pixie.damage = Tuning.PIXIE_DAMAGE
	pixie.attack_cooldown = Tuning.PIXIE_ATTACK_COOLDOWN
	pixie.weapon = "sparks"
	pixie.finished = true
	list.append(pixie)
	list.append(CharacterDef.new(
		"rusty", "char.rusty.name", "char.rusty.role", "char.rusty.blurb",
		Color("#d89060"), Color("#a03828"), Color("#f07040"), true))
	list.append(CharacterDef.new(
		"bolt", "char.bolt.name", "char.bolt.role", "char.bolt.blurb",
		Color("#f0c890"), Color("#b89a1e"), Color("#f8e050"), true))
	list.append(CharacterDef.new(
		"fern", "char.fern.name", "char.fern.role", "char.fern.blurb",
		Color("#c8a880"), Color("#3a7a4a"), Color("#78d080"), true))
	var frost := CharacterDef.new(
		"frost", "char.frost.name", "char.frost.role", "char.frost.blurb",
		Color("#d0d8e0"), Color("#3a6a8a"), Color("#80d0f0"), false)
	frost.unlock_stage = Tuning.FROST_UNLOCK_STAGE
	list.append(frost)
	return list


## Look up a fighter by id, or null if unknown.
static func by_id(id: String) -> CharacterDef:
	for c in all():
		if c.id == id:
			return c
	return null


## The fighters this build offers: every one in a debug build (dev
## placeholders included), only the `finished` ones in a release build.
static func playable(include_unfinished: bool = OS.is_debug_build()) -> Array[CharacterDef]:
	var list: Array[CharacterDef] = []
	for c in all():
		if c.finished or include_unfinished:
			list.append(c)
	return list


## The default starting selection (first unlocked playable fighter).
static func default_character() -> CharacterDef:
	for c in playable():
		if c.unlocked:
			return c
	return all()[0]
