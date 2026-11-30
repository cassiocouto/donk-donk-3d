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
## Obstacles: boulder clusters (ridges + blobs) are scattered over the CELL grid
## by rules (see `_scatter_obstacles`). Any free pocket cut off from the start is
## filled, so every free cell connects to every other. The gate goes in the free
## cell farthest from the start (BFS distance) that can host its footprint, and
## a BFS over the eroded free set proves a start->gate path at least
## `Tuning.MAP_MIN_PATH_WIDTH` cells wide. Layouts failing that are re-rolled.
##
## Output per variant `i` (see `src/data/maps.gd`):
##   assets/env/terrain_<i>.tscn  — ground mesh (+ apron) and ScatterFields:
##       Obstacles (one per blocked cell), Border (forest ring), Dressing (grass)
##   assets/env/terrain_material.tres — the shared ground shader material
##   assets/env/terrain_<i>.tres  — TerrainData (sampleable heightmap)
##
## GPU-free (no rendering): pure math + SurfaceTool + ResourceSaver, so it runs
## headless in CI. Deterministic per seed. Idempotent — re-running overwrites.

const ENV_DIR := "res://assets/env/"
const PROPS_DIR := "res://assets/props/"
const GROUND_SHADER := "res://src/shaders/terrain.gdshader"
const GROUND_MATERIAL := ENV_DIR + "terrain_material.tres"

const GRID := 64            # cells per side (65x65 vertices)
const MAX_SLOPE_DEG := 30.0 # steepest walkable slope between adjacent vertices
const EDGE_MARGIN := 240.0  # world units of flattened border
const SLOPE_PASSES := 600   # max relaxation passes (breaks early on convergence)


## Generate + save every terrain variant. `on_status` is an optional
## Callable(String) for progress lines.
static func generate_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ENV_DIR))
	_build_ground_material()
	for i in Maps.COUNT:
		var data := generate(1000 + i * 101, Maps.tier_of(i))
		_build_scene(i, data)
		ResourceSaver.save(data, Maps.data_path(i))
		print(("[map] variant %d (tier %d): reachable=%s  wide_path=%s  blocked=%d/%d"
			+ "  start=%s  gate=%s (bfs %d)  min=%.1f max=%.1f") % [
			i, data.density_tier, ("100%" if data.connected else "FAILED"), data.wide_path,
			_count_blocked(data.blocked), data.cell_count(), data.start_cell,
			data.gate_cell, data.gate_distance, data.min_height, data.max_height])
	print("[map] DONE. %d variants generated." % Maps.COUNT)


## Build one TerrainData for `seed` at boulder-density `tier`: heightmap ->
## border falloff -> obstacles + gate -> flatten gate pad -> slope-limit -> BFS
## verify.
static func generate(seed: int, tier: int = 1) -> TerrainData:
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

	var fraction: float = Tuning.MAP_DENSITY_TIERS[clampi(tier, 0,
		Tuning.MAP_DENSITY_TIERS.size() - 1)]
	var obstacles := _scatter_obstacles(rng, GRID, fraction)
	_flatten_pad(heights, n, obstacles["gate"], Tuning.GATE_RADIUS / cell + 1.0)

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
	data.blocked = obstacles["blocked"]
	data.start_cell = obstacles["start"]
	data.gate_cell = obstacles["gate"]
	data.gate_distance = obstacles["gate_distance"]
	data.wide_path = obstacles["wide_path"]
	data.density_tier = tier
	# Heights must be walkable AND every free cell must connect to every other.
	data.connected = report["connected"] and obstacles["free_connected"]
	if not data.connected:
		push_error("[map] seed %d NOT fully reachable (%.2f%%)!" % [seed, report["fraction"] * 100.0])
	if not data.wide_path:
		push_error("[map] seed %d has no %d-wide start->gate path!" % [
			seed, Tuning.MAP_MIN_PATH_WIDTH])
	return data


# ---------------------------------------------------------------------------
# Obstacles (boulder cells) + start/gate placement
# ---------------------------------------------------------------------------

