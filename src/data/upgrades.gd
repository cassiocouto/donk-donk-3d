extends RefCounted
class_name Upgrades
## Level-up upgrade pool.
##
## Each upgrade has an id, i18n name/description keys, a single-glyph icon and
## an `apply()` that mutates the player's stats. On each level-up the play scene
## offers three random, distinct upgrades (see `random_choices`).


class Upgrade:
	var id: String
	var name_key: String
	var desc_key: String
	var icon: String

	func _init(p_id: String, p_name: String, p_desc: String, p_icon: String) -> void:
		id = p_id
		name_key = p_name
		desc_key = p_desc
		icon = p_icon

	## Apply this upgrade's effect to `player` (a Player node exposing the
	## tunable stat properties). Kept as a switch so the data table above stays
	## declarative and serialisable.
	func apply(player: Object) -> void:
		match id:
			"damage":
				player.damage += 5.0
			"firerate":
				player.attack_cooldown = maxf(0.16, player.attack_cooldown * 0.82)
			"speed":
				player.move_speed += 15.0
			"maxhp":
				player.max_hp += 25.0
				player.heal(25.0)
			"multishot":
				player.projectile_count += 1
			"magnet":
				player.pickup_radius += 24.0
			"pierce":
				player.pierce += 1
			"projspeed":
				player.projectile_speed += 60.0


static func all() -> Array:
	return [
		Upgrade.new("damage", "up.damage.name", "up.damage.desc", "+"),
		Upgrade.new("firerate", "up.firerate.name", "up.firerate.desc", "%"),
		Upgrade.new("speed", "up.speed.name", "up.speed.desc", ">"),
		Upgrade.new("maxhp", "up.maxhp.name", "up.maxhp.desc", "H"),
		Upgrade.new("multishot", "up.multishot.name", "up.multishot.desc", "*"),
		Upgrade.new("magnet", "up.magnet.name", "up.magnet.desc", "O"),
		Upgrade.new("pierce", "up.pierce.name", "up.pierce.desc", "/"),
		Upgrade.new("projspeed", "up.projspeed.name", "up.projspeed.desc", "^"),
	]


## Pick `count` distinct random upgrades for a level-up offer.
static func random_choices(count: int = 3) -> Array:
	var pool := all()
	pool.shuffle()
	return pool.slice(0, mini(count, pool.size()))
