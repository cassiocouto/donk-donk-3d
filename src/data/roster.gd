extends RefCounted
class_name Roster
## The character roster — the single source of truth for the fighter list.
##
## Both the game and the placeholder generator call `Roster.all()`, so the
## selection grid, the gameplay avatars and the generated assets are always in
## lockstep. To add a fighter: add an entry here, add its `char.*` strings to
## `locales/translations.csv`, and re-run the generator. Order == grid order.

## Grid dimensions used by Character Select when laying the roster out.
const GRID_COLUMNS := 3


## Returns the ordered roster. Rebuilt on each call so callers can freely
## mutate their copies (e.g. runtime unlocks) without side effects.
static func all() -> Array[CharacterDef]:
	var list: Array[CharacterDef] = []
	list.append(CharacterDef.new(
		"donk", "char.donk.name", "char.donk.role", "char.donk.blurb",
		Color("#e0a878"), Color("#7a4a2b"), Color("#f2c94c"), true))
	list.append(CharacterDef.new(
		"pixie", "char.pixie.name", "char.pixie.role", "char.pixie.blurb",
		Color("#f0c0a0"), Color("#6a4a8a"), Color("#c890f0"), true))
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


## The default starting selection (first unlocked fighter).
static func default_character() -> CharacterDef:
	for c in all():
		if c.unlocked:
			return c
	return all()[0]
