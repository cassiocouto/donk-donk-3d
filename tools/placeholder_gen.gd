extends RefCounted
class_name PlaceholderGen
## Procedural placeholder asset generator — the heart of the tooling.
##
## Builds and SAVES every placeholder asset the game needs, purely from code:
## low-poly animated character blockouts, an enemy blob, an XP gem, the arena
## environment with scattered props, 2D portrait busts, a pixel wordmark logo
## and an app icon. It reads the SAME `Roster` the game uses, so assets can
## never drift from the data.
##
## INVARIANT — the generator stays GPU-free. It uses only headless-safe APIs
## (mesh/resource assembly, AnimationPlayer transform tracks, Image drawing,
## ResourceSaver) and NEVER renders (no SubViewport captures, no
## `get_texture().get_image()`), so it runs in CI on a dummy renderer and needs
## no display. That is why portraits, the logo and the icon are *drawn* as 2D
## pixel art from the palette rather than rendered from the 3D models. Keep it
## that way: if you need a rendered thumbnail, do it in a separate dev tool, not
## here.
##
## Real art: paths listed in `tools/art_manifest.gd` get a thin wrapper around
## the vendored model instead of a placeholder (`_build_override`), with the
## same node names and an `anims` role map, so game code can't tell them apart.
##
## It runs both from the editor (via `tools/gen_placeholders.gd`) and
## one-command headless (via `tools/gen_headless.gd`). It is idempotent:
## re-running overwrites every output. Replace the files with real art later —
## just keep the paths.

const CHAR_DIR := "res://assets/characters/"
const ENEMY_DIR := "res://assets/enemies/"
const PROPS_DIR := "res://assets/props/"
const ENV_DIR := "res://assets/env/"
const UI_DIR := "res://assets/ui/"

# --- World scale (1 unit ~= 1 old pixel; matches the gameplay tuning) -------
const LEG_LEN := 12.0
const TORSO_H := 12.0
const TORSO_W := 14.0
const TORSO_D := 9.0
const HEAD_H := 9.0
const ARM_LEN := 12.0
const ARM_THICK := 4.0
const LEG_THICK := 5.0


static func generate_all() -> void:
	_ensure_dirs()
	print("[gen] generating character models + portraits...")
	for def in Roster.all():
		if not _build_override(def.model_path()):
			_build_character(def)
		if not ArtManifest.keeps(def.portrait_path()):
			_build_portrait(def)
	print("[gen] generating enemy, gem, props...")
	for d in Enemies.all():
		if not _build_override(d.model_path()):
			_build_enemy(d.model_path())
	_build_gem()
	_build_tree()
	_build_rock()
	_build_crystal()
	_build_boulder()
	_build_gate()
	_build_beam()
	print("[gen] generating arena environment...")
	_build_arena()
	print("[gen] generating UI (logo + icon)...")
	_build_logo()
	_build_icon()
	print("[gen] DONE. All placeholders regenerated.")


static func _ensure_dirs() -> void:
	for d in [CHAR_DIR, ENEMY_DIR, PROPS_DIR, ENV_DIR, UI_DIR]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))


# ---------------------------------------------------------------------------
# Small scene-building helpers
# ---------------------------------------------------------------------------

