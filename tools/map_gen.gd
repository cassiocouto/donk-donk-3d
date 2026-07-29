extends RefCounted
class_name MapGen
## Procedural terrain map generator — hills and valleys, guaranteed reachable.
##
## Builds a square heightmap from a sum of smooth radial features (positive
## hills + negative basins), flattens the border, then **slope-limits** it so no
## two adjacent vertices differ by more than `max_step`. That bound makes the
## whole surface a single connected, walkable manifold: from any point you can
## always step to any neighbour, so there are **no unreachable or trappable
## zones**. A flood-fill (BFS) then *verifies* 100% reachability before the map
## is saved.
##
## Output per variant `i` (see `src/data/maps.gd`):
##   assets/env/terrain_<i>.tscn  — visual mesh (vertex-coloured) + scattered props
##   assets/env/terrain_<i>.tres  — TerrainData (sampleable heightmap)
##
## GPU-free (no rendering): pure math + SurfaceTool + ResourceSaver, so it runs
## headless in CI. Deterministic per seed. Idempotent — re-running overwrites.

const ENV_DIR := "res://assets/env/"
const PROPS_DIR := "res://assets/props/"

const GRID := 64            # cells per side (65x65 vertices)
const MAX_SLOPE_DEG := 30.0 # steepest walkable slope between adjacent vertices
const EDGE_MARGIN := 240.0  # world units of flattened border
const SLOPE_PASSES := 600   # max relaxation passes (breaks early on convergence)


## Generate + save every terrain variant. `on_status` is an optional
## Callable(String) for progress lines.
static func generate_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ENV_DIR))
	for i in Maps.COUNT:
		var data := generate(1000 + i * 101)
		_build_scene(i, data)
		ResourceSaver.save(data, Maps.data_path(i))
		print("[map] variant %d: reachable=%s  min=%.1f max=%.1f step=%.1f" % [
			i, ("100%" if data.connected else "FAILED"),
			data.min_height, data.max_height, data.max_step])
	print("[map] DONE. %d variants generated." % Maps.COUNT)


## Build one TerrainData for `seed`: heightmap -> border falloff -> slope-limit
## -> BFS verify.
static func generate(seed: int) -> TerrainData:
	var half := Tuning.ARENA_HALF_SIZE
	var span := half * 2.0
	var n := GRID + 1
	var cell := span / float(GRID)
	var max_step := cell * tan(deg_to_rad(MAX_SLOPE_DEG))
	var origin := Vector2(-half, -half)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	# Random hills (+) and basins (-).
	var features: Array = []
	var count := rng.randi_range(8, 12)
	for f in count:
		var is_hill := rng.randf() < 0.6
		var margin := half - EDGE_MARGIN
		features.append({
			"x": rng.randf_range(-margin, margin),
			"z": rng.randf_range(-margin, margin),
			"sigma": rng.randf_range(150.0, 340.0),
			"amp": (rng.randf_range(70.0, 150.0) if is_hill else -rng.randf_range(45.0, 95.0)),
		})

	var heights := PackedFloat32Array()
	heights.resize(n * n)
	for z in n:
		for x in n:
			var wx := origin.x + x * cell
			var wz := origin.y + z * cell
			var h := 0.0
			for f in features:
				var dx: float = wx - f["x"]
				var dz: float = wz - f["z"]
				var sigma: float = f["sigma"]
				h += f["amp"] * exp(-(dx * dx + dz * dz) / (2.0 * sigma * sigma))
			# Flatten the border so the arena walls always contain the play area
			# and terrain meets the edge cleanly.
			var edge := minf(minf(wx - origin.x, half - wx), minf(wz - origin.y, half - wz))
			h *= smoothstep(0.0, EDGE_MARGIN, edge)
			heights[z * n + x] = h

	_slope_limit(heights, n, max_step)

	var report := _reachability(heights, n, max_step + 0.01)

	var data := TerrainData.new()
	data.grid_size = GRID
	data.cell_size = cell
	data.origin = origin
	data.heights = heights
	data.max_step = max_step
	data.seed = seed
	data.min_height = report["min"]
	data.max_height = report["max"]
	data.connected = report["connected"]
	if not data.connected:
		push_error("[map] seed %d NOT fully reachable (%.2f%%)!" % [seed, report["fraction"] * 100.0])
	return data


# ---------------------------------------------------------------------------
# Reachability machinery
# ---------------------------------------------------------------------------

## Iteratively clamp adjacent height differences to <= max_step (thermal-style
## relaxation). Converges to a field where every neighbour step is walkable.
static func _slope_limit(heights: PackedFloat32Array, n: int, max_step: float) -> void:
	for _pass in SLOPE_PASSES:
		var worst := 0.0
		for z in n:
			for x in n:
				var i := z * n + x
				# Right neighbour
				if x + 1 < n:
					worst = maxf(worst, _relax(heights, i, i + 1, max_step))
				# Down neighbour
				if z + 1 < n:
					worst = maxf(worst, _relax(heights, i, i + n, max_step))
		if worst < 0.001:
			break


