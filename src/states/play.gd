extends Node
## Arena gameplay — the core loop and the hub every entity talks to.
##
## Owns the 3D world (arena + player + enemies + projectiles + gems + fx), a
## 3/4 top-down follow camera, the HUD, the enemy spawner with its difficulty
## ramp, and the level-up / pause / death flow. Entities call back into this
## node (`spawn_projectile`, `spawn_gem`, `register_kill`, ...) rather than
## reaching across the scene.

const CAMERA_OFFSET := Vector3(0, 220, 155)  # ~54.8° pitch, behind the player
const CAMERA_ROT_SPEED := 2.2  # radians/sec when rotating the camera (Q/E, right stick)

## Current camera yaw around the player (radians). Movement is made relative to
## this, so pushing "up" always heads away from the camera.
var _camera_yaw: float = 0.0

var _world: Node3D
var _terrain: TerrainData
var _flow: FlowField
var _flow_t: float = 0.0
var _crowd: Crowd = Crowd.new()
var _camera: Camera3D
var _player: Player
var _enemies_root: Node3D
var _projectiles_root: Node3D
var _gems_root: Node3D
var _fx_root: Node3D
var _hud: HUD

# Retro low-res pipeline
var _retro_layer: CanvasLayer
var _subviewport: SubViewport
var _texrect: TextureRect

# Run state
var _time: float = 0.0
var _kills: int = 0
var _spawn_t: float = 0.0
var _pending_levelups: int = 0
var _overlay_open: bool = false
var _dead: bool = false


func _ready() -> void:
	# HUD first, so the player's initial hp/xp signals have a live target.
	_hud = HUD.new()
	add_child(_hud)
	_hud.set_kills(0)
	_hud.set_time(0.0)

	_build_world()
	_apply_render_mode()

	# Spawn the player in the map's start cell (always free).
	var start := _terrain.cell_center(_terrain.start_cell) if _terrain else Vector2.ZERO
	_player.global_position = Vector3(start.x, terrain_height(start.x, start.y), start.y)

	_flow = FlowField.new(_terrain) if _terrain else null
	_refresh_flow(true)

	# Now that the world is in the tree, seat the camera on the player.
	_camera.global_position = _player.global_position + _camera_offset()
	_camera.look_at(_player.global_position, Vector3.UP)

	_spawn_t = Tuning.spawn_interval(0.0)


func _build_world() -> void:
	_world = Node3D.new()
	_world.name = "World"

	var arena_scene: PackedScene = load("res://assets/env/arena.tscn")
	if arena_scene:
		_world.add_child(arena_scene.instantiate())

	# Pick a terrain variant for this run and lay it under the environment.
	var idx := Maps.random_index()
	_terrain = load(Maps.data_path(idx))
	var terrain_scene: PackedScene = load(Maps.scene_path(idx))
	if terrain_scene:
		_world.add_child(terrain_scene.instantiate())

	_enemies_root = Node3D.new()
	_enemies_root.name = "Enemies"
	_world.add_child(_enemies_root)
	_projectiles_root = Node3D.new()
	_projectiles_root.name = "Projectiles"
	_world.add_child(_projectiles_root)
	_gems_root = Node3D.new()
	_gems_root.name = "Gems"
	_world.add_child(_gems_root)
	_fx_root = Node3D.new()
	_fx_root.name = "FX"
	_world.add_child(_fx_root)

	_player = Player.new()
	_player.name = "Player"
	_player.game = self
	_player.setup(RunState.selected_character)
	_world.add_child(_player)
	_player.hp_changed.connect(func(hp, mx): _hud.set_hp(hp, mx))
	_player.xp_changed.connect(func(xp, tl, lv): _hud.set_xp(xp, tl, lv))
	_player.leveled_up.connect(_on_leveled_up)
	_player.died.connect(_on_player_died)

	_camera = Camera3D.new()
	_camera.fov = 50.0
	_world.add_child(_camera)
	# Camera placement/look_at happens in _ready once _world is in the tree.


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


## Toggle the retro filter live (bound to a key in _unhandled_input).
func _toggle_retro() -> void:
	GameConfig.toggle_retro_lowres()
	_apply_render_mode()


# ---------------------------------------------------------------------------
# Main loop
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _dead:
		return
	_time += delta
	_hud.set_time(_time)
	_update_camera_rotation(delta)
	_follow_camera(delta)
	_update_spawner(delta)
	_flow_t -= delta
	if _flow_t <= 0.0:
		_refresh_flow(false)