## Standard flat-ish material coloured from the palette.
static func _mat(
	color: Color, emission_energy: float = 0.0, emission_color: Color = Color.BLACK
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	m.metallic = 0.0
	m.metallic_specular = 0.15
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission_color if emission_color != Color.BLACK else color
		m.emission_energy_multiplier = emission_energy
	return m


static func _box(size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	return mi


## A flat translucent quad on the ground for a grounded contact-shadow look.
static func _contact_shadow(radius: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(radius * 2.0, radius * 2.0)
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0, 0, 0, 0.32)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.position.y = 0.06
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Add `child` under `parent` and set its owner to `scene_owner` so it survives
## PackedScene.pack().
static func _add(child: Node, parent: Node, scene_owner: Node) -> Node:
	parent.add_child(child)
	child.owner = scene_owner
	return child


static func _save_scene(root: Node, path: String) -> void:
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		push_error("[gen] pack failed for %s (%d)" % [path, err])
		return
	err = ResourceSaver.save(packed, path)
	if err != OK:
		push_error("[gen] save failed for %s (%d)" % [path, err])
	root.free()


# ---------------------------------------------------------------------------
# Real art (vendored models listed in ArtManifest.MODELS)
# ---------------------------------------------------------------------------

## Build the wrapper scene for `path` if the manifest maps it to a vendored
## model: Root (with the `anims` role map) > Model (the instanced model, fitted)
## + Shadow. Returns false when `path` has no real art (build the placeholder).
static func _build_override(path: String) -> bool:
	var spec := ArtManifest.model(path)
	if spec.is_empty():
		return false
	var src: PackedScene = load(spec.source)
	if src == null:
		push_error("[gen] real art missing for %s: %s" % [path, spec.source])
		return false
	var root := Node3D.new()
	root.name = path.get_file().get_basename().capitalize()
	var model: Node3D = src.instantiate()
	model.name = "Model"
	var box := ArtFit.aabb_of(model)
	model.transform = ArtFit.ground_transform(
		box, ArtFit.scale_for(box, "height", spec.height), deg_to_rad(spec.yaw_deg), false)
	_add(model, root, root)
	var shadow := _contact_shadow(spec.shadow)
	shadow.name = "Shadow"
	_add(shadow, root, root)
	root.set_meta("anims", spec.get("anims", {}))
	_save_scene(root, path)
	print("[gen]   real art: %s <- %s" % [path, spec.source])
	return true


# ---------------------------------------------------------------------------
# Animation helpers
# ---------------------------------------------------------------------------

static func _new_anim(length: float) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR
	return a


static func _pos_track(anim: Animation, path: String, times: Array, values: Array) -> void:
	var t := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(t, NodePath(path))
	for i in times.size():
		anim.position_track_insert_key(t, times[i], values[i])


static func _rotx_track(anim: Animation, path: String, times: Array, angles_deg: Array) -> void:
	var t := anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t, NodePath(path))
	for i in times.size():
		var q := Quaternion(Vector3(1, 0, 0), deg_to_rad(angles_deg[i]))
		anim.rotation_track_insert_key(t, times[i], q)


static func _roty_track(anim: Animation, path: String, times: Array, angles_deg: Array) -> void:
	var t := anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t, NodePath(path))
	for i in times.size():
		var q := Quaternion(Vector3(0, 1, 0), deg_to_rad(angles_deg[i]))
		anim.rotation_track_insert_key(t, times[i], q)


static func _scale_track(anim: Animation, path: String, times: Array, values: Array) -> void:
	var t := anim.add_track(Animation.TYPE_SCALE_3D)
	anim.track_set_path(t, NodePath(path))
	for i in times.size():
		anim.scale_track_insert_key(t, times[i], values[i])


## Attach an AnimationPlayer with the given clips and autoplay the first.
static func _make_anim_player(
	root: Node, scene_owner: Node, clips: Dictionary, autoplay: String
) -> AnimationPlayer:
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	for clip_name in clips:
		lib.add_animation(clip_name, clips[clip_name])
	ap.add_animation_library("", lib)
	ap.autoplay = autoplay
	_add(ap, root, scene_owner)
	return ap


# ---------------------------------------------------------------------------
# A. Character model + idle/walk animations
# ---------------------------------------------------------------------------

