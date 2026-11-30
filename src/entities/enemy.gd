extends Area3D
class_name Enemy
## Base enemy — and the plain walker (blob, runner, brute, splitter, splitling).
##
## Steers around boulders by following the play scene's flow field (straight at
## the player when close with clear line of sight), keeps a little distance from
## its neighbours (separation), deals contact damage on a per-enemy cooldown,
## takes knockback (minus its type's `resist`), and on death drops an XP gem + a
## burst (plus a hit-flash and a floating number on every hit). It is an Area3D
## (not a physics body) so 220 of them stay cheap: movement is manual, and only
## projectile hit-detection uses overlaps.
##
## Other types subclass it (src/entities/enemies/) and override the hooks:
##   _behave(delta, player, to_player, dist) -> desired velocity
##   uses_ground()  — false: ignores boulders + flow field (bat, burrowing)
##   can_touch()    — false: no contact damage (burrowing)
##   _on_death(pos) — extra effects when killed (the base one splits)
## Its `def` (EnemyDef) is set before it enters the tree; `Enemies.instance()`
## builds the right subclass for a def.

var def: EnemyDef
var hp: float = 18.0
var max_hp: float = 18.0
var speed: float = 42.0
var game: Node = null
## True for an enemy that followed the player through the gate.
var carried: bool = false
## Elite modifier ("" = normal): armoured, fast or explosive.
var elite: String = ""

var _knockback: Vector3 = Vector3.ZERO
var _contact_cd: float = 0.0
var _dead: bool = false
var _model: Node3D
var _meshes: Array[MeshInstance3D] = []
var _anim: ModelAnim
var _flash_t: float = 0.0
var _resist: float = 0.0

## Shared white overlay for the hit-flash (one material for the whole horde).
static var _flash_mat: StandardMaterial3D
## One shared tint overlay per elite modifier.
static var _elite_mats: Dictionary = {}


func _ready() -> void:
	if def == null:
		def = Enemies.by_id("blob")
	max_hp = maxf(max_hp, hp)
	_resist = maxf(_resist, def.resist)
	add_to_group("enemy")
	collision_layer = Layers.ENEMY
	collision_mask = 0
	monitoring = false
	monitorable = true

	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = def.radius + 2.0
	shape.shape = sphere
	shape.position.y = _hit_height()
	add_child(shape)

	var visual := load(def.model_path()) as PackedScene
	if visual:
		_model = visual.instantiate() as Node3D
		add_child(_model)
		_collect_meshes(_model)
		_anim = ModelAnim.new(_model)
		_anim.one_shot_finished.connect(_on_one_shot_finished)
		_anim.loop("walk", randf() * Tuning.ENEMY_ANIM_DESYNC)
		if elite != "":
			_model.scale *= Tuning.ELITE_SCALE
			_set_flash(false)
	_setup()


## Subclass hook: runs at the end of _ready (the model exists).
func _setup() -> void:
	pass


## Height of the hit sphere above the feet (where shots fly).
func _hit_height() -> float:
	return 8.0


## Turn this (not yet added) enemy into an elite of `kind`: tougher, faster or
## explosive on death; bigger, tinted, worth more XP.
func make_elite(kind: String, apply_stats: bool = true) -> void:
	elite = kind
	if not apply_stats:
		return
	match kind:
		"armoured":
			hp *= Tuning.ELITE_ARMOURED_HP
			_resist = maxf(_resist, Tuning.ELITE_ARMOURED_RESIST)
		"fast":
			speed *= Tuning.ELITE_FAST_SPEED
	max_hp = hp


