extends Node
## Arena gameplay — the core loop and the hub every entity talks to.
##
## Owns the 3D world (arena + player + enemies + projectiles + gems + fx), a
## 3/4 top-down follow camera, the HUD, and the level-up / pause / death flow.
## Two child systems do the heavy lifting:
##   StageDirector — the current stage's terrain, flow field and gate, and the
##                   transition to the next stage when the door closes.
##   Spawner       — the enemy spawner and its difficulty ramp.
## Entities call back into this node (`spawn_projectile`, `spawn_gem`,
## `register_kill`, `steer_direction`, ...) rather than reaching across the
## scene; this node forwards to the systems.

const CAMERA_OFFSET := Vector3(0, 220, 155)  # ~54.8° pitch, behind the player
const CAMERA_ROT_SPEED := 2.2  # radians/sec when rotating the camera (Q/E, right stick)

## Current camera yaw around the player (radians). Movement is made relative to
## this, so pushing "up" always heads away from the camera.
var _camera_yaw: float = 0.0

var director: StageDirector
var spawner: Spawner
## First-run hints; null once the tutorial is done (see SaveState).
var tutorial: Tutorial
## Drifting pollen/leaves around the player (decoration).
var ambient: AmbientLife

var _world: Node3D
var _crowd: Crowd = Crowd.new()
var _camera: Camera3D
var _player: Player
var _enemies_root: Node3D
var _projectiles_root: Node3D
var _enemy_shots_root: Node3D
var _gems_root: Node3D
var _fx_root: Node3D
var _numbers_root: Node3D
var _hud: HUD
var _debug: DebugOverlay

# Retro low-res pipeline
var _retro_layer: CanvasLayer
var _subviewport: SubViewport
var _texrect: TextureRect

# Run state
var _kills: int = 0
var _pending_levelups: int = 0
var _overlay_open: bool = false
var _dead: bool = false

# Game feel
var _trauma: float = 0.0       # screen shake, 0..1 (see shake())
var _warp_gen: int = 0         # bumps on every time_warp; stale timers ignore
var _levelup_beat: bool = false


func _ready() -> void:
	RunState.begin_run()

	# HUD first, so the player's initial hp/xp signals have a live target.
	_hud = HUD.new()
	add_child(_hud)
	_hud.set_kills(0)
	_hud.set_time(0.0)

	_build_world()
	_apply_render_mode()
	GameConfig.changed.connect(_on_config_changed)

	# The world is in the tree now: load the first stage (puts the player on
	# its start cell), then start spawning and seat the camera.
	director.load_stage(Maps.random_for_stage(RunState.stage))
	spawner = Spawner.new()
	spawner.name = "Spawner"
	spawner.game = self
	spawner.enemies_root = _enemies_root
	add_child(spawner)
	director.spawner = spawner
	snap_camera()

	if not SaveState.tutorial_done:
		tutorial = Tutorial.new()
		tutorial.name = "Tutorial"
		tutorial.game = self
		tutorial.hud = _hud
		add_child(tutorial)

	# Auto-pause when the controller drops out (focus loss: _notification).
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _build_world() -> void:
	_world = Node3D.new()
	_world.name = "World"

	var arena_scene: PackedScene = load("res://assets/env/arena.tscn")
	if arena_scene:
		_world.add_child(arena_scene.instantiate())

	_enemies_root = Node3D.new()
	_enemies_root.name = "Enemies"
	_world.add_child(_enemies_root)
	_projectiles_root = Node3D.new()
	_projectiles_root.name = "Projectiles"
	_world.add_child(_projectiles_root)
	_enemy_shots_root = Node3D.new()
	_enemy_shots_root.name = "EnemyShots"
	_world.add_child(_enemy_shots_root)
	_gems_root = Node3D.new()
	_gems_root.name = "Gems"
	_world.add_child(_gems_root)
	_fx_root = Node3D.new()
	_fx_root.name = "FX"
	_world.add_child(_fx_root)
	_numbers_root = Node3D.new()
	_numbers_root.name = "DamageNumbers"
	_world.add_child(_numbers_root)

	_player = Player.new()
	_player.name = "Player"
	_player.game = self
	_player.setup(RunState.selected_character)
	_world.add_child(_player)
	_player.hp_changed.connect(func(hp, mx): _hud.set_hp(hp, mx))
	_player.xp_changed.connect(func(xp, tl, lv): _hud.set_xp(xp, tl, lv))
	_player.leveled_up.connect(_on_leveled_up)
	_player.died.connect(_on_player_died)

	ambient = AmbientLife.new()
	ambient.name = "AmbientLife"
	ambient.target = _player
	_world.add_child(ambient)

	_camera = Camera3D.new()
	_camera.fov = 50.0
	_world.add_child(_camera)
	# Camera placement/look_at happens once _world is in the tree.

	# The stage director lays the terrain + gate into the world per stage.
	director = StageDirector.new()
	director.name = "StageDirector"
	director.game = self
	director.world = _world
	director.hud = _hud
	add_child(director)


