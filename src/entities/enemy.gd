extends Area3D
class_name Enemy
## A chasing goo blob. Steers around boulders by following the play scene's
## flow field (straight at the player when close with clear line of sight),
## keeps a little distance from other blobs (separation), deals contact damage
## on a per-enemy cooldown, takes knockback, and on death drops an XP gem + a
## burst (plus a hit-flash and a floating number on every hit). It is an Area3D (not a physics body) so 220 of them stay
## cheap: movement is manual, and only projectile hit-detection uses overlaps.

const BLOB := "res://assets/enemies/blob.tscn"

var hp: float = 18.0
var speed: float = 42.0
var game: Node = null
## True for an enemy that followed the player through the gate.
var carried: bool = false

var _knockback: Vector3 = Vector3.ZERO
var _contact_cd: float = 0.0
var _dead: bool = false
var _meshes: Array[MeshInstance3D] = []
var _anim: ModelAnim
var _flash_t: float = 0.0

## Shared white overlay for the hit-flash (one material for the whole horde).
static var _flash_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("enemy")
	collision_layer = Layers.ENEMY
	collision_mask = 0
	monitoring = false
	monitorable = true

	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 11.0
	shape.shape = sphere
	shape.position.y = 8.0
	add_child(shape)

	var visual := load(BLOB)
	if visual:
		var v: Node = visual.instantiate()
		add_child(v)
		_collect_meshes(v)
		_anim = ModelAnim.new(v)
		_anim.one_shot_finished.connect(func(_r: String) -> void: _anim.loop("walk"))
		_anim.loop("walk", randf() * Tuning.ENEMY_ANIM_DESYNC)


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
	for m in _meshes:
		m.material_overlay = _flash_mat if on else null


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

	# Chase: the play scene picks flow-field vs straight steering.
	var chase := to_player.normalized() if dist > 0.001 else Vector3.ZERO
	var dir := chase
	if game and game.has_method("steer_direction"):
		dir = game.steer_direction(global_position, player.global_position, dist)
	var sep := Vector3.ZERO
	if game and game.has_method("separation"):
		sep = game.separation(self)
	var vel := dir * speed + sep + _knockback
	var target_pos := global_position + vel * delta
	if game and game.has_method("resolve_move"):
		target_pos = game.resolve_move(global_position, target_pos, Tuning.ENEMY_RADIUS)
	global_position = target_pos
	if game and game.has_method("terrain_height"):
		global_position.y = game.terrain_height(global_position.x, global_position.z)
	_knockback = _knockback.lerp(Vector3.ZERO, clampf(delta * 6.0, 0.0, 1.0))

	# Face where it's heading.
	if dir.length_squared() > 0.000001:
		rotation.y = atan2(dir.x, dir.z)

	# Contact damage on cooldown.
	_contact_cd = maxf(0.0, _contact_cd - delta)
	if dist < 16.0 and _contact_cd <= 0.0 and player.has_method("take_damage"):
		player.take_damage(Tuning.ENEMY_CONTACT_DAMAGE)
		_contact_cd = Tuning.ENEMY_CONTACT_COOLDOWN
		# Shove the player a little.
		if player.has_method("apply_knockback"):
			player.apply_knockback(-chase * Tuning.ENEMY_KNOCKBACK_ON_CONTACT)


func take_damage(amount: float, knockback: Vector3 = Vector3.ZERO) -> void:
	if _dead:
		return
	hp -= amount
	_knockback += knockback
	_flash_t = Tuning.HIT_FLASH_TIME
	_set_flash(true)
	if _anim and _anim.current() == "walk":
		_anim.once("hit", Tuning.ENEMY_HIT_ANIM_SPEED)
	if game and game.has_method("spawn_damage_number"):
		game.spawn_damage_number(global_position + Vector3(0, 24, 0), amount, carried)
	if hp <= 0.0:
		_die()


func _die() -> void:
	if _dead:
		return
	_dead = true
	if game:
		if game.has_method("spawn_gem"):
			game.spawn_gem(global_position)
		if game.has_method("spawn_fx"):
			game.spawn_fx(FX.death(global_position + Vector3(0, 8, 0)))
			game.spawn_fx(FX.ring(global_position + Vector3(0, 2, 0),
				Color("#c890f0"), 22.0, 0.3))
		if game.has_method("register_kill"):
			# Followers through the gate are the "heavy" kills (elites later).
			game.register_kill(carried)
	queue_free()