## Every visible mesh of the model (not its blob shadow) — the hit-flash targets.
func _collect_meshes(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and c.name != "Shadow":
			_meshes.append(c)
		_collect_meshes(c)


func _set_flash(on: bool) -> void:
	if on and _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_mat.albedo_color = Color(1, 1, 1, 0.85)
	var rest: Material = _elite_mat(elite) if elite != "" else null
	for m in _meshes:
		m.material_overlay = _flash_mat if on else rest


static func _elite_mat(kind: String) -> StandardMaterial3D:
	if not _elite_mats.has(kind):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = UI.ELITE_COLORS.get(kind, Color.WHITE) * Color(1, 1, 1, 0.45)
		_elite_mats[kind] = m
	return _elite_mats[kind]


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0:
			_set_flash(false)
	var player: Node3D = game.get_player() if game else null
	if player == null or not is_instance_valid(player):
		return

	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()

	var want := _behave(delta, player, to_player, dist)
	if _dead:
		return  # the behaviour can end it (a bomber blowing up)
	var vel := want + _knockback
	if game and game.has_method("separation"):
		vel += game.separation(self)
	_move(vel * delta)
	_knockback = _knockback.lerp(Vector3.ZERO, clampf(delta * 6.0, 0.0, 1.0))

	# Face where it's heading, or the player while standing.
	var face := want if want.length_squared() > 0.01 else to_player
	if face.length_squared() > 0.000001:
		rotation.y = atan2(face.x, face.z)
	if _anim and not _anim.current() in ["attack", "hit", "die"]:
		_anim.loop(_move_role() if want.length_squared() > 1.0 else "idle")

	# Contact damage on cooldown.
	_contact_cd = maxf(0.0, _contact_cd - delta)
	if can_touch() and dist < def.radius + Tuning.ENEMY_CONTACT_REACH and _contact_cd <= 0.0 \
			and player.has_method("take_damage"):
		player.take_damage(Tuning.ENEMY_CONTACT_DAMAGE * def.damage)
		_contact_cd = Tuning.ENEMY_CONTACT_COOLDOWN
		# Shove the player a little.
		if player.has_method("apply_knockback") and dist > 0.001:
			player.apply_knockback(-to_player / dist * Tuning.ENEMY_KNOCKBACK_ON_CONTACT)


## Desired velocity this frame. The walker chases along the flow field.
func _behave(_delta: float, player: Node3D, to_player: Vector3, dist: float) -> Vector3:
	return _chase(player, to_player, dist) * speed


## Unit direction toward the player: the flow field around boulders, or
## straight at them when the type ignores the ground.
func _chase(player: Node3D, to_player: Vector3, dist: float) -> Vector3:
	if not uses_ground() or game == null or not game.has_method("steer_direction"):
		return to_player / dist if dist > 0.001 else Vector3.ZERO
	return game.steer_direction(global_position, player.global_position, dist)


## Move by `step`: grounded types slide along boulders and ride the surface.
func _move(step: Vector3) -> void:
	var target := global_position + step
	if uses_ground() and game and game.has_method("resolve_move"):
		target = game.resolve_move(global_position, target, def.radius)
	var lim := Tuning.ARENA_HALF_SIZE - 20.0
	target.x = clampf(target.x, -lim, lim)
	target.z = clampf(target.z, -lim, lim)
	global_position = target
	if game and game.has_method("terrain_height"):
		global_position.y = game.terrain_height(global_position.x, global_position.z)


## The role looped while moving ("walk"; a dashing charger runs).
func _move_role() -> String:
	return "walk"


## False for types that ignore boulders and the flow field.
func uses_ground() -> bool:
	return true


## False while it can't hurt the player by touch.
func can_touch() -> bool:
	return true


func _on_one_shot_finished(_role: String) -> void:
	if not _dead and _anim:
		_anim.loop("walk")


func take_damage(amount: float, knockback: Vector3 = Vector3.ZERO) -> void:
	if _dead:
		return
	hp -= amount
	_knockback += knockback * (1.0 - _resist)
	_flash_t = Tuning.HIT_FLASH_TIME
	_set_flash(true)
	if _anim and _anim.current() in ["walk", "idle"]:
		_anim.once("hit", Tuning.ENEMY_HIT_ANIM_SPEED)
	if game and game.has_method("spawn_damage_number"):
		game.spawn_damage_number(global_position + Vector3(0, 24, 0), amount, carried)
	if hp <= 0.0:
		_die()


## Killed: gem (more for elites), burst, kill count, then type/elite extras.
func _die() -> void:
	if _dead:
		return
	_dead = true
	var pos := global_position
	if game:
		if game.has_method("spawn_gem"):
			game.spawn_gem(pos, def.xp * (Tuning.ELITE_XP_MULT if elite != "" else 1))
		if game.has_method("spawn_fx"):
			game.spawn_fx(FX.death(pos + Vector3(0, 8, 0)))
			game.spawn_fx(FX.ring(pos + Vector3(0, 2, 0), Color("#c890f0"), 22.0, 0.3))
		if game.has_method("register_kill"):
			# Followers through the gate and elites are the "heavy" kills.
			game.register_kill(carried or elite != "")
		if elite == "explosive":
			explode(Tuning.ELITE_EXPLOSION_RADIUS, Tuning.ELITE_EXPLOSION_DAMAGE)
		_on_death(pos)
	queue_free()


## Extra effects when killed (the node is about to go): types with a
## `split_into` (the splitter) break into SPLIT_COUNT smaller enemies.
func _on_death(pos: Vector3) -> void:
	if def.split_into == "" or game == null or not game.has_method("spawn_enemy_type"):
		return
	for i in Tuning.SPLIT_COUNT:
		var a := TAU * i / Tuning.SPLIT_COUNT + randf() * 0.5
		var p := pos + Vector3(cos(a), 0, sin(a)) * Tuning.SPLIT_SPREAD
		if game.has_method("is_blocked_at") and game.is_blocked_at(p.x, p.z):
			p = pos
		var child: Enemy = game.spawn_enemy_type(def.split_into, p)
		if child:
			child.carried = carried


## A blast: hurts the player if within `radius` (rocks don't shield — it's a
## blast, not a shot) and shows a ring.
func explode(radius: float, damage: float) -> void:
	if game == null:
		return
	if game.has_method("spawn_fx"):
		game.spawn_fx(FX.ring(global_position + Vector3(0, 2, 0), Color("#ff6a3a"), radius, 0.35))
	var player: Node3D = game.get_player()
	if player and is_instance_valid(player) and player.has_method("take_damage"):
		var d := player.global_position - global_position
		d.y = 0.0
		if d.length() <= radius:
			player.take_damage(damage)
	if game.has_method("shake"):
		game.shake(Tuning.SHAKE_HEAVY_KILL)


## For the gate: what's needed to re-create this follower on the next map.
func carry_state() -> Dictionary:
	return {"id": def.id, "hp": hp, "speed": speed, "elite": elite}
