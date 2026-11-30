extends Resource
class_name CharacterDef
## Definition of a playable fighter.
##
## This is pure data: identity, i18n keys and a colour palette. It is consumed
## by BOTH the running game (menus, gameplay) and the placeholder generator
## (`tools/gen_placeholders.gd`), so the two can never drift. All display text
## is referenced by translation key, never a literal string.

## Stable identifier, also the base name of generated assets (`<id>.tscn`).
@export var id: String = ""

## Translation keys for the localized name / role / blurb.
@export var name_key: String = ""
@export var role_key: String = ""
@export var blurb_key: String = ""

## Palette used to colour the low-poly blockout and portrait.
@export var skin: Color = Color.WHITE
@export var body: Color = Color.WHITE
@export var accent: Color = Color.WHITE
@export var outline: Color = Color("#1a1420")

## Combat stats the run starts with (upgrades grow them from here).
@export var max_hp: float = Tuning.PLAYER_MAX_HP
@export var move_speed: float = Tuning.PLAYER_MOVE_SPEED
@export var damage: float = Tuning.PLAYER_DAMAGE
@export var attack_cooldown: float = Tuning.PLAYER_ATTACK_COOLDOWN
@export var pierce: int = Tuning.PLAYER_PIERCE
## Knockback multiplier on this fighter's hits.
@export var knockback: float = 1.0
## Signature weapon: "bolts" (aimed shots) or "sparks" (orbiting sparks).
@export var weapon: String = "bolts"

## Finished fighters (real model, stats, signature weapon) are the only ones a
## release build offers; the rest stay as dev-only placeholders.
@export var finished: bool = false

## Locked characters appear dimmed in the grid and cannot be confirmed.
@export var unlocked: bool = true
## For a locked character: reaching this stage in any run unlocks it for good
## (saved by SaveState). 0 = no unlock condition.
@export var unlock_stage: int = 0


func _init(
	p_id := "",
	p_name := "",
	p_role := "",
	p_blurb := "",
	p_skin := Color.WHITE,
	p_body := Color.WHITE,
	p_accent := Color.WHITE,
	p_unlocked := true
) -> void:
	id = p_id
	name_key = p_name
	role_key = p_role
	blurb_key = p_blurb
	skin = p_skin
	body = p_body
	accent = p_accent
	unlocked = p_unlocked


## Convenience: path to this character's generated model scene.
func model_path() -> String:
	return "res://assets/characters/%s.tscn" % id


## Convenience: path to this character's generated portrait texture.
func portrait_path() -> String:
	return "res://assets/characters/%s_portrait.png" % id