## Scatter boulder clusters on a g×g cell grid and place start + gate.
##
## Rules:
##   1. The start is a random cell far enough from the border to have its clear
##      disc (MAP_START_CLEAR) fully inside the map.
##   2. Clusters are RIDGES (wobbly walls, 1–2 cells thick — they make the
##      chokepoints) or BLOBS (ragged round piles), until `fraction` (the tier's
##      MAP_DENSITY_TIERS entry) of the cells are covered or MAP_MAX_CLUSTERS
##      have been tried.
##   3. No boulder inside the start disc or on the MAP_EDGE_CLEAR border ring.
##   4. Free pockets the start can't reach are filled (all free cells connect).
##   5. Gate = the free cell with the greatest BFS distance from the start whose
##      (2·MAP_GATE_CLEAR+1)² footprint is entirely free and in bounds, and that
##      sits at least MAP_GATE_EDGE_MARGIN cells off the border (so the charge
##      fight never happens against the arena wall).
##   6. A BFS over the ERODED free set (cells whose whole MAP_MIN_PATH_WIDTH-wide
##      square is free) must reach the gate from the start: that is the proof of
##      a path at least that wide. Otherwise re-roll (MAP_GEN_RETRIES times).
static func _scatter_obstacles(
		rng: RandomNumberGenerator, g: int, fraction: float) -> Dictionary:
	var result := {}
	for attempt in Tuning.MAP_GEN_RETRIES:
		result = _try_layout(rng, g, fraction)
		if result["wide_path"] and result["free_connected"]:
			return result
		print("[map]   layout attempt %d failed verification, re-rolling" % attempt)
	return result


static func _try_layout(rng: RandomNumberGenerator, g: int, fraction: float) -> Dictionary:
	var blocked := PackedByteArray()
	blocked.resize(g * g)
	var m := int(ceil(Tuning.MAP_START_CLEAR)) + Tuning.MAP_EDGE_CLEAR + 1
	var start := Vector2i(rng.randi_range(m, g - 1 - m), rng.randi_range(m, g - 1 - m))

	var target := int(g * g * fraction)
	var count := 0
	for _c in Tuning.MAP_MAX_CLUSTERS:
		if count >= target:
			break
		var cells: Array[Vector2i] = (
			_ridge_cells(rng, g) if rng.randf() < Tuning.MAP_RIDGE_CHANCE
			else _blob_cells(rng, g))
		for c in cells:
			if not _may_block(c, g, start):
				continue
			var i := c.y * g + c.x
			if blocked[i] == 0:
				blocked[i] = 1
				count += 1

	# Rule 4: fill unreachable free pockets.
	var dist := cell_bfs(blocked, g, start)
	for i in g * g:
		if blocked[i] == 0 and dist[i] < 0:
			blocked[i] = 1

	# Rule 5: farthest gate-capable cell.
	var gate := start
	var best := -1
	for i in g * g:
		if dist[i] > best and blocked[i] == 0:
			var c := Vector2i(i % g, i / g)
			if gate_capable(blocked, g, c):
				best = dist[i]
				gate = c

	# Rule 6 + the connectivity proof.
	var radius := (Tuning.MAP_MIN_PATH_WIDTH - 1) / 2
	var wide := eroded_bfs(blocked, g, start, radius)
	return {
		"blocked": blocked,
		"start": start,
		"gate": gate,
		"gate_distance": best,
		"wide_path": best > 0 and wide[gate.y * g + gate.x] >= 0,
		"free_connected": free_cells_connected(blocked, g, start),
	}


## Can cell `c` host the gate? Free footprint, and far enough off the border.
static func gate_capable(blocked: PackedByteArray, g: int, c: Vector2i) -> bool:
	var m := Tuning.MAP_GATE_EDGE_MARGIN
	if c.x < m or c.y < m or c.x >= g - m or c.y >= g - m:
		return false
	return square_free(blocked, g, c, Tuning.MAP_GATE_CLEAR)


static func _may_block(c: Vector2i, g: int, start: Vector2i) -> bool:
	var e := Tuning.MAP_EDGE_CLEAR
	if c.x < e or c.y < e or c.x >= g - e or c.y >= g - e:
		return false
	return Vector2(c - start).length() > Tuning.MAP_START_CLEAR


