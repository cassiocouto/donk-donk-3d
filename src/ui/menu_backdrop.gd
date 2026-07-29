extends Node3D
class_name MenuBackdrop
## Live 3D arena backdrop with a slowly orbiting camera, shared by the Main Menu,
## Character Select and Game Over screens. Instances the generated arena scene
## and glides a camera around it for a calm, atmospheric background.

const ARENA := "res://assets/env/arena.tscn"

@export var orbit_radius: float = 360.0
@export var orbit_height: float = 240.0
@export var orbit_speed: float = 0.08  # radians / sec
@export var look_at_height: float = 30.0

var _camera: Camera3D
var _angle: float = 0.0


## Which terrain variant to show behind the menus.
@export var terrain_index: int = 0


func _ready() -> void:
	var arena_scene: PackedScene = load(ARENA)
	if arena_scene:
		add_child(arena_scene.instantiate())
	var terrain_scene: PackedScene = load(Maps.scene_path(terrain_index))
	if terrain_scene:
		add_child(terrain_scene.instantiate())

	_camera = Camera3D.new()
	_camera.fov = 55.0
	add_child(_camera)
	_update_camera(0.0)


func _process(delta: float) -> void:
	_angle += orbit_speed * delta
	_update_camera(delta)


func _update_camera(_delta: float) -> void:
	if _camera == null:
		return
	var pos := Vector3(
		cos(_angle) * orbit_radius, orbit_height, sin(_angle) * orbit_radius
	)
	_camera.global_position = pos
	_camera.look_at(Vector3(0, look_at_height, 0), Vector3.UP)