## Put the camera straight on the player (no lerp) — at start and after a
## stage swap teleports them.
func snap_camera() -> void:
	_camera.global_position = _player.global_position + _camera_offset()
	_camera.look_at(_player.global_position, Vector3.UP)


# ---------------------------------------------------------------------------
# Render pipeline (optional retro low-res SubViewport)
# ---------------------------------------------------------------------------

func _apply_render_mode() -> void:
	if GameConfig.retro_lowres:
		_enable_retro()
	else:
		_disable_retro()


func _enable_retro() -> void:
	if _subviewport == null:
		_subviewport = SubViewport.new()
		_subviewport.size = GameConfig.RETRO_RESOLUTION
		_subviewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_subviewport.msaa_3d = Viewport.MSAA_DISABLED
		add_child(_subviewport)

		_retro_layer = CanvasLayer.new()
		_retro_layer.layer = 0
		add_child(_retro_layer)
		_texrect = TextureRect.new()
		_texrect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_texrect.anchor_right = 1.0
		_texrect.anchor_bottom = 1.0
		_texrect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_texrect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_texrect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_retro_layer.add_child(_texrect)

	_reparent_world(_subviewport)
	_texrect.texture = _subviewport.get_texture()
	_retro_layer.visible = true


func _disable_retro() -> void:
	_reparent_world(self)
	if _retro_layer:
		_retro_layer.visible = false


## Move the world under `new_parent`, handling the initial (no parent) case.
func _reparent_world(new_parent: Node) -> void:
	if _world.get_parent() == new_parent:
		return
	if _world.get_parent() == null:
		new_parent.add_child(_world)
	else:
		_world.reparent(new_parent)


## Toggle the retro filter live (bound to a key in _unhandled_input). The
## render mode follows through `_on_config_changed`, like a Settings change.
func _toggle_retro() -> void:
	GameConfig.toggle_retro_lowres()


func _on_config_changed(setting: String) -> void:
	if setting == "retro":
		_apply_render_mode()


# ---------------------------------------------------------------------------
# Main loop
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _dead:
		return
	RunState.run_time += delta
	_hud.set_time(RunState.run_time)
	_update_camera_rotation(delta)
	_follow_camera(delta)
	_apply_shake(delta)


## The camera offset for the current yaw (orbits the player horizontally).
func _camera_offset() -> Vector3:
	return CAMERA_OFFSET.rotated(Vector3.UP, _camera_yaw)


## Yaw the camera in response to Q/E or the right stick (held, not per-press).
func _update_camera_rotation(delta: float) -> void:
	var turn := Input.get_axis("camera_left", "camera_right")
	if turn != 0.0:
		_camera_yaw = wrapf(_camera_yaw + turn * CAMERA_ROT_SPEED * delta, -PI, PI)


## Movement direction is made relative to the camera yaw, so screen-forward
## always heads away from the camera regardless of rotation.
func get_camera_yaw() -> float:
	return _camera_yaw


