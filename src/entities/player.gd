extends Node3D
class_name Player
## The player fighter. Handles movement, the auto-attack, HP with i-frames and
## XP / levelling. Combat stats are plain vars so upgrades can mutate them
## directly (see `src/data/upgrades.gd`). Reports changes to the play scene via
## signals rather than reaching into the HUD.

signal hp_changed(hp: float, max_hp: float)
signal xp_changed(xp: int, to_level: int, level: int)
signal leveled_up(pending: int)
signal died

# --- Mutable combat stats (seeded from Tuning) -----------------------------
var max_hp: float = Tuning.PLAYER_MAX_HP
var hp: float = Tuning.PLAYER_MAX_HP
var move_speed: float = Tuning.PLAYER_MOVE_SPEED
var pickup_radius: float = Tuning.PLAYER_PICKUP_RADIUS
var damage: float = Tuning.PLAYER_DAMAGE
var attack_cooldown: float = Tuning.PLAYER_ATTACK_COOLDOWN
var projectile_speed: float = Tuning.PLAYER_PROJECTILE_SPEED
var projectile_count: int = Tuning.PLAYER_PROJECTILE_COUNT
var attack_range: float = Tuning.PLAYER_ATTACK_RANGE
var pierce: int = Tuning.PLAYER_PIERCE

# --- Progression -----------------------------------------------------------
var level: int = 1
var xp: int = 0
var xp_to_level: int = Tuning.PLAYER_XP_TO_LEVEL

var game: Node = null
## Pixie's orbiting sparks (null for bolt fighters).
var sparks: SparkOrbit

var _character: CharacterDef
var _model_holder: Node3D
var _anim: ModelAnim
var _attack_t: float = 0.0
var _iframes: float = 0.0
var _knockback: Vector3 = Vector3.ZERO
var _dead: bool = false
var _walking: bool = false


func setup(character: CharacterDef) -> void:
	_character = character


func _ready() -> void:
	add_to_group("player")
	if _character == null:
		_character = Roster.default_character()
	# The fighter's own starting stats (upgrades grow them from here).
	max_hp = _character.max_hp
	hp = max_hp
	move_speed = _character.move_speed
	damage = _character.damage
	attack_cooldown = _character.attack_cooldown
	pierce = _character.pierce

	_model_holder = Node3D.new()
	add_child(_model_holder)
	var model_scene: PackedScene = load(_character.model_path())
	if model_scene:
		var model := model_scene.instantiate()
		_model_holder.add_child(model)
		_anim = ModelAnim.new(model)
		_anim.one_shot_finished.connect(_on_one_shot_finished)
		_anim.loop("idle")

	if _character.weapon == "sparks":
		sparks = SparkOrbit.new()
		sparks.name = "Sparks"
		sparks.player = self
		add_child(sparks)

	# Emit initial state so the HUD initialises.
	hp_changed.emit(hp, max_hp)
	xp_changed.emit(xp, xp_to_level, level)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_iframes = maxf(0.0, _iframes - delta)
	_handle_movement(delta)
	_handle_attack(delta)


# ---------------------------------------------------------------------------
# Movement
# ---------------------------------------------------------------------------

