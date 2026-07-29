extends Node
## Headless reachability test for the generated terrain maps.
##
## INDEPENDENTLY re-verifies (its own BFS, not the generator's) that every
## terrain variant is fully reachable — no unreachable or trappable zones — that
## no adjacent step exceeds the walkable limit, and that the terrain actually has
## relief (highs and lows). Run:
##   godot --headless res://tests/smoke_map.tscn
##
## Prints "MAP PASS" / "MAP FAIL" and sets the exit code.

var _fails: Array[String] = []


func _ready() -> void:
	_run()


func _check(name: String, cond: bool) -> void:
	print(("  ok  " if cond else "  FAIL ") + name)
	if not cond:
		_fails.append(name)


func _run() -> void:
	for i in Maps.COUNT:
		_verify_variant(i)
	print("MAP ", "PASS" if _fails.is_empty() else "FAIL " + str(_fails))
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

	# 4) The visual scene instantiates.
	var scene: PackedScene = load(Maps.scene_path(i))
	var ok_scene := scene != null
	if ok_scene:
		var inst := scene.instantiate()
		ok_scene = inst.get_node_or_null("Mesh") != null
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