func _follow_camera(delta: float) -> void:
	if _camera == null or _player == null or not is_instance_valid(_player):
		return
	var target := _player.global_position + _camera_offset()
	_camera.global_position = _camera.global_position.lerp(target, clampf(delta * 5.0, 0.0, 1.0))
	_camera.look_at(_player.global_position, Vector3.UP)


# ---------------------------------------------------------------------------
# Entity callbacks (the "game" API entities use)
# ---------------------------------------------------------------------------

func get_player() -> Player:
	return _player


func get_terrain() -> TerrainData:
	return director.terrain if director else null


func get_gate() -> Gate:
	return director.gate if director else null


## Seconds into the run (all stages); the clock every Tuning difficulty curve
## reads. Lives in RunState so a stage swap can never reset it.
func get_run_time() -> float:
	return RunState.run_time


## Surface height at world (x, z) for the active terrain. Entities snap their Y
## to this so they ride the hills and valleys. Returns 0 if there's no terrain.
func terrain_height(x: float, z: float) -> float:
	var t := get_terrain()
	return t.height_at(x, z) if t else 0.0


## Which way an enemy at `from` should walk to reach the player at `to`
## (`dist` = their XZ distance). Close with clear line of sight: straight at
## the player. Otherwise: the flow field's next step around the boulders.
func steer_direction(from: Vector3, to: Vector3, dist: float) -> Vector3:
	var straight := Vector3(to.x - from.x, 0.0, to.z - from.z)
	straight = straight / dist if dist > 0.001 else Vector3.ZERO
	var flow := director.flow if director else null
	if flow == null:
		return straight
	var a := Vector2(from.x, from.z)
	if dist < Tuning.FLOW_DIRECT_RANGE and flow.terrain.segment_clear(a, Vector2(to.x, to.z)):
		return straight
	var f := flow.direction_at(a)
	return straight if f == Vector2.ZERO else Vector3(f.x, 0.0, f.y)


## Is world point (x, z) on a boulder cell of the current stage?
func is_blocked_at(x: float, z: float) -> bool:
	var t := get_terrain()
	return t != null and t.is_blocked_at(x, z)


## Can a shot fly straight from `a` to `b` (XZ) without hitting a boulder?
func has_line_of_sight(a: Vector3, b: Vector3) -> bool:
	var t := get_terrain()
	return t == null or t.segment_clear(Vector2(a.x, a.z), Vector2(b.x, b.z))


## Separation push for `enemy` (see Crowd).
func separation(enemy: Node3D) -> Vector3:
	_crowd.refresh(_enemies_root)
	return _crowd.push(enemy)


## Slide a circle of radius `r` from `from` toward `to` without entering a
## boulder cell (Y is carried through; callers re-snap it to the terrain).
func resolve_move(from: Vector3, to: Vector3, r: float) -> Vector3:
	var t := get_terrain()
	if t == null:
		return to
	var p := t.resolve_move(Vector2(from.x, from.z), Vector2(to.x, to.z), r)
	return Vector3(p.x, to.y, p.y)


## Drop everything that belongs to the stage being left: enemies (followers
## are re-spawned by the director), gems, projectiles, fx.
func clear_stage_entities() -> void:
	for root in [_enemies_root, _gems_root, _projectiles_root, _enemy_shots_root, _fx_root,
			_numbers_root]:
		for c in root.get_children():
			root.remove_child(c)
			c.queue_free()


## Dev overlay (F3 / gamepad Back), debug builds only.
func toggle_debug() -> void:
	if not OS.is_debug_build():
		return
	if _debug:
		_debug.queue_free()
		_debug = null
		return
	_debug = DebugOverlay.new()
	_debug.game = self
	add_child(_debug)


## Live counters for the debug overlay.
func debug_stats() -> Dictionary:
	var flow := director.flow if director else null
	return {
		"enemies": _enemies_root.get_child_count(),
		"projectiles": _projectiles_root.get_child_count() + _enemy_shots_root.get_child_count(),
		"gems": _gems_root.get_child_count(),
		"flow": flow.rebuilds if flow else 0,
		"variant": director.variant if director else -1,
	}


