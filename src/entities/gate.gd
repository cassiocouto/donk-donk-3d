extends Node3D
class_name Gate
## The stage gate: find it, charge it under pressure, close the door behind you.
##
##   IDLE      waiting. Interact inside the zone -> CHARGING.
##   CHARGING  charge rises only while the player is inside the zone
##             (Tuning.GATE_CHARGE_TIME seconds in total); the spawner
##             multiplies its batches meanwhile. Full -> READY.
##   READY     interact inside the zone -> CLOSED: every enemy inside the zone
##             at that moment is captured (hp + speed) and `closed` fires with
##             them, so the stage director can carry them to the next stage.
##   CLOSED    terminal for this stage.
##
## Visuals come from the generated `assets/props/gate.tscn` (Frame / Portal /
## Door / Ring) and `assets/props/beam.tscn` (a light beam tinted per state).

signal state_changed(state: int)
signal closed(carried: Array)

enum State { IDLE, CHARGING, READY, CLOSED }

const GATE_SCENE := "res://assets/props/gate.tscn"
const BEAM_SCENE := "res://assets/props/beam.tscn"
const STATE_COLORS := {
	State.IDLE: Color("#6ad0ff"),
	State.CHARGING: Color("#ffb040"),
	State.READY: Color("#60ff90"),
	State.CLOSED: Color("#8a80a0"),
}

var game: Node = null
var state: int = State.IDLE
## 0..1 charge progress.
var charge: float = 0.0
var radius: float = Tuning.GATE_RADIUS

var _visual: Node3D
var _beam_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("gate")
	var scene: PackedScene = load(GATE_SCENE)
	if scene:
		_visual = scene.instantiate()
		add_child(_visual)
		_ring_mat = _own_material(_visual.get_node_or_null("Ring"))
	var beam_scene: PackedScene = load(BEAM_SCENE)
	if beam_scene:
		var beam := beam_scene.instantiate()
		add_child(beam)
		_beam_mat = _own_material(beam.get_node_or_null("Mesh"))
	_apply_visuals()


## Give this instance its own copy of a node's material so tinting it doesn't
## touch the shared resource. Null if the node/material isn't a StandardMaterial3D
## (e.g. real art) — tinting is then simply skipped.
func _own_material(node: Node) -> StandardMaterial3D:
	var mi := node as MeshInstance3D
	if mi == null:
		return null
	var m := mi.get_active_material(0) as StandardMaterial3D
	if m == null:
		return null
	m = m.duplicate()
	mi.material_override = m
	return m


func _physics_process(delta: float) -> void:
	advance(delta)


## Progress the charge by `delta` seconds (only counts with the player inside).
func advance(delta: float) -> void:
	if state != State.CHARGING or not player_inside():
		return
	charge = minf(1.0, charge + delta / Tuning.GATE_CHARGE_TIME)
	if charge >= 1.0:
		_set_state(State.READY)


func player_inside() -> bool:
	var p: Node3D = game.get_player() if game else null
	return p != null and is_instance_valid(p) and contains(p.global_position)


## Is world point `p` inside the gate zone (XZ distance)?
func contains(p: Vector3) -> bool:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() <= radius


func is_charging() -> bool:
	return state == State.CHARGING


## The interact button. Returns true if it did something.
func interact() -> bool:
	if not player_inside():
		return false
	match state:
		State.IDLE:
			_set_state(State.CHARGING)
			return true
		State.READY:
			_close()
			return true
	return false


func _close() -> void:
	var carried: Array = []
	for e in get_tree().get_nodes_in_group("enemy"):
		var enemy := e as Enemy
		if enemy == null or enemy.is_queued_for_deletion() or enemy.hp <= 0.0:
			continue
		if contains(enemy.global_position):
			carried.append({"hp": enemy.hp, "speed": enemy.speed})
	_set_state(State.CLOSED)
	_slam_door()
	closed.emit(carried)


## The door drops shut with a bounce. Runs while the sim is paused (the stage
## director pauses it as soon as `closed` fires).
func _slam_door() -> void:
	var door := _visual.get_node_or_null("Door") as Node3D if _visual else null
	if door == null:
		return
	door.scale = Vector3(1.0, 0.05, 1.0)
	create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(
		door, "scale", Vector3.ONE, Tuning.GATE_DOOR_TIME * 0.6) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _set_state(s: int) -> void:
	if s == state:
		return
	state = s
	_apply_visuals()
	state_changed.emit(state)


func _apply_visuals() -> void:
	var c: Color = STATE_COLORS[state]
	if _beam_mat:
		_beam_mat.albedo_color = Color(c, _beam_mat.albedo_color.a)
		_beam_mat.emission = c
	if _ring_mat:
		_ring_mat.albedo_color = Color(c, _ring_mat.albedo_color.a)
	if _visual:
		var portal := _visual.get_node_or_null("Portal") as Node3D
		if portal:
			portal.visible = state == State.READY
		var door := _visual.get_node_or_null("Door") as Node3D
		if door:
			door.visible = state == State.CLOSED