static func _build_character(def: CharacterDef) -> void:
	var root := Node3D.new()
	root.name = def.id.capitalize()

	var body_mat := _mat(def.body)
	var skin_mat := _mat(def.skin)
	var accent_mat := _mat(def.accent)

	# Rig node holds the whole upper/lower body so we can bob it as one.
	var rig := Node3D.new()
	rig.name = "Rig"
	_add(rig, root, root)

	# Torso
	var torso := _box(Vector3(TORSO_W, TORSO_H, TORSO_D), body_mat)
	torso.name = "Torso"
	torso.position = Vector3(0, LEG_LEN + TORSO_H * 0.5, 0)
	_add(torso, rig, root)

	# Accent belt stripe
	var belt := _box(Vector3(TORSO_W + 0.4, 2.4, TORSO_D + 0.4), accent_mat)
	belt.name = "Belt"
	belt.position = Vector3(0, LEG_LEN + 2.2, 0)
	_add(belt, rig, root)

	# Head
	var head := _box(Vector3(HEAD_H, HEAD_H, HEAD_H), skin_mat)
	head.name = "Head"
	head.position = Vector3(0, LEG_LEN + TORSO_H + HEAD_H * 0.5, 0)
	_add(head, rig, root)

	# Eyes (small dark quads facing -Z, the character's forward)
	var eye_mat := _mat(def.outline)
	for sx in [-1.0, 1.0]:
		var eye := _box(Vector3(1.6, 1.6, 0.6), eye_mat)
		eye.name = "Eye%s" % ("L" if sx < 0 else "R")
		eye.position = Vector3(sx * 2.0, LEG_LEN + TORSO_H + HEAD_H * 0.5 + 0.5, -HEAD_H * 0.5)
		_add(eye, rig, root)

	# Shoulders (pivots) + arms
	var shoulder_y := LEG_LEN + TORSO_H - 1.0
	for side in [-1.0, 1.0]:
		var sh := Node3D.new()
		sh.name = "Shoulder%s" % ("L" if side < 0 else "R")
		sh.position = Vector3(side * (TORSO_W * 0.5 + ARM_THICK * 0.5), shoulder_y, 0)
		_add(sh, rig, root)
		var arm := _box(Vector3(ARM_THICK, ARM_LEN, ARM_THICK), skin_mat)
		arm.name = "Arm"
		arm.position = Vector3(0, -ARM_LEN * 0.5, 0)
		_add(arm, sh, root)

	# Hips (pivots) + legs
	for side in [-1.0, 1.0]:
		var hip := Node3D.new()
		hip.name = "Hip%s" % ("L" if side < 0 else "R")
		hip.position = Vector3(side * 3.5, LEG_LEN, 0)
		_add(hip, rig, root)
		var leg := _box(Vector3(LEG_THICK, LEG_LEN, LEG_THICK), body_mat)
		leg.name = "Leg"
		leg.position = Vector3(0, -LEG_LEN * 0.5, 0)
		_add(leg, hip, root)

	# Contact shadow
	var shadow := _contact_shadow(TORSO_W * 0.7)
	shadow.name = "Shadow"
	_add(shadow, root, root)

	# --- Animations --------------------------------------------------------
	var idle := _new_anim(1.0)
	# gentle breathing bob + tiny arm sway
	_pos_track(idle, "Rig", [0.0, 0.5, 1.0],
		[Vector3(0, 0, 0), Vector3(0, 0.7, 0), Vector3(0, 0, 0)])
	_rotx_track(idle, "Rig/ShoulderL", [0.0, 0.5, 1.0], [4, -2, 4])
	_rotx_track(idle, "Rig/ShoulderR", [0.0, 0.5, 1.0], [-2, 4, -2])

	var walk := _new_anim(0.6)
	# two bobs per stride
	_pos_track(walk, "Rig", [0.0, 0.15, 0.3, 0.45, 0.6],
		[Vector3(0, 0, 0), Vector3(0, 1.2, 0), Vector3(0, 0, 0),
		Vector3(0, 1.2, 0), Vector3(0, 0, 0)])
	# alternating legs
	_rotx_track(walk, "Rig/HipL", [0.0, 0.3, 0.6], [32, -32, 32])
	_rotx_track(walk, "Rig/HipR", [0.0, 0.3, 0.6], [-32, 32, -32])
	# arms swing opposite to legs
	_rotx_track(walk, "Rig/ShoulderL", [0.0, 0.3, 0.6], [-28, 28, -28])
	_rotx_track(walk, "Rig/ShoulderR", [0.0, 0.3, 0.6], [28, -28, 28])

	_make_anim_player(root, root, {"idle": idle, "walk": walk}, "idle")
	root.set_meta("anims", {"idle": "idle", "walk": "walk"})

	_save_scene(root, def.model_path())


# ---------------------------------------------------------------------------
# B. Portrait bust (2D pixel art, headless-safe)
# ---------------------------------------------------------------------------