## The door just closed: freeze the sim (and any slow motion) for the
## stage-exit sequence. The director unpauses once the next stage is loaded.
func begin_stage_exit() -> void:
	_warp_gen += 1
	Engine.time_scale = 1.0
	get_tree().paused = true


## Pull every gem left on the floor into the player (a short flight that plays
## over the paused sim) and return their total XP — granted on arrival in the
## next stage, so nothing is lost at the door.
func vacuum_gems() -> int:
	var total := 0
	var to := _player.global_position + Vector3(0, 10, 0)
	for g in _gems_root.get_children():
		var gem := g as Gem
		if gem == null or gem.is_queued_for_deletion():
			continue
		total += gem.value
		gem.set_physics_process(false)
		var tw := gem.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(gem, "global_position", to, Tuning.GATE_DOOR_TIME * 0.6) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(gem.queue_free)
	return total


func spawn_projectile(from: Vector3, dir: Vector3, stats: Dictionary) -> void:
	var proj := Projectile.new()
	proj.game = self
	proj.direction = dir
	proj.speed = stats.get("speed", Tuning.PLAYER_PROJECTILE_SPEED)
	proj.damage = stats.get("damage", Tuning.PLAYER_DAMAGE)
	proj.knockback = stats.get("knockback", Tuning.PROJECTILE_KNOCKBACK)
	proj.pierce = stats.get("pierce", 0)
	_projectiles_root.add_child(proj)
	proj.global_position = from


func spawn_gem(at: Vector3, value: int = Tuning.GEM_VALUE) -> void:
	var gem := Gem.new()
	gem.game = self
	gem.value = value
	_gems_root.add_child(gem)
	gem.global_position = at
	gem.pop()


## An enemy's shot (spitter) flying from `from` along `dir`.
func spawn_enemy_shot(from: Vector3, dir: Vector3) -> EnemyShot:
	var shot := EnemyShot.new()
	shot.game = self
	shot.direction = dir
	_enemy_shots_root.add_child(shot)
	shot.global_position = from
	return shot


## One enemy of type `id` at `pos`, on the current time ramp (splitlings).
func spawn_enemy_type(id: String, pos: Vector3) -> Enemy:
	return spawner.spawn_type(Enemies.by_id(id), pos) if spawner else null


func spawn_fx(node: Node3D) -> void:
	_fx_root.add_child(node)


## A floating number at `at` (skipped past Tuning.DAMAGE_NUMBER_MAX alive).
func spawn_damage_number(at: Vector3, amount: float, heavy: bool = false) -> void:
	if _numbers_root.get_child_count() >= Tuning.DAMAGE_NUMBER_MAX:
		return
	var n := DamageNumber.new()
	n.setup(amount, heavy)
	_numbers_root.add_child(n)
	n.global_position = at


## `heavy`: a tougher enemy (gate follower, later elites) — earns a hit-stop
## and a little shake.
func register_kill(heavy: bool = false) -> void:
	_kills += 1
	_hud.set_kills(_kills)
	if heavy:
		hit_stop(Tuning.HITSTOP_HEAVY_KILL)
		shake(Tuning.SHAKE_HEAVY_KILL)


func get_kills() -> int:
	return _kills


func on_player_hurt() -> void:
	if _hud:
		_hud.flash_hurt()
	hit_stop(Tuning.HITSTOP_HURT)
	shake(Tuning.SHAKE_HURT)


# ---------------------------------------------------------------------------
# Game feel: hit-stop / slow motion and screen shake
# ---------------------------------------------------------------------------

## Run the game at `scale` for `real_seconds` of wall-clock time, then back to
## normal. A newer warp replaces an older one.
func time_warp(scale: float, real_seconds: float) -> void:
	_warp_gen += 1
	Engine.time_scale = scale
	get_tree().create_timer(real_seconds, true, false, true).timeout.connect(
		_end_warp.bind(_warp_gen))


func _end_warp(gen: int) -> void:
	if gen == _warp_gen:
		Engine.time_scale = 1.0