## Re-flood the flow field if the player moved to another cell (or `force`).
## Polled every Tuning.FLOW_REFRESH seconds, so it rebuilds at most 4x/sec.
func _refresh_flow(force: bool) -> void:
	_flow_t = Tuning.FLOW_REFRESH
	if _flow == null or _player == null:
		return
	var c := _terrain.cell_at(_player.global_position.x, _player.global_position.z)
	if force or c != _flow.target:
		_flow.rebuild(c)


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


func _update_spawner(delta: float) -> void:
	_spawn_t -= delta
	if _spawn_t > 0.0:
		return
	_spawn_t = Tuning.spawn_interval(_time)
	var count := Tuning.batch_size(_time)
	for i in count:
		if _enemies_root.get_child_count() >= Tuning.MAX_ENEMIES:
			break
		_spawn_enemy()


func _spawn_enemy() -> void:
	# Random point on the spawn ring, re-rolled if it lands on a boulder.
	var pos := Vector3.ZERO
	var placed := false
	var lim := Tuning.ARENA_HALF_SIZE - 20.0
	for _try in Tuning.SPAWN_PLACEMENT_TRIES:
		var angle := randf() * TAU
		var dist := randf_range(Tuning.SPAWN_RING_MIN, Tuning.SPAWN_RING_MAX)
		pos = _player.global_position + Vector3(cos(angle) * dist, 0, sin(angle) * dist)
		pos.x = clampf(pos.x, -lim, lim)
		pos.z = clampf(pos.z, -lim, lim)
		if _terrain == null or not _terrain.circle_blocked(Vector2(pos.x, pos.z), Tuning.ENEMY_RADIUS):
			placed = true
			break
	if not placed:
		return

	var enemy := Enemy.new()
	enemy.game = self
	enemy.hp = Tuning.enemy_hp(_time)
	enemy.speed = Tuning.enemy_speed(_time)
	_enemies_root.add_child(enemy)
	pos.y = terrain_height(pos.x, pos.z)
	enemy.global_position = pos


# ---------------------------------------------------------------------------
# Entity callbacks (the "game" API entities use)
# ---------------------------------------------------------------------------

func get_player() -> Player:
	return _player


## Surface height at world (x, z) for the active terrain. Entities snap their Y
## to this so they ride the hills and valleys. Returns 0 if there's no terrain.
func terrain_height(x: float, z: float) -> float:
	return _terrain.height_at(x, z) if _terrain else 0.0


## Which way an enemy at `from` should walk to reach the player at `to`
## (`dist` = their XZ distance). Close with clear line of sight: straight at
## the player. Otherwise: the flow field's next step around the boulders.
func steer_direction(from: Vector3, to: Vector3, dist: float) -> Vector3:
	var straight := Vector3(to.x - from.x, 0.0, to.z - from.z)
	straight = straight / dist if dist > 0.001 else Vector3.ZERO
	if _flow == null:
		return straight
	var a := Vector2(from.x, from.z)
	if dist < Tuning.FLOW_DIRECT_RANGE and _terrain.segment_clear(a, Vector2(to.x, to.z)):
		return straight
	var f := _flow.direction_at(a)
	return straight if f == Vector2.ZERO else Vector3(f.x, 0.0, f.y)


## Separation push for `enemy` (see Crowd).
func separation(enemy: Node3D) -> Vector3:
	_crowd.refresh(_enemies_root)
	return _crowd.push(enemy)


## Slide a circle of radius `r` from `from` toward `to` without entering a
## boulder cell (Y is carried through; callers re-snap it to the terrain).
func resolve_move(from: Vector3, to: Vector3, r: float) -> Vector3:
	if _terrain == null:
		return to
	var p := _terrain.resolve_move(Vector2(from.x, from.z), Vector2(to.x, to.z), r)
	return Vector3(p.x, to.y, p.y)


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


func spawn_gem(at: Vector3) -> void:
	var gem := Gem.new()
	gem.game = self
	gem.value = Tuning.GEM_VALUE
	_gems_root.add_child(gem)
	gem.global_position = at


func spawn_fx(node: Node3D) -> void:
	_fx_root.add_child(node)


func register_kill() -> void:
	_kills += 1
	_hud.set_kills(_kills)


func on_player_hurt() -> void:
	if _hud:
		_hud.flash_hurt()


# ---------------------------------------------------------------------------
# Level-up flow
# ---------------------------------------------------------------------------

func _on_leveled_up(pending: int) -> void:
	_pending_levelups += pending
	if not _overlay_open:
		_show_next_levelup()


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
	if _dead or _overlay_open:
		return
	if event.is_action_pressed("pause"):
		_open_pause()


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
	RunState.record_result(_time, _player.level, _kills)
	# Brief beat before the game-over screen.
	await get_tree().create_timer(0.8).timeout
	SceneManager.change_to(SceneManager.GAME_OVER)
