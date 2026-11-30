extends Node
## Headless reachability test for the generated terrain maps.
##
## INDEPENDENTLY re-verifies (its own BFS, not the generator's) that every
## terrain variant is fully reachable — no unreachable or trappable zones — that
## no adjacent step exceeds the walkable limit, and that the terrain actually has
## relief (highs and lows). It also re-verifies the boulder mask with its own
## cell BFS: start/gate are free, every free cell is connected, the gate is the
## farthest gate-capable free cell, and a start->gate corridor at least
## Tuning.MAP_MIN_PATH_WIDTH cells wide exists. Run:
##   godot --headless res://tests/smoke_map.tscn
##
## Prints "MAP PASS" / "MAP FAIL" and sets the exit code.

var _fails: Array[String] = []


func _ready() -> void:
	# Never touch the player's real save file.
	SaveState.use_file("user://smoke_map_save.cfg")
	_run()


func _check(name: String, cond: bool) -> void:
	print(("  ok  " if cond else "  FAIL ") + name)
	if not cond:
		_fails.append(name)


func _run() -> void:
	for i in Maps.COUNT:
		_verify_variant(i)
	print("MAP ", "PASS" if _fails.is_empty() else "FAIL " + str(_fails))
	SaveState.delete_file()
	get_tree().quit(0 if _fails.is_empty() else 1)


func _verify_variant(i: int) -> void:
	var data: TerrainData = load(Maps.data_path(i))
	if data == null:
		_check("variant %d loads" % i, false)
		return
	var n := data.verts_per_side()
	var h := data.heights
	_check("variant %d heightmap sized" % i, h.size() == n * n)

	# 1) No adjacent step exceeds the walkable limit (guarantees a walkable surface).
	var climb := data.max_step + 0.05
	var max_slope := 0.0
	for z in n:
		for x in n:
			var idx := z * n + x
			if x + 1 < n:
				max_slope = maxf(max_slope, absf(h[idx + 1] - h[idx]))
			if z + 1 < n:
				max_slope = maxf(max_slope, absf(h[idx + n] - h[idx]))
	_check("variant %d max slope %.2f <= step %.2f" % [i, max_slope, climb],
		max_slope <= climb)

	# 2) Flood-fill reachability from several starts — every cell must be reachable
	#    from every start (no unreachable pockets, no one-way traps).
	var total := n * n
	for start in [n / 2 * n + n / 2, 0, total - 1, n - 1]:
		var reached := _flood(h, n, start, climb)
		_check("variant %d 100%% reachable from cell %d (%d/%d)" % [i, start, reached, total],
			reached == total)

	# 3) Real relief: it must have both highs and lows, not a flat plane.
	var relief := data.max_height - data.min_height
	_check("variant %d has relief (%.1f units)" % [i, relief], relief > 80.0)

	# 4) Obstacles: mask, start/gate, connectivity, wide start->gate path.
	_verify_obstacles(i, data)

	# 5) The visual scene instantiates (with its boulders).
	var scene: PackedScene = load(Maps.scene_path(i))
	var ok_scene := scene != null
	if ok_scene:
		var inst := scene.instantiate()
		ok_scene = inst.get_node_or_null("Mesh") != null
		# Check the saved transforms, not the MultiMesh buffer: the headless
		# dummy renderer drops MultiMesh instance data (ScatterField restores
		# it at runtime), which once shipped maps with invisible boulders.
		var obstacles := inst.get_node_or_null("Obstacles")
		var nb := _count_blocked(data)
		var placed := 0
		var off_cell := 0
		if obstacles:
			for f in obstacles.get_children():
				var field := f as ScatterField
				if field == null or field.mesh_index != 0:
					continue  # count each model once (its first mesh)
				placed += field.transforms.size()
				for a in field.anchors:
					if not data.is_blocked_at(a.x, a.z):
						off_cell += 1
		_check("variant %d one obstacle per blocked cell (%d/%d)" % [i, placed, nb],
			placed == nb)
		_check("variant %d obstacles stand on blocked cells" % i, off_cell == 0)
		var border := inst.get_node_or_null("Border")
		var inside := 0
		var trees := 0
		if border:
			for f in border.get_children():
				for a in (f as ScatterField).anchors:
					trees += 1
					if absf(a.x) < Tuning.ARENA_HALF_SIZE and absf(a.z) < Tuning.ARENA_HALF_SIZE:
						inside += 1
		_check("variant %d border forest stays outside the arena (%d trees)" % [i, trees],
			trees > 0 and inside == 0)
		inst.free()
	_check("variant %d scene instantiates" % i, ok_scene)