static func _build_portrait(def: CharacterDef) -> void:
	var size := 96
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	# Backdrop panel (dark, rounded-ish via inset)
	var bg := Color(0.10, 0.09, 0.13, 1.0)
	_fill_rect(img, 6, 6, size - 12, size - 12, bg)

	# Body/shoulders
	_fill_rect(img, 20, 66, 56, 30, def.body)
	# Neck
	_fill_rect(img, 40, 58, 16, 12, def.skin)
	# Head
	_fill_rect(img, 30, 24, 36, 38, def.skin)
	# Hair/hat accent band
	_fill_rect(img, 28, 20, 40, 10, def.accent)
	# Eyes
	_fill_rect(img, 38, 40, 6, 6, def.outline)
	_fill_rect(img, 52, 40, 6, 6, def.outline)
	# Accent collar
	_fill_rect(img, 34, 62, 28, 6, def.accent)

	# Locked characters get an icy desaturated overlay + bars
	if not def.unlocked:
		_tint_rect(img, 6, 6, size - 12, size - 12, Color(0.5, 0.6, 0.75, 0.45))

	# Outline the panel edge
	_stroke_rect(img, 6, 6, size - 12, size - 12, def.outline)

	img.save_png(ProjectSettings.globalize_path(def.portrait_path()))


# ---------------------------------------------------------------------------
# C. Enemy blob
# ---------------------------------------------------------------------------

static func _build_enemy(path: String) -> void:
	var root := Node3D.new()
	root.name = "Blob"

	var body := MeshInstance3D.new()
	body.name = "Body"
	var sphere := SphereMesh.new()
	sphere.radius = 10.0
	sphere.height = 16.0  # squashed ellipsoid
	sphere.radial_segments = 12
	sphere.rings = 6
	body.mesh = sphere
	body.material_override = _mat(Color("#3a2450"))
	body.position.y = 8.0
	_add(body, root, root)

	# Angry emissive eyes
	var eye_mat := _mat(Color("#ff3020"), 3.0, Color("#ff3020"))
	for sx in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		eye.name = "Eye%s" % ("L" if sx < 0 else "R")
		var es := SphereMesh.new()
		es.radius = 1.8
		es.height = 3.6
		es.radial_segments = 8
		es.rings = 4
		eye.mesh = es
		eye.material_override = eye_mat
		eye.position = Vector3(sx * 3.2, 10.0, -8.0)
		_add(eye, root, root)

	var shadow := _contact_shadow(9.0)
	shadow.name = "Shadow"
	_add(shadow, root, root)

	# Waddle: squash/stretch + tiny bob
	var waddle := _new_anim(0.7)
	_scale_track(waddle, "Body", [0.0, 0.35, 0.7],
		[Vector3(1.0, 0.85, 1.0), Vector3(0.9, 1.15, 0.9), Vector3(1.0, 0.85, 1.0)])
	_pos_track(waddle, "Body", [0.0, 0.35, 0.7],
		[Vector3(0, 8, 0), Vector3(0, 9.5, 0), Vector3(0, 8, 0)])
	_make_anim_player(root, root, {"waddle": waddle}, "waddle")
	root.set_meta("anims", {"idle": "waddle", "walk": "waddle"})

	_save_scene(root, path)


# ---------------------------------------------------------------------------
# D. XP gem (faceted octahedron)
# ---------------------------------------------------------------------------

static func _octahedron(r: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0, h, 0)
	var bot := Vector3(0, -h, 0)
	var ring := [
		Vector3(r, 0, 0), Vector3(0, 0, r), Vector3(-r, 0, 0), Vector3(0, 0, -r)
	]
	for i in 4:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		# top cap
		st.add_vertex(top)
		st.add_vertex(a)
		st.add_vertex(b)
		# bottom cap
		st.add_vertex(bot)
		st.add_vertex(b)
		st.add_vertex(a)
	st.generate_normals()
	return st.commit()


