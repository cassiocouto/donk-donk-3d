extends Node
class_name StageDirector
## Owns the current stage: its terrain (data + scene), the horde's flow field,
## and the gate. Loads a stage, keeps the flow field pointed at the player,
## feeds the HUD the gate's status, and runs the stage transition when the door
## closes. The play scene stays the hub entities talk to and delegates here.
##
## Stage transition (door closed): the sim pauses, the door slams, the gems
## left on the floor fly into the player, and a stage-clear summary opens. On
## continue: bump `RunState.stage`, stash the captured enemies in
## `RunState.carried_enemies`, clear the old stage's entities, load a DIFFERENT
## map variant from the stage's
## density tier (denser boulders every stage) tinted with its palette, put the
## player on
## its start cell, and re-spawn the followers around them. The Player node
## itself is kept, so level, upgrades and HP carry over untouched; the run
## clock (`RunState.run_time`) keeps running, so difficulty never resets.

signal stage_started(stage: int)

var game: Node = null
var world: Node3D
var hud: HUD
var spawner: Spawner

var terrain: TerrainData
var variant: int = -1
var flow: FlowField
var gate: Gate

## The stage-clear summary while it's open (between door close and next stage).
var summary: StageSummary

var _terrain_node: Node3D
var _flow_t: float = 0.0
var _transitioning: bool = false
var _stage_start_time: float = 0.0
var _stage_start_kills: int = 0


## Load map variant `idx` as the current stage (replacing any previous one).
func load_stage(idx: int) -> void:
	_unload()
	variant = idx
	terrain = load(Maps.data_path(idx))
	var scene: PackedScene = load(Maps.scene_path(idx))
	if scene:
		_terrain_node = scene.instantiate()
		world.add_child(_terrain_node)
		_apply_tint(Tuning.stage_tint(RunState.stage))
	flow = FlowField.new(terrain)

	gate = Gate.new()
	gate.name = "Gate"
	gate.game = game
	world.add_child(gate)
	var gp := terrain.cell_center(terrain.gate_cell)
	gate.global_position = Vector3(gp.x, terrain.height_at(gp.x, gp.y), gp.y)
	gate.closed.connect(_on_gate_closed)

	var player: Node3D = game.get_player()
	var sp := start_position()
	player.global_position = sp
	refresh_flow(true)
	_stage_start_time = RunState.run_time
	_stage_start_kills = game.get_kills() if game.has_method("get_kills") else 0
	if hud:
		hud.set_stage(RunState.stage)
	stage_started.emit(RunState.stage)


## Tint the ground fully and the scattered models (rocks, trees, grass) part
## way, so each stage reads differently. Materials are duplicated so the saved
## terrain resources stay untouched.
func _apply_tint(tint: Color) -> void:
	var ground := _terrain_node.get_node_or_null("Mesh") as MeshInstance3D
	if ground and ground.material_override is ShaderMaterial:
		var m := ground.material_override.duplicate() as ShaderMaterial
		m.set_shader_parameter("tint", tint)
		ground.material_override = m
	elif ground and ground.material_override is StandardMaterial3D:
		var m := ground.material_override.duplicate() as StandardMaterial3D
		m.albedo_color = tint
		ground.material_override = m
	if tint.is_equal_approx(Color.WHITE):
		return
	var soft := Color.WHITE.lerp(tint, Tuning.STAGE_TINT_PROPS)
	for f in _terrain_node.find_children("*", "ScatterField", true, false):
		(f as ScatterField).apply_tint(soft)


func _unload() -> void:
	if _terrain_node:
		world.remove_child(_terrain_node)
		_terrain_node.queue_free()
		_terrain_node = null
	if gate:
		world.remove_child(gate)
		gate.queue_free()
		gate = null


## World position of the current stage's start cell (on the surface).
func start_position() -> Vector3:
	var s := terrain.cell_center(terrain.start_cell)
	return Vector3(s.x, terrain.height_at(s.x, s.y), s.y)