func _handle_movement(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := Vector3(input.x, 0.0, input.y)
	# Make movement relative to the camera so "up" always heads away from it,
	# even after the camera has been rotated.
	if game and game.has_method("get_camera_yaw"):
		dir = dir.rotated(Vector3.UP, game.get_camera_yaw())

	var vel := dir * move_speed + _knockback
	var target_pos := global_position + vel * delta
	# Boulders: slide along blocked cells instead of passing through them.
	if game and game.has_method("resolve_move"):
		target_pos = game.resolve_move(global_position, target_pos, Tuning.PLAYER_RADIUS)
	global_position = target_pos
	_knockback = _knockback.lerp(Vector3.ZERO, clampf(delta * 8.0, 0.0, 1.0))

	# Clamp to the arena.
	var lim := Tuning.ARENA_HALF_SIZE - 20.0
	global_position.x = clampf(global_position.x, -lim, lim)
	global_position.z = clampf(global_position.z, -lim, lim)

	# Ride the terrain surface. The surface is slope-limited (fully walkable),
	# so snapping Y here can never strand the player.
	if game and game.has_method("terrain_height"):
		global_position.y = game.terrain_height(global_position.x, global_position.z)

	# Face + animate.
	var moving := dir.length() > 0.05
	if moving and _model_holder:
		var target := global_position + dir
		_model_holder.look_at(target, Vector3.UP)
	_set_walking(moving)


func _set_walking(walking: bool) -> void:
	if walking == _walking:
		return
	_walking = walking
	if _anim and not _anim.current() in ["attack", "hit", "die"]:
		_anim.loop("walk" if walking else "idle")


## Back to idle/walk once an attack or hit clip ends (death holds its last pose).
func _on_one_shot_finished(role: String) -> void:
	if role != "die" and not _dead:
		_anim.loop("walk" if _walking else "idle")


func apply_knockback(force: Vector3) -> void:
	_knockback += force


# ---------------------------------------------------------------------------
# Auto-attack
# ---------------------------------------------------------------------------

func _handle_attack(delta: float) -> void:
	if weapon() != "bolts":
		return  # sparks do their own hitting (SparkOrbit)
	_attack_t = maxf(0.0, _attack_t - delta)
	if _attack_t > 0.0:
		return
	var target := _nearest_enemy()
	if target == null:
		return
	_attack_t = attack_cooldown
	_fire_at(target.global_position)
	# Standing still: swing at the target (while running the legs keep going).
	if _anim and not _walking and _anim.current() != "hit":
		_anim.once("attack", Tuning.PLAYER_ATTACK_ANIM_SPEED)


func weapon() -> String:
	return _character.weapon if _character else "bolts"


func knockback_mult() -> float:
	return _character.knockback if _character else 1.0


func character() -> CharacterDef:
	return _character


## The closest enemy in range that a shot can actually reach (boulders block
## line of sight, so the auto-aim never wastes shots into a rock).
func _nearest_enemy() -> Node3D:
	var best: Node3D = null
	var best_d := attack_range * attack_range
	var can_check := game != null and game.has_method("has_line_of_sight")
	for e in get_tree().get_nodes_in_group("enemy"):
		if not (e is Node3D):
			continue
		var p := (e as Node3D).global_position
		var d := global_position.distance_squared_to(p)
		if d < best_d and (not can_check or game.has_line_of_sight(global_position, p)):
			best_d = d
			best = e
	return best


func _fire_at(target_pos: Vector3) -> void:
	var aim := target_pos - global_position
	aim.y = 0.0
	if aim.length() < 0.001:
		return
	aim = aim.normalized()
	var base_angle := atan2(aim.x, aim.z)

	# Fan the shots symmetrically around the aim direction.
	var spread := deg_to_rad(Tuning.PLAYER_MULTISHOT_SPREAD)
	var start := -spread * (projectile_count - 1) * 0.5
	for i in projectile_count:
		var angle := base_angle + start + spread * i
		var dir := Vector3(sin(angle), 0.0, cos(angle))
		if game and game.has_method("spawn_projectile"):
			game.spawn_projectile(global_position + Vector3(0, 16, 0), dir, {
				"speed": projectile_speed,
				"damage": damage,
				"knockback": Tuning.PROJECTILE_KNOCKBACK * knockback_mult(),
				"pierce": pierce,
			})


# ---------------------------------------------------------------------------
# Health
# ---------------------------------------------------------------------------

func take_damage(amount: float) -> void:
	if _dead or _iframes > 0.0:
		return
	hp = maxf(0.0, hp - amount)
	_iframes = Tuning.PLAYER_HURT_IFRAMES
	hp_changed.emit(hp, max_hp)
	if _anim and hp > 0.0:
		_anim.once("hit")
	if game and game.has_method("on_player_hurt"):
		game.on_player_hurt()
	if hp <= 0.0:
		_die()


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)
	hp_changed.emit(hp, max_hp)


func _die() -> void:
	if _dead:
		return
	_dead = true
	if _anim:
		_anim.once("die")
	died.emit()


# ---------------------------------------------------------------------------
# Progression
# ---------------------------------------------------------------------------

func gain_xp(amount: int) -> void:
	xp += amount
	var pending := 0
	while xp >= xp_to_level:
		xp -= xp_to_level
		level += 1
		xp_to_level = Tuning.next_xp_to_level(xp_to_level)
		pending += 1
	xp_changed.emit(xp, xp_to_level, level)
	if pending > 0:
		leveled_up.emit(pending)
