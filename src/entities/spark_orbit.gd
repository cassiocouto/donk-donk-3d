extends Node3D
class_name SparkOrbit
## Pixie's signature weapon: sparks that circle her and zap every enemy they
## touch (each enemy at most once per `player.attack_cooldown`).
##
## It reads the player's ordinary upgradeable stats instead of having its own,
## so the shared upgrade pool works unchanged:
##   damage           -> spark damage        projectile_count -> more sparks
##   attack_cooldown  -> re-hit delay        projectile_speed -> faster orbit
##   pierce           -> wider orbit
## Sparks pass over boulders (they're magic) — that's the trade for range.

var player: Player

var _angle: float = 0.0
var _sparks: Array[MeshInstance3D] = []
## Enemy instance id -> run time it may be hit again.
var _next_hit: Dictionary = {}
var _clock: float = 0.0

static var _mesh: SphereMesh
static var _mat: StandardMaterial3D


func _ready() -> void:
	if _mesh == null:
		_mesh = SphereMesh.new()
		_mesh.radius = 5.5
		_mesh.height = 11.0
		_mesh.radial_segments = 8
		_mesh.rings = 4
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color("#c890f0")
		_mat.emission_enabled = true
		_mat.emission = Color("#e8c8ff")
		_mat.emission_energy_multiplier = 3.0
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func count() -> int:
	return Tuning.SPARK_COUNT + maxi(0, player.projectile_count - 1) if player else 0


func radius() -> float:
	return Tuning.SPARK_ORBIT_RADIUS + Tuning.SPARK_RADIUS_PER_PIERCE * (player.pierce if player else 0)


## World positions of the sparks right now (also used by the tests).
func spark_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var n := count()
	for i in n:
		var a := _angle + TAU * i / n
		out.append(global_position + Vector3(cos(a), 0, sin(a)) * radius()
			+ Vector3(0, Tuning.SPARK_HEIGHT, 0))
	return out


func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_clock += delta
	var speed := Tuning.SPARK_ORBIT_SPEED * player.projectile_speed / Tuning.PLAYER_PROJECTILE_SPEED
	_angle = wrapf(_angle + speed * delta, 0.0, TAU)
	var points := spark_positions()
	_sync_visuals(points)

	var reach := Tuning.SPARK_HIT_RADIUS + Tuning.ENEMY_RADIUS
	for e in get_tree().get_nodes_in_group("enemy"):
		var enemy := e as Enemy
		if enemy == null:
			continue
		var id := enemy.get_instance_id()
		if _next_hit.get(id, 0.0) > _clock:
			continue
		# Horizontal distance only: on a slope the sparks ride the player's
		# height, not the enemy's.
		var ep := Vector2(enemy.global_position.x, enemy.global_position.z)
		for p in points:
			if Vector2(p.x, p.z).distance_squared_to(ep) <= reach * reach:
				var push := (enemy.global_position - global_position)
				push.y = 0.0
				enemy.take_damage(player.damage,
					push.normalized() * Tuning.SPARK_KNOCKBACK * player.knockback_mult())
				_next_hit[id] = _clock + player.attack_cooldown
				break
	# Forget enemies that are gone, so the dictionary can't grow forever.
	if _next_hit.size() > 512:
		for id in _next_hit.keys():
			if _next_hit[id] < _clock:
				_next_hit.erase(id)


func _sync_visuals(points: Array[Vector3]) -> void:
	while _sparks.size() < points.size():
		var s := MeshInstance3D.new()
		s.mesh = _mesh
		s.material_override = _mat
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(s)
		_sparks.append(s)
	for i in _sparks.size():
		_sparks[i].visible = i < points.size()
		if i < points.size():
			_sparks[i].global_position = points[i]