static func _build_gem() -> void:
	var root := Node3D.new()
	root.name = "Gem"

	var spinner := Node3D.new()
	spinner.name = "Spinner"
	spinner.position.y = 7.0
	_add(spinner, root, root)

	var gem := MeshInstance3D.new()
	gem.name = "Crystal"
	gem.mesh = _octahedron(6.0, 8.0)
	gem.material_override = _mat(Color("#40e070"), 1.6, Color("#40e070"))
	_add(gem, spinner, root)

	var shadow := _contact_shadow(5.0)
	shadow.name = "Shadow"
	_add(shadow, root, root)

	# Spin (Y) + bob
	var spin := _new_anim(2.0)
	_roty_track(spin, "Spinner", [0.0, 0.5, 1.0, 1.5, 2.0], [0, 90, 180, 270, 360])
	_pos_track(spin, "Spinner", [0.0, 1.0, 2.0],
		[Vector3(0, 6, 0), Vector3(0, 9, 0), Vector3(0, 6, 0)])
	_make_anim_player(root, root, {"spin": spin}, "spin")

	_save_scene(root, PROPS_DIR + "gem.tscn")


# ---------------------------------------------------------------------------
# E. Props (reusable low-poly scenes) + arena
# ---------------------------------------------------------------------------

static func _build_tree() -> void:
	var root := Node3D.new()
	root.name = "Tree"
	var trunk := _box(Vector3(8, 40, 8), _mat(Color("#5a3a22")))
	trunk.name = "Trunk"
	trunk.position.y = 20
	_add(trunk, root, root)
	var foliage_mat := _mat(Color("#2e6b3a"))
	var f1 := _box(Vector3(34, 22, 34), foliage_mat)
	f1.name = "Foliage1"
	f1.position.y = 48
	_add(f1, root, root)
	var f2 := _box(Vector3(24, 18, 24), foliage_mat)
	f2.name = "Foliage2"
	f2.position.y = 64
	_add(f2, root, root)
	_save_scene(root, PROPS_DIR + "tree.tscn")


static func _build_rock() -> void:
	var root := Node3D.new()
	root.name = "Rock"
	var rock_mat := _mat(Color("#565a63"))
	var r1 := _box(Vector3(24, 16, 22), rock_mat)
	r1.name = "Rock1"
	r1.position.y = 6
	r1.rotation.y = deg_to_rad(18)
	_add(r1, root, root)
	var r2 := _box(Vector3(14, 12, 16), rock_mat)
	r2.name = "Rock2"
	r2.position = Vector3(10, 4, 6)
	r2.rotation.y = deg_to_rad(-24)
	_add(r2, root, root)
	_save_scene(root, PROPS_DIR + "rock.tscn")


static func _build_crystal() -> void:
	var root := Node3D.new()
	root.name = "Crystal"
	var mat := _mat(Color("#8a70e0"), 1.2, Color("#8a70e0"))
	var main := MeshInstance3D.new()
	main.name = "Shard"
	main.mesh = _octahedron(9.0, 26.0)
	main.position.y = 22
	main.material_override = mat
	_add(main, root, root)
	var side := MeshInstance3D.new()
	side.name = "Shard2"
	side.mesh = _octahedron(5.0, 15.0)
	side.position = Vector3(9, 13, 3)
	side.rotation.z = deg_to_rad(16)
	side.material_override = mat
	_add(side, root, root)
	_save_scene(root, PROPS_DIR + "crystal.tscn")


## Boulder: the obstacle that fills one blocked terrain cell. A single
## MeshInstance3D named "Mesh" (the terrain generator instances its mesh through
## a MultiMesh, one per blocked cell), so the material lives on the mesh surface.
## Footprint is a touch wider than a cell so neighbouring boulders merge into a
## solid ridge; a skirt below y=0 hides the gap on slopes.
static func _build_boulder() -> void:
	var root := Node3D.new()
	root.name = "Boulder"
	var rng := RandomNumberGenerator.new()
	rng.seed = 3131
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Two jittered, tapered lumps: a big base and a smaller cap offset to one side.
	_add_lump(st, rng, Vector3(0, 0, 0), Vector3(16.0, 24.0, 16.0), 12.0, Color("#6a6e78"))
	_add_lump(st, rng, Vector3(3, 18, -2), Vector3(10.0, 14.0, 10.0), 0.0, Color("#7b808b"))
	st.generate_normals()  # flat per-face normals -> faceted low-poly rock
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.metallic_specular = 0.1
	mesh.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	_add(mi, root, root)
	_save_scene(root, PROPS_DIR + "boulder.tscn")