## A short freeze-frame (doesn't override a stronger warp in progress).
func hit_stop(real_seconds: float) -> void:
	if Engine.time_scale < 1.0 or get_tree().paused:
		return
	time_warp(Tuning.HITSTOP_TIME_SCALE, real_seconds)


## Add screen-shake trauma (0..1). Off when GameConfig.screen_shake is false.
func shake(amount: float) -> void:
	if GameConfig.screen_shake:
		_trauma = minf(1.0, _trauma + amount)


func get_trauma() -> float:
	return _trauma


func _apply_shake(delta: float) -> void:
	if _camera == null:
		return
	_trauma = maxf(0.0, _trauma - Tuning.SHAKE_DECAY * delta)
	var o := Tuning.SHAKE_MAX_OFFSET * _trauma * _trauma
	_camera.h_offset = randf_range(-o, o)
	_camera.v_offset = randf_range(-o, o)


func _exit_tree() -> void:
	# Never leave the engine in slow motion behind us (scene change, test end).
	_warp_gen += 1
	Engine.time_scale = 1.0


# ---------------------------------------------------------------------------
# Level-up flow
# ---------------------------------------------------------------------------

func _on_leveled_up(pending: int) -> void:
	_pending_levelups += pending
	if _overlay_open or _levelup_beat:
		return
	# The beat: the level pops (HUD punch + ring) in slow motion, then the
	# upgrade overlay opens.
	_levelup_beat = true
	_hud.punch_level()
	spawn_fx(FX.ring(_player.global_position + Vector3(0, 2, 0), UI.ACCENT, 90.0, 0.5))
	time_warp(Tuning.LEVELUP_SLOWMO, Tuning.LEVELUP_BEAT_TIME)
	get_tree().create_timer(Tuning.LEVELUP_BEAT_TIME, true, false, true).timeout.connect(
		_end_levelup_beat)


func _end_levelup_beat() -> void:
	_levelup_beat = false
	if not _dead and not _overlay_open:
		_show_next_levelup()


## True while a level-up is pending or its overlay is up (tests, transitions).
func is_leveling_up() -> bool:
	return _levelup_beat or _overlay_open


func _show_next_levelup() -> void:
	if _pending_levelups <= 0:
		_overlay_open = false
		get_tree().paused = false
		return
	_overlay_open = true
	get_tree().paused = true
	var overlay := LevelUpOverlay.new()
	overlay.setup(Upgrades.random_choices(3))
	overlay.chosen.connect(_on_upgrade_chosen)
	add_child(overlay)


func _on_upgrade_chosen(upgrade) -> void:
	upgrade.apply(_player)
	# Refresh HUD in case max HP / heal changed.
	_hud.set_hp(_player.hp, _player.max_hp)
	_pending_levelups -= 1
	call_deferred("_show_next_levelup")


# ---------------------------------------------------------------------------
# Pause + death
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		GameConfig.toggle_fullscreen()
		return
	if event.is_action_pressed("toggle_retro"):
		_toggle_retro()
		return
	if event.is_action_pressed("toggle_debug"):
		toggle_debug()
		return
	if _dead or _overlay_open or _levelup_beat:
		return
	if event.is_action_pressed("pause"):
		_open_pause()
	elif event.is_action_pressed("interact"):
		if director.interact():
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		auto_pause()


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if not connected:
		auto_pause()


## Open the pause menu unless something already holds the game (an overlay,
## the level-up beat, the stage exit, or death). Returns true if it paused.
func auto_pause() -> bool:
	if _dead or _overlay_open or _levelup_beat or get_tree().paused:
		return false
	_open_pause()
	return true


func _open_pause() -> void:
	_overlay_open = true
	get_tree().paused = true
	var pause := PauseMenu.new()
	pause.resumed.connect(func():
		_overlay_open = false
		get_tree().paused = false)
	add_child(pause)


func _on_player_died() -> void:
	if _dead:
		return
	_dead = true
	RunState.record_result(RunState.run_time, _player.level, _kills, RunState.stage)
	# Brief beat before the game-over screen.
	await get_tree().create_timer(0.8).timeout
	SceneManager.change_to(SceneManager.GAME_OVER)
