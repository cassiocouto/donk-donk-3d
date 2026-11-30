extends RefCounted
class_name FX
## Tiny procedural particle bursts for hits and deaths, built from code so there
## are no extra committed assets. Each burst is a one-shot GPUParticles3D that
## frees itself after its lifetime.


static func _burst(color: Color, amount: int, speed: float, life: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = true

	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 180.0
	mat.initial_velocity_min = speed * 0.5
	mat.initial_velocity_max = speed
	mat.gravity = Vector3(0, -120, 0)
	mat.scale_min = 0.6
	mat.scale_max = 1.4
	mat.color = color
	p.process_material = mat

	var mesh := BoxMesh.new()
	mesh.size = Vector3(2.4, 2.4, 2.4)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = color
	smat.emission_enabled = true
	smat.emission = color
	smat.emission_energy_multiplier = 1.5
	mesh.material = smat
	p.draw_pass_1 = mesh

	# Self-free once the burst has finished.
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = life + 0.2
	timer.autostart = true
	p.add_child(timer)
	timer.timeout.connect(p.queue_free)
	return p


## Small spark burst where a projectile strikes an enemy.
static func hit(pos: Vector3) -> GPUParticles3D:
	var p := _burst(Color("#ffe070"), 8, 90.0, 0.35)
	p.position = pos
	return p


## Bigger goo burst when an enemy dies.
static func death(pos: Vector3) -> GPUParticles3D:
	var p := _burst(Color("#a050d0"), 16, 130.0, 0.5)
	p.position = pos
	return p


## An expanding ground ring (see FxRing): deaths, level-ups, the gate door.
static func ring(pos: Vector3, color: Color, radius: float, time: float) -> FxRing:
	var r := FxRing.new()
	r.color = color
	r.radius = radius
	r.duration = time
	r.position = pos
	r.process_mode = Node.PROCESS_MODE_ALWAYS  # also plays over a paused sim (door)
	return r


## Grey rock chips where a projectile strikes a boulder.
static func chip(pos: Vector3) -> GPUParticles3D:
	var p := _burst(Color("#9a8e86"), 6, 70.0, 0.3)
	p.position = pos
	return p