static func _relax(heights: PackedFloat32Array, a: int, b: int, max_step: float) -> float:
	var d := heights[b] - heights[a]
	var ad := absf(d)
	if ad <= max_step:
		return 0.0
	var excess := (ad - max_step) * 0.5
	var s := signf(d)
	heights[a] += s * excess
	heights[b] -= s * excess
	return ad - max_step


## Flood-fill from the centre; a step to a neighbour is allowed when the height
## difference is within `climb`. Returns connectivity + range stats.
static func _reachability(heights: PackedFloat32Array, n: int, climb: float) -> Dictionary:
	var total := n * n
	var visited := PackedByteArray()
	visited.resize(total)
	var start := (n / 2) * n + (n / 2)
	var stack: Array[int] = [start]
	visited[start] = 1
	var count := 1
	while not stack.is_empty():
		var i: int = stack.pop_back()
		var x := i % n
		var z := i / n
		for nb in _neighbours(x, z, n):
			if visited[nb] == 0 and absf(heights[nb] - heights[i]) <= climb:
				visited[nb] = 1
				count += 1
				stack.push_back(nb)

	var lo := heights[0]
	var hi := heights[0]
	for h in heights:
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return {
		"connected": count == total,
		"fraction": float(count) / float(total),
		"min": lo,
		"max": hi,
	}


static func _neighbours(x: int, z: int, n: int) -> Array[int]:
	var out: Array[int] = []
	if x > 0:
		out.append(z * n + x - 1)
	if x + 1 < n:
		out.append(z * n + x + 1)
	if z > 0:
		out.append((z - 1) * n + x)
	if z + 1 < n:
		out.append((z + 1) * n + x)
	return out


# ---------------------------------------------------------------------------
# Visual mesh + scene
# ---------------------------------------------------------------------------

static func _color_for(t: float) -> Color:
	# valley green -> grass -> rock -> pale peak (kept bright enough to read at night)
	var valley := Color("#3c6b47")
	var grass := Color("#5aa066")
	var rock := Color("#7c7a70")
	var snow := Color("#aeb6c4")
	if t < 0.34:
		return valley.lerp(grass, t / 0.34)
	elif t < 0.7:
		return grass.lerp(rock, (t - 0.34) / 0.36)
	return rock.lerp(snow, (t - 0.7) / 0.3)


static func _build_mesh(data: TerrainData) -> ArrayMesh:
	var n := data.verts_per_side()
	var span := data.max_height - data.min_height
	if span < 0.001:
		span = 1.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var vpos := func(x: int, z: int) -> Vector3:
		return Vector3(
			data.origin.x + x * data.cell_size,
			data.heights[z * n + x],
			data.origin.y + z * data.cell_size)
	var vcol := func(x: int, z: int) -> Color:
		return _color_for((data.heights[z * n + x] - data.min_height) / span)

	for z in data.grid_size:
		for x in data.grid_size:
			# Two triangles per quad. Winding chosen so generated normals point
			# up (Godot front faces are clockwise) — otherwise the ground renders
			# unlit.
			for tri in [[Vector2i(x, z), Vector2i(x + 1, z), Vector2i(x, z + 1)],
					[Vector2i(x + 1, z), Vector2i(x + 1, z + 1), Vector2i(x, z + 1)]]:
				for p in tri:
					st.set_color(vcol.call(p.x, p.y))
					st.add_vertex(vpos.call(p.x, p.y))
	st.generate_normals()  # per-face (flat) — matches the low-poly look
	return st.commit()


static func _build_scene(index: int, data: TerrainData) -> void:
	var root := Node3D.new()
	root.name = "Terrain"

	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = _build_mesh(data)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.metallic = 0.0
	mi.material_override = mat
	_add(mi, root, root)

	# Scatter props on the surface (deterministic per variant).
	var props := Node3D.new()
	props.name = "Props"
	_add(props, root, root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4000 + index * 131
	var scenes := [
		load(PROPS_DIR + "tree.tscn"),
		load(PROPS_DIR + "rock.tscn"),
		load(PROPS_DIR + "crystal.tscn"),
	]
	var lim := Tuning.ARENA_HALF_SIZE - EDGE_MARGIN * 0.5
	for p in 46:
		var scene: PackedScene = scenes[rng.randi() % scenes.size()]
		if scene == null:
			continue
		var pos := Vector2.ZERO
		while true:
			pos = Vector2(rng.randf_range(-lim, lim), rng.randf_range(-lim, lim))
			if pos.length() > 150.0:
				break
		var inst := scene.instantiate()
		inst.position = Vector3(pos.x, data.height_at(pos.x, pos.y), pos.y)
		inst.rotation.y = rng.randf_range(0.0, TAU)
		var s := rng.randf_range(0.7, 1.3)
		inst.scale = Vector3(s, s, s)
		props.add_child(inst)
		inst.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, Maps.scene_path(index))
	root.free()


static func _add(child: Node, parent: Node, owner: Node) -> void:
	parent.add_child(child)
	child.owner = owner