func _process(delta: float) -> void:
	_flow_t -= delta
	if _flow_t <= 0.0:
		refresh_flow(false)
	_update_hud()


## Re-flood the flow field if the player moved to another cell (or `force`).
## Polled every Tuning.FLOW_REFRESH seconds, so it rebuilds at most 4x/sec.
func refresh_flow(force: bool) -> void:
	_flow_t = Tuning.FLOW_REFRESH
	var player: Node3D = game.get_player() if game else null
	if flow == null or player == null:
		return
	var c := terrain.cell_at(player.global_position.x, player.global_position.z)
	if force or c != flow.target:
		flow.rebuild(c)


## The interact button (gamepad A / F): forwarded to the gate.
func interact() -> bool:
	return gate != null and not _transitioning and gate.interact()


func _on_gate_closed(carried: Array) -> void:
	_transitioning = true
	game.begin_stage_exit()
	var stats := {
		"stage": RunState.stage,
		"time": RunState.run_time - _stage_start_time,
		"kills": game.get_kills() - _stage_start_kills,
		"followers": carried.size(),
		"gems": game.vacuum_gems(),
	}
	if hud:
		hud.flash_white()
		hud.set_gate_status(gate.state, gate.charge, false)  # clear the prompt + bar
		hud.set_gate_pointer(false, 0.0)
	game.spawn_fx(FX.ring(gate.global_position + Vector3(0, 2, 0), Gate.STATE_COLORS[
		Gate.State.READY], Tuning.GATE_RADIUS * 1.6, Tuning.GATE_DOOR_TIME))
	get_tree().create_timer(Tuning.GATE_DOOR_TIME).timeout.connect(
		_open_summary.bind(carried, stats))


func _open_summary(carried: Array, stats: Dictionary) -> void:
	summary = StageSummary.new()
	summary.setup(stats)
	# Deferred: we'd be inside the summary's input callback, and the swap
	# frees nodes.
	summary.continued.connect(_advance_stage.bind(carried, stats["gems"]),
		CONNECT_DEFERRED)
	game.add_child(summary)


func _advance_stage(carried: Array, gem_xp: int = 0) -> void:
	summary = null
	RunState.stage += 1
	RunState.carried_enemies = carried
	game.clear_stage_entities()
	load_stage(Maps.random_for_stage(RunState.stage, variant))
	var followers := spawner.spawn_carried(RunState.carried_enemies, start_position())
	RunState.carried_enemies = []
	game.snap_camera()
	get_tree().paused = false
	if gem_xp > 0:
		game.get_player().gain_xp(gem_xp)
	for def in SaveState.note_stage_reached(RunState.stage):
		if hud:
			hud.show_toast(Locale.t("unlock.toast", {"name": Locale.t(def.name_key)}))
	if hud:
		hud.fade_in()
		hud.show_banner(Locale.t("stage.banner", {"n": RunState.stage}),
			Locale.t("stage.carried", {"n": followers.size()}) if followers.size() > 0 else "")
	_transitioning = false


func _update_hud() -> void:
	if hud == null or gate == null:
		return
	var player: Node3D = game.get_player()
	hud.set_gate_status(gate.state, gate.charge, gate.player_inside())
	# Off-screen pointer toward the gate, in screen space (the camera orbits by
	# yaw, so rotate the world offset into camera right/forward).
	var d := Vector2(gate.global_position.x - player.global_position.x,
		gate.global_position.z - player.global_position.z)
	if d.length() < Tuning.GATE_POINTER_HIDE_DIST:
		hud.set_gate_pointer(false, 0.0)
		return
	var yaw: float = game.get_camera_yaw()
	var right := Vector2(cos(yaw), -sin(yaw))
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	hud.set_gate_pointer(true, atan2(-d.dot(fwd), d.dot(right)))
