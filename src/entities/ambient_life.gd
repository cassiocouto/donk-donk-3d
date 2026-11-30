extends Node3D
class_name AmbientLife
## Drifting pollen and leaves around the player, so the forest air moves.
## Pure decoration: one CPUParticles3D (cheap, GL Compatibility-safe) in world
## space, re-centred on `target` every frame so the box of particles always
## surrounds what the camera sees.

var target: Node3D

var _particles: CPUParticles3D


func _ready() -> void:
	_particles = CPUParticles3D.new()
	_particles.amount = Tuning.AMBIENT_PARTICLES
	_particles.lifetime = Tuning.AMBIENT_LIFETIME
	_particles.preprocess = Tuning.AMBIENT_LIFETIME
	_particles.local_coords = false
	_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_particles.emission_box_extents = Tuning.AMBIENT_BOX
	_particles.direction = Vector3(0.6, -0.2, 0.3)
	_particles.spread = 50.0
	_particles.gravity = Vector3(0, -2.0, 0)
	_particles.initial_velocity_min = 6.0
	_particles.initial_velocity_max = 16.0
	_particles.angular_velocity_min = -90.0
	_particles.angular_velocity_max = 90.0
	_particles.scale_amount_min = 0.6
	_particles.scale_amount_max = 1.4
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.15, Color(1, 1, 1, 1))
	ramp.add_point(0.85, Color(1, 1, 1, 1))
	_particles.color_ramp = ramp
	var tints := Gradient.new()
	tints.set_color(0, Color("#f4e7a1"))  # pollen
	tints.set_color(1, Color("#9cc46a"))  # leaf
	tints.add_point(0.6, Color("#e0b85a"))  # dry leaf
	_particles.color_initial_ramp = tints

	var quad := QuadMesh.new()
	quad.size = Vector2(3.0, 3.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	_particles.mesh = quad
	_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_particles)


func _process(_delta: float) -> void:
	if target and is_instance_valid(target):
		global_position = target.global_position + Vector3(0, Tuning.AMBIENT_BOX.y, 0)


func particle_count() -> int:
	return _particles.amount if _particles else 0