## Append a jittered, top-tapered box ("lump") to `st`: half-extents `half`
## (x, height, z) sitting on `base`, extending `skirt` units below it.
static func _add_lump(
	st: SurfaceTool, rng: RandomNumberGenerator, base: Vector3, half: Vector3,
	skirt: float, color: Color
) -> void:
	var corners: Array[Vector3] = []
	for top in [false, true]:
		for sz in [-1.0, 1.0]:
			for sx in [-1.0, 1.0]:
				var taper := rng.randf_range(0.45, 0.75) if top else rng.randf_range(0.9, 1.05)
				var y := half.y * rng.randf_range(0.8, 1.0) if top else -skirt
				corners.append(base + Vector3(sx * half.x * taper, y, sz * half.z * taper))
	# corner index = top*4 + z*2 + x
	var centre := base + Vector3(0, half.y * 0.4, 0)
	var faces := [
		[0, 1, 3, 2], [4, 5, 7, 6],  # bottom, top
		[0, 1, 5, 4], [2, 3, 7, 6],  # -z, +z
		[0, 2, 6, 4], [1, 3, 7, 5],  # -x, +x
	]
	for f in faces:
		var shade := color.darkened(rng.randf_range(0.0, 0.18))
		var q: Array[Vector3] = [corners[f[0]], corners[f[1]], corners[f[2]], corners[f[3]]]
		_add_tri_outward(st, q[0], q[1], q[2], centre, shade)
		_add_tri_outward(st, q[0], q[2], q[3], centre, shade)


## Add triangle a,b,c wound so `generate_normals()` points AWAY from `inside`
## (SurfaceTool's normal is (c-a)x(b-a); see the winding gotcha in AGENTS.md).
static func _add_tri_outward(
	st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, inside: Vector3, color: Color
) -> void:
	var n := (c - a).cross(b - a)
	var out := (a + b + c) / 3.0 - inside
	var tri := [a, b, c] if n.dot(out) >= 0.0 else [a, c, b]
	for v in tri:
		st.set_color(color)
		st.add_vertex(v)


## Stage gate: a stone frame the player charges and then closes behind them.
## Node names are the contract with `src/entities/gate.gd`:
##   Frame  — pillars + lintel (always visible)
##   Portal — glowing plane between the pillars (shown once the gate is READY)
##   Door   — solid slab (shown when the door is closed)
##   Ring   — ground ring marking the gate zone, radius Tuning.GATE_RADIUS
static func _build_gate() -> void:
	var root := Node3D.new()
	root.name = "Gate"
	var stone := _mat(Color("#4a4458"))
	var rune := _mat(Color("#6ad0ff"), 1.4, Color("#6ad0ff"))

	var frame := Node3D.new()
	frame.name = "Frame"
	_add(frame, root, root)
	if not _gate_frame_from_art(frame, root):
		_gate_frame_placeholder(frame, root, stone, rune)

	var portal := _box(Vector3(42, 58, 1.5), _mat(Color("#60ff90"), 2.2, Color("#60ff90")))
	portal.name = "Portal"
	portal.position = Vector3(0, 30.0, 0)
	portal.visible = false
	_add(portal, root, root)

	var door := _box(Vector3(42, 60, 6), _mat(Color("#2c2638")))
	door.name = "Door"
	door.position = Vector3(0, 31.0, 0)
	door.visible = false
	_add(door, root, root)

	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var torus := TorusMesh.new()
	torus.outer_radius = Tuning.GATE_RADIUS
	torus.inner_radius = Tuning.GATE_RADIUS - 4.0
	torus.rings = 48
	torus.ring_segments = 4
	ring.mesh = torus
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(0.42, 0.82, 1.0, 0.7)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = ring_mat
	ring.scale = Vector3(1.0, 0.25, 1.0)
	ring.position.y = 1.0
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(ring, root, root)

	_save_scene(root, PROPS_DIR + "gate.tscn")