## A wobbly wall: walk a heading for N cells, drifting a little each step.
static func _ridge_cells(rng: RandomNumberGenerator, g: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var p := Vector2(rng.randf_range(0, g), rng.randf_range(0, g))
	var heading := rng.randf() * TAU
	var thick := rng.randi_range(1, 2)
	var length := rng.randi_range(Tuning.MAP_RIDGE_LEN_MIN, Tuning.MAP_RIDGE_LEN_MAX)
	for _s in length:
		var c := Vector2i(floori(p.x), floori(p.y))
		out.append(c)
		if thick > 1:
			# Thicken sideways (perpendicular to the heading).
			var side := Vector2(-sin(heading), cos(heading))
			out.append(Vector2i(floori(p.x + side.x), floori(p.y + side.y)))
		p += Vector2(cos(heading), sin(heading))
		heading += rng.randf_range(-Tuning.MAP_RIDGE_WOBBLE, Tuning.MAP_RIDGE_WOBBLE)
	return out


## A ragged round pile.
static func _blob_cells(rng: RandomNumberGenerator, g: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var centre := Vector2(rng.randf_range(0, g), rng.randf_range(0, g))
	var r := rng.randf_range(Tuning.MAP_BLOB_RADIUS_MIN, Tuning.MAP_BLOB_RADIUS_MAX)
	var ri := ceili(r)
	for dz in range(-ri, ri + 1):
		for dx in range(-ri, ri + 1):
			var c := Vector2i(floori(centre.x) + dx, floori(centre.y) + dz)
			var d := (Vector2(c) + Vector2(0.5, 0.5)).distance_to(centre)
			if d > r:
				continue
			# Outer ring cells survive only sometimes -> ragged silhouette.
			if d > r - 1.0 and rng.randf() > Tuning.MAP_BLOB_EDGE_KEEP:
				continue
			out.append(c)
	return out


## 4-neighbour BFS distances over free cells from `start` (-1 = unreached).
static func cell_bfs(blocked: PackedByteArray, g: int, start: Vector2i) -> PackedInt32Array:
	return _bfs(blocked, g, start, -1)


## BFS restricted to cells whose (2r+1)^2 square is all free: reaching a cell
## this way proves a corridor at least 2r+1 cells wide.
static func eroded_bfs(
	blocked: PackedByteArray, g: int, start: Vector2i, r: int
) -> PackedInt32Array:
	return _bfs(blocked, g, start, r)


static func _bfs(blocked: PackedByteArray, g: int, start: Vector2i, r: int) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(g * g)
	dist.fill(-1)
	var ok := func(c: Vector2i) -> bool:
		if c.x < 0 or c.y < 0 or c.x >= g or c.y >= g or blocked[c.y * g + c.x] != 0:
			return false
		return r < 0 or square_free(blocked, g, c, r)
	if not ok.call(start):
		return dist
	var queue := PackedInt32Array([start.y * g + start.x])
	dist[queue[0]] = 0
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var c := Vector2i(i % g, i / g)
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = c + d
			if not ok.call(nb):
				continue
			var j := nb.y * g + nb.x
			if dist[j] < 0:
				dist[j] = dist[i] + 1
				queue.append(j)
	return dist


## Is the (2r+1)^2 square of cells centred on `c` entirely in bounds and free?
static func square_free(blocked: PackedByteArray, g: int, c: Vector2i, r: int) -> bool:
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var x := c.x + dx
			var z := c.y + dz
			if x < 0 or z < 0 or x >= g or z >= g or blocked[z * g + x] != 0:
				return false
	return true


## Proof that the free cells form ONE component: BFS from start reaches them all.
static func free_cells_connected(blocked: PackedByteArray, g: int, start: Vector2i) -> bool:
	var dist := cell_bfs(blocked, g, start)
	for i in g * g:
		if blocked[i] == 0 and dist[i] < 0:
			return false
	return true


static func _count_blocked(blocked: PackedByteArray) -> int:
	var n := 0
	for b in blocked:
		n += b
	return n


## Flatten the terrain under the gate so its zone ring sits on level ground.
## Vertices within `radius` cells of the gate centre take the centre height;
## the next MAP_GATE_PAD_FALLOFF cells blend back. The slope-limit pass that
## follows keeps the result walkable.
static func _flatten_pad(
	heights: PackedFloat32Array, n: int, gate: Vector2i, radius: float
) -> void:
	var centre := Vector2(gate) + Vector2(0.5, 0.5)  # in vertex units
	var cx := clampi(gate.x, 0, n - 1)
	var cz := clampi(gate.y, 0, n - 1)
	var target := heights[cz * n + cx]
	var outer := radius + Tuning.MAP_GATE_PAD_FALLOFF
	for z in n:
		for x in n:
			var d := Vector2(x, z).distance_to(centre)
			if d >= outer:
				continue
			var w := 1.0 - smoothstep(radius, outer, d)
			heights[z * n + x] = lerpf(heights[z * n + x], target, w)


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

## The shared ground material (assets/env/terrain_material.tres): the
## stylised terrain shader plus a tileable noise for its patches.
static func _build_ground_material() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	noise.seed = 4242
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	var mat := ShaderMaterial.new()
	mat.shader = load(GROUND_SHADER)
	mat.set_shader_parameter("noise", tex)
	ResourceSaver.save(mat, GROUND_MATERIAL)


## The ground mesh: one flat-shaded quad pair per cell, plus an APRON of
## `Tuning.MAP_APRON_CELLS` cells beyond the playable grid at the (flat) border
## height, so the camera sees forest floor past the edge instead of the void.
static func _build_mesh(data: TerrainData) -> ArrayMesh:
	var n := data.verts_per_side()
	var a := Tuning.MAP_APRON_CELLS
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var vpos := func(x: int, z: int) -> Vector3:
		var hx := clampi(x, 0, n - 1)
		var hz := clampi(z, 0, n - 1)
		return Vector3(
			data.origin.x + x * data.cell_size,
			data.heights[hz * n + hx],
			data.origin.y + z * data.cell_size)

	for z in range(-a, data.grid_size + a):
		for x in range(-a, data.grid_size + a):
			# Two triangles per quad. Winding chosen so generated normals point
			# up (Godot front faces are clockwise) — otherwise the ground renders
			# unlit.
			for tri in [[Vector2i(x, z), Vector2i(x + 1, z), Vector2i(x, z + 1)],
					[Vector2i(x + 1, z), Vector2i(x + 1, z + 1), Vector2i(x, z + 1)]]:
				for p in tri:
					st.add_vertex(vpos.call(p.x, p.y))
	st.generate_normals()  # per-face (flat) — matches the low-poly look
	return st.commit()


static func _build_scene(index: int, data: TerrainData) -> void:
	var root := Node3D.new()
	root.name = "Terrain"

	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = _build_mesh(data)
	mi.material_override = load(GROUND_MATERIAL)
	_add(mi, root, root)

	var rng := RandomNumberGenerator.new()
	rng.seed = 7000 + index * 59
	_build_obstacles(data, root, rng)
	_build_border(data, root, rng)
	_build_dressing(data, root, rng)

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, Maps.scene_path(index))
	root.free()


## One obstacle per blocked cell (rocks and the odd pine, from
## `ArtManifest.OBSTACLES`; the generated boulder placeholder if that's empty),
## standing at the LOWEST corner of its cell so it never floats on a slope.
static func _build_obstacles(data: TerrainData, root: Node3D, rng: RandomNumberGenerator) -> void:
	var variants: Array = ArtManifest.OBSTACLES
	if variants.is_empty():
		variants = [{"source": PROPS_DIR + "boulder.tscn", "weight": 1.0, "fit": "foot",
			"size": 1.0}]
	var n := data.verts_per_side()
	var placements: Array = []
	for i in data.cell_count():
		if data.blocked.size() <= i or data.blocked[i] == 0:
			continue
		var c := data.index_cell(i)
		var low := minf(
			minf(data.heights[c.y * n + c.x], data.heights[c.y * n + c.x + 1]),
			minf(data.heights[(c.y + 1) * n + c.x], data.heights[(c.y + 1) * n + c.x + 1]))
		var centre := data.cell_center(c)
		var v := _pick(variants, rng)
		var s := rng.randf_range(0.95, 1.15)
		var sy := s * (rng.randf_range(0.85, 1.35) if variants[v].fit == "foot" else 1.0)
		placements.append([v, Vector3(centre.x, low - Tuning.MAP_OBSTACLE_SINK, centre.y),
			rng.randf() * TAU, Vector3(s, sy, s)])
	_scatter(root, "Obstacles", variants, placements, data.cell_size)


## The closed border: `Tuning.MAP_BORDER_RINGS` rings of trees on the apron,
## just outside the playable grid, thinning out with distance.
static func _build_border(data: TerrainData, root: Node3D, rng: RandomNumberGenerator) -> void:
	var variants: Array = ArtManifest.BORDER
	if variants.is_empty():
		return
	var g := data.grid_size
	var placements: Array = []
	for r in range(1, Tuning.MAP_BORDER_RINGS + 1):
		var keep := 1.0 - (r - 1) * Tuning.MAP_BORDER_THINNING
		for z in range(-r, g + r):
			for x in range(-r, g + r):
				if x != -r and x != g - 1 + r and z != -r and z != g - 1 + r:
					continue  # not on ring r
				var c := Vector2i(x, z)
				if rng.randf() > keep:
					continue
				var p := data.cell_center(c) + Vector2(rng.randf_range(-0.3, 0.3),
					rng.randf_range(-0.3, 0.3)) * data.cell_size
				var s := rng.randf_range(0.85, 1.2)
				placements.append([_pick(variants, rng),
					Vector3(p.x, data.height_at(p.x, p.y) - 2.0, p.y), rng.randf() * TAU,
					Vector3(s, s, s)])
	_scatter(root, "Border", variants, placements, data.cell_size)


## Walk-through ground cover on free cells (grass, clover, flowers,
## mushrooms), kept off the gate ring so the ring stays readable.
static func _build_dressing(data: TerrainData, root: Node3D, rng: RandomNumberGenerator) -> void:
	var variants: Array = ArtManifest.DRESSING
	if variants.is_empty():
		return
	var gate_w := data.cell_center(data.gate_cell)
	var placements: Array = []
	for i in data.cell_count():
		if data.blocked.size() > i and data.blocked[i] != 0:
			continue
		var c := data.index_cell(i)
		var count := 0
		var roll := rng.randf()
		if roll < Tuning.MAP_DRESSING_PER_CELL * 0.35:
			count = 2
		elif roll < Tuning.MAP_DRESSING_PER_CELL:
			count = 1
		for _k in count:
			var p := data.cell_center(c) + Vector2(rng.randf_range(-0.45, 0.45),
				rng.randf_range(-0.45, 0.45)) * data.cell_size
			if p.distance_to(gate_w) < Tuning.GATE_RADIUS * 1.15:
				continue
			var s := rng.randf_range(0.8, 1.25)
			placements.append([_pick(variants, rng),
				Vector3(p.x, data.height_at(p.x, p.y), p.y), rng.randf() * TAU,
				Vector3(s, s, s)])
	_scatter(root, "Dressing", variants, placements, data.cell_size)


## Weighted pick of a variant index.
static func _pick(variants: Array, rng: RandomNumberGenerator) -> int:
	var total := 0.0
	for v in variants:
		total += float(v.weight)
	var r := rng.randf() * total
	for i in variants.size():
		r -= float(variants[i].weight)
		if r <= 0.0:
			return i
	return variants.size() - 1


## Bake `placements` ([variant index, anchor, yaw, scale]) into ScatterFields
## under a `group` node: one field per (variant, mesh of that variant). Each
## variant is fitted once (`ArtFit`: footprint or height in cells), centred on
## its anchor, feet on the ground.
static func _scatter(root: Node3D, group: String, variants: Array, placements: Array,
		cell: float) -> void:
	var node := Node3D.new()
	node.name = group
	_add(node, root, root)
	var fits: Array = []
	for v in variants:
		var scene: PackedScene = load(v.source)
		var inst := scene.instantiate()
		var box := ArtFit.aabb_of(inst)
		var fit := ArtFit.ground_transform(box, ArtFit.scale_for(box, v.fit, v.size * cell), 0.0)
		var locals: Array = []
		for pair in ArtFit.meshes_of(inst):
			locals.append(pair[1])
		inst.free()
		fits.append({"fit": fit, "locals": locals})
	var fields := {}  # "v:k" -> ScatterField
	for p in placements:
		var vi: int = p[0]
		var place := Transform3D(Basis(Vector3.UP, p[2]).scaled(p[3]), p[1])
		var locals: Array = fits[vi].locals
		for k in locals.size():
			var key := "%d:%d" % [vi, k]
			if not fields.has(key):
				var f := ScatterField.new()
				f.name = "%s_%d" % [String(variants[vi].source).get_file().get_basename(), k]
				f.source = variants[vi].source
				f.mesh_index = k
				f.sway = float(variants[vi].get("sway", 0.0))
				fields[key] = f
			var field: ScatterField = fields[key]
			field.transforms.append(place * fits[vi].fit * (locals[k] as Transform3D))
			field.anchors.append(p[1])
	var keys := fields.keys()
	keys.sort()
	for key in keys:
		_add(fields[key], node, root)


static func _add(child: Node, parent: Node, owner: Node) -> void:
	parent.add_child(child)
	child.owner = owner