## Iterative flood-fill; a step to a neighbour is allowed when the height
## difference is within `climb`. Returns how many cells are reachable from `start`.
func _flood(h: PackedFloat32Array, n: int, start: int, climb: float) -> int:
	var visited := PackedByteArray()
	visited.resize(n * n)
	var stack: Array[int] = [start]
	visited[start] = 1
	var count := 1
	while not stack.is_empty():
		var idx: int = stack.pop_back()
		var x := idx % n
		var z := idx / n
		var nbs: Array[int] = []
		if x > 0:
			nbs.append(idx - 1)
		if x + 1 < n:
			nbs.append(idx + 1)
		if z > 0:
			nbs.append(idx - n)
		if z + 1 < n:
			nbs.append(idx + n)
		for nb in nbs:
			if visited[nb] == 0 and absf(h[nb] - h[idx]) <= climb:
				visited[nb] = 1
				count += 1
				stack.push_back(nb)
	return count


# ---------------------------------------------------------------------------
# Obstacle mask (independent of tools/map_gen.gd)
# ---------------------------------------------------------------------------

func _verify_obstacles(i: int, data: TerrainData) -> void:
	var g := data.grid_size
	var b := data.blocked
	_check("variant %d mask sized (%d cells)" % [i, b.size()], b.size() == g * g)
	if b.size() != g * g:
		return
	var nb := _count_blocked(data)
	_check("variant %d has obstacles (%d blocked)" % [i, nb], nb > g * g / 20)
	# Density tiers: each tier reaches (most of) its target coverage.
	_check("variant %d tier %d matches Maps (%d)" % [i, data.density_tier, Maps.tier_of(i)],
		data.density_tier == Maps.tier_of(i))
	var want: float = Tuning.MAP_DENSITY_TIERS[data.density_tier] * g * g
	_check("variant %d coverage %d near tier target %d" % [i, nb, int(want)],
		nb >= want * 0.9)
	_check("variant %d start free" % i, _free(b, g, data.start_cell))
	_check("variant %d gate free" % i, _free(b, g, data.gate_cell))
	_check("variant %d gate footprint clear" % i,
		_square_free(b, g, data.gate_cell, Tuning.MAP_GATE_CLEAR))

	# Every free cell connected: BFS from the start AND from the gate reach all.
	var free_total := g * g - nb
	var from_start := _cell_bfs(b, g, data.start_cell, 0)
	var from_gate := _cell_bfs(b, g, data.gate_cell, 0)
	_check("variant %d all %d free cells connected (from start)" % [i, free_total],
		_reached(from_start) == free_total)
	_check("variant %d all free cells connected (from gate)" % i,
		_reached(from_gate) == free_total)

	# The gate is the farthest free cell (BFS) among cells that can host it:
	# free footprint and MAP_GATE_EDGE_MARGIN cells off the border.
	var m := Tuning.MAP_GATE_EDGE_MARGIN
	var gc := data.gate_cell
	_check("variant %d gate %s keeps %d cells off the border" % [i, gc, m],
		gc.x >= m and gc.y >= m and gc.x < g - m and gc.y < g - m)
	var best := -1
	for idx in g * g:
		var c := Vector2i(idx % g, idx / g)
		if c.x < m or c.y < m or c.x >= g - m or c.y >= g - m:
			continue
		if from_start[idx] > best and _square_free(b, g, c, Tuning.MAP_GATE_CLEAR):
			best = from_start[idx]
	var gd := from_start[data.gate_cell.y * g + data.gate_cell.x]
	_check("variant %d gate is farthest gate-capable cell (%d == %d)" % [i, gd, best],
		gd == best and gd == data.gate_distance and gd > g / 2)

	# A corridor >= MAP_MIN_PATH_WIDTH wide: BFS over cells whose whole
	# width×width square is free must reach the gate from the start.
	var r := (Tuning.MAP_MIN_PATH_WIDTH - 1) / 2
	var wide := _cell_bfs(b, g, data.start_cell, r)
	_check("variant %d %d-wide path start->gate" % [i, Tuning.MAP_MIN_PATH_WIDTH],
		wide[data.gate_cell.y * g + data.gate_cell.x] >= 0)


func _count_blocked(data: TerrainData) -> int:
	var n := 0
	for v in data.blocked:
		if v != 0:
			n += 1
	return n


func _free(b: PackedByteArray, g: int, c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < g and c.y < g and b[c.y * g + c.x] == 0


func _square_free(b: PackedByteArray, g: int, c: Vector2i, r: int) -> bool:
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if not _free(b, g, c + Vector2i(dx, dz)):
				return false
	return true


## BFS over free cells; with r > 0 a cell only counts if its (2r+1)^2 square
## is free (erosion). Returns per-cell distance, -1 = unreached.
func _cell_bfs(b: PackedByteArray, g: int, start: Vector2i, r: int) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(g * g)
	dist.fill(-1)
	if not _square_free(b, g, start, r):
		return dist
	var queue: Array[Vector2i] = [start]
	dist[start.y * g + start.x] = 0
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if _square_free(b, g, n, r) and dist[n.y * g + n.x] < 0:
				dist[n.y * g + n.x] = dist[c.y * g + c.x] + 1
				queue.append(n)
	return dist


func _reached(dist: PackedInt32Array) -> int:
	var n := 0
	for d in dist:
		if d >= 0:
			n += 1
	return n