## The arch from `ArtManifest.GATE_FRAME` as the gate's Frame (its opening
## faces +-Z like the placeholder's), plus broken columns around the ring
## (`ArtManifest.GATE_RUINS`). False when the manifest has no gate art.
static func _gate_frame_from_art(frame: Node3D, root: Node3D) -> bool:
	var spec: Dictionary = ArtManifest.GATE_FRAME
	if spec.is_empty() or not ResourceLoader.exists(spec.source):
		return false
	var arch: Node3D = (load(spec.source) as PackedScene).instantiate()
	arch.name = "Arch"
	var box := ArtFit.aabb_of(arch)
	arch.transform = ArtFit.ground_transform(box, ArtFit.scale_for(box, "foot", spec.width), 0.0)
	_add(arch, frame, root)
	var ruins: Dictionary = ArtManifest.GATE_RUINS
	if ruins.is_empty():
		return true
	var src: PackedScene = load(ruins.source)
	for i in int(ruins.count):
		var col: Node3D = src.instantiate()
		col.name = "Ruin%d" % i
		var cb := ArtFit.aabb_of(col)
		var a := TAU * (i + 0.5) / float(ruins.count)
		var xf := ArtFit.ground_transform(cb, ArtFit.scale_for(cb, "height", ruins.height), a * 1.7)
		xf.origin += Vector3(cos(a), 0, sin(a)) * Tuning.GATE_RADIUS * 1.18 + Vector3(0, -2, 0)
		col.transform = xf
		_add(col, frame, root)
	return true


## The generated frame: two stone pillars with glowing runes and a lintel.
static func _gate_frame_placeholder(
	frame: Node3D, root: Node3D, stone: Material, rune: Material
) -> void:
	for side in [-1.0, 1.0]:
		var pillar := _box(Vector3(10, 64, 10), stone)
		pillar.name = "Pillar%s" % ("L" if side < 0 else "R")
		pillar.position = Vector3(side * 26.0, 32.0, 0)
		_add(pillar, frame, root)
		var glyph := _box(Vector3(10.6, 6, 10.6), rune)
		glyph.name = "Rune%s" % ("L" if side < 0 else "R")
		glyph.position = Vector3(side * 26.0, 44.0, 0)
		_add(glyph, frame, root)
	var lintel := _box(Vector3(66, 10, 14), stone)
	lintel.name = "Lintel"
	lintel.position = Vector3(0, 68.0, 0)
	_add(lintel, frame, root)


## Light beam marking the gate from afar: a tall translucent, unshaded,
## emissive cylinder. "Mesh" carries the material the gate tints per state.
static func _build_beam() -> void:
	var root := Node3D.new()
	root.name = "Beam"
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 9.0
	cyl.bottom_radius = 16.0
	cyl.height = 900.0
	cyl.cap_top = false
	cyl.cap_bottom = false
	cyl.radial_segments = 12
	cyl.rings = 1
	mi.mesh = cyl
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.42, 0.82, 1.0, 0.35)
	m.emission_enabled = true
	m.emission = Color("#6ad0ff")
	m.emission_energy_multiplier = 1.5
	mi.material_override = m
	mi.position.y = 450.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(mi, root, root)
	_save_scene(root, PROPS_DIR + "beam.tscn")


## The arena is now ENVIRONMENT ONLY: sky, moonlight, moon and boundary walls.
## The ground + scattered props come from the terrain generator
## (`tools/map_gen.gd`, `assets/env/terrain_*.tscn`), which the Play and menu
## scenes lay under this environment.
static func _build_arena() -> void:
	var root := Node3D.new()
	root.name = "Arena"
	# No walls: each terrain scene closes its own border with a forest ring
	# (tools/map_gen.gd), and movement is clamped to the arena in code.

	# WorldEnvironment: a bright afternoon sky, soft ambient, light haze.
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#4f86c9")
	sky_mat.sky_horizon_color = Color("#bcd6e8")
	sky_mat.ground_bottom_color = Color("#3b4a3a")
	sky_mat.ground_horizon_color = Color("#a9c2b4")
	sky_mat.sun_angle_max = 20.0
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#aebbd6")
	env.ambient_light_energy = 0.5
	env.fog_enabled = true
	env.fog_light_color = Color("#c4d8e6")
	# World units are ~1/15 m, so the density is tiny; more washes the arena out.
	env.fog_density = 0.00012
	env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	_add(we, root, root)

	# Warm afternoon sun, low enough to rake the relief and cast long shadows.
	var light := DirectionalLight3D.new()
	light.name = "Sunlight"
	light.rotation = Vector3(deg_to_rad(-48), deg_to_rad(-38), 0)
	light.light_color = Color("#fff0d4")
	light.light_energy = 1.05
	light.shadow_enabled = true
	_add(light, root, root)

	_save_scene(root, ENV_DIR + "arena.tscn")


