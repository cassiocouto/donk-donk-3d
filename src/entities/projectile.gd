extends Area3D
class_name Projectile
## Auto-attack projectile. Travels in a straight line on the XZ plane, detects
## enemies via area overlap, deals damage + knockback, and dies once its pierce
## budget is spent, it hits a boulder, or it leaves the arena / times out.

var direction: Vector3 = Vector3.FORWARD
var speed: float = 300.0
var damage: float = 18.0
var knockback: float = 90.0
var pierce: int = 0

var game: Node = null
var _life: float = 3.0
var _already_hit: Array = []


func _ready() -> void:
	collision_layer = Layers.PROJECTILE
	collision_mask = Layers.ENEMY
	monitoring = true

	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 6.0
	shape.shape = sphere
	add_child(shape)

	var mesh := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 4.0
	m.height = 8.0
	m.radial_segments = 8
	m.rings = 4
	mesh.mesh = m
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color("#ffe070")
	smat.emission_enabled = true
	smat.emission = Color("#ffd040")
	smat.emission_energy_multiplier = 2.0
	mesh.material_override = smat
	add_child(mesh)

	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	# Hug the terrain at roughly enemy-body height so hits land on slopes.
	if game and game.has_method("terrain_height"):
		global_position.y = game.terrain_height(global_position.x, global_position.z) + 12.0
	# Boulders stop shots (a chip of rock where it struck).
	if game and game.has_method("is_blocked_at") \
			and game.is_blocked_at(global_position.x, global_position.z):
		if game.has_method("spawn_fx"):
			game.spawn_fx(FX.chip(global_position))
		queue_free()
		return
	_life -= delta
	if _life <= 0.0 or absf(global_position.x) > Tuning.ARENA_HALF_SIZE \
			or absf(global_position.z) > Tuning.ARENA_HALF_SIZE:
		queue_free()


func _on_area_entered(area: Area3D) -> void:
	if not (area is Enemy):
		return
	if area in _already_hit:
		return
	_already_hit.append(area)

	var enemy := area as Enemy
	enemy.take_damage(damage, direction * knockback)
	if game and game.has_method("spawn_fx"):
		game.spawn_fx(FX.hit(global_position))

	if pierce > 0:
		pierce -= 1
	else:
		queue_free()
