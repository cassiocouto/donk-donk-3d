extends Node3D
class_name EnemyShot
## A spitter's glob: flies straight, hurts the player on touch (horizontal
## distance), and splats on the first boulder in its way — so rocks are cover.

var game: Node = null
var direction: Vector3 = Vector3.FORWARD

var _life: float = Tuning.ENEMY_SHOT_LIFETIME

static var _mesh: SphereMesh
static var _mat: StandardMaterial3D


func _ready() -> void:
	if _mesh == null:
		_mesh = SphereMesh.new()
		_mesh.radius = Tuning.ENEMY_SHOT_RADIUS
		_mesh.height = Tuning.ENEMY_SHOT_RADIUS * 2.0
		_mesh.radial_segments = 8
		_mesh.rings = 4
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color("#9be15a")
		_mat.emission_enabled = true
		_mat.emission = Color("#c6ff7a")
		_mat.emission_energy_multiplier = 2.0
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	global_position += direction * Tuning.ENEMY_SHOT_SPEED * delta
	if game == null:
		return
	if game.has_method("is_blocked_at") and game.is_blocked_at(global_position.x, global_position.z):
		if game.has_method("spawn_fx"):
			game.spawn_fx(FX.chip(global_position))
		queue_free()
		return
	var player: Node3D = game.get_player()
	if player == null or not is_instance_valid(player):
		return
	var d := Vector2(player.global_position.x - global_position.x,
		player.global_position.z - global_position.z)
	if d.length() <= Tuning.ENEMY_SHOT_RADIUS + Tuning.PLAYER_RADIUS:
		if player.has_method("take_damage"):
			player.take_damage(Tuning.ENEMY_SHOT_DAMAGE)
		queue_free()