# ---------------------------------------------------------------------------
# F. Logo wordmark + app icon (pixel art to Image)
# ---------------------------------------------------------------------------

## 4x7 bitmap glyphs for the letters used in "DONK".
const GLYPHS := {
	"D": ["1110", "1001", "1001", "1001", "1001", "1001", "1110"],
	"O": ["0110", "1001", "1001", "1001", "1001", "1001", "0110"],
	"N": ["1001", "1101", "1101", "1011", "1011", "1001", "1001"],
	"K": ["1001", "1010", "1100", "1100", "1010", "1001", "1001"],
}


static func _draw_word(
	img: Image, word: String, ox: int, oy: int, scale: int, color: Color
) -> void:
	var cx := ox
	for ch in word:
		var rows: Array = GLYPHS.get(ch, [])
		if rows.is_empty():
			cx += 5 * scale
			continue
		for ry in rows.size():
			var row: String = rows[ry]
			for rx in row.length():
				if row[rx] == "1":
					_fill_rect(img, cx + rx * scale, oy + ry * scale, scale, scale, color)
		cx += (4 + 1) * scale


static func _build_logo() -> void:
	var scale := 10
	var glyph_w := (4 + 1) * scale
	var word_w := glyph_w * 4
	var pad := scale * 2
	var w := word_w + pad * 2
	var h := 7 * scale * 2 + scale * 3 + pad * 2
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# Drop-shadow underlays for a chunky outlined look
	_draw_word(img, "DONK", pad + 3, pad + 3, scale, Color("#1a1420"))
	_draw_word(img, "DONK", pad + 3, pad + 7 * scale + scale * 3 + 3, scale, Color("#1a1420"))
	# Top word yellow, bottom word orange
	_draw_word(img, "DONK", pad, pad, scale, Color("#f2c94c"))
	_draw_word(img, "DONK", pad, pad + 7 * scale + scale * 3, scale, Color("#f07040"))
	img.save_png(ProjectSettings.globalize_path(UI_DIR + "logo.png"))


static func _build_icon() -> void:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.058824, 0.05098, 0.078431, 1.0))
	# Donk-coloured blocky face emblem
	var skin := Color("#e0a878")
	var body := Color("#7a4a2b")
	var accent := Color("#f2c94c")
	var outline := Color("#1a1420")
	_fill_rect(img, 34, 30, 60, 60, skin)   # head
	_fill_rect(img, 30, 22, 68, 14, accent) # brow band
	_fill_rect(img, 46, 52, 12, 12, outline) # eye
	_fill_rect(img, 70, 52, 12, 12, outline) # eye
	_fill_rect(img, 40, 92, 48, 20, body)   # shoulders
	_stroke_rect(img, 10, 10, size - 20, size - 20, accent)
	img.save_png(ProjectSettings.globalize_path(UI_DIR + "icon.png"))


# ---------------------------------------------------------------------------
# Image drawing primitives (clamped, headless-safe)
# ---------------------------------------------------------------------------

static func _fill_rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	var x0 := maxi(0, x)
	var y0 := maxi(0, y)
	var x1 := mini(img.get_width(), x + w)
	var y1 := mini(img.get_height(), y + h)
	for yy in range(y0, y1):
		for xx in range(x0, x1):
			img.set_pixel(xx, yy, c)


static func _stroke_rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	_fill_rect(img, x, y, w, 2, c)
	_fill_rect(img, x, y + h - 2, w, 2, c)
	_fill_rect(img, x, y, 2, h, c)
	_fill_rect(img, x + w - 2, y, 2, h, c)


static func _tint_rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	var x0 := maxi(0, x)
	var y0 := maxi(0, y)
	var x1 := mini(img.get_width(), x + w)
	var y1 := mini(img.get_height(), y + h)
	for yy in range(y0, y1):
		for xx in range(x0, x1):
			var base := img.get_pixel(xx, yy)
			if base.a <= 0.0:
				continue
			img.set_pixel(xx, yy, base.lerp(c, c.a))
