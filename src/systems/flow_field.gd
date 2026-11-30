extends RefCounted
class_name FlowField
## A BFS "flow field" over the terrain's free cells, pointing every cell at a
## target (the player's cell).
##
## `rebuild(target)` floods 4-neighbour BFS distances out from the target over
## free cells. A cell's next step is then the neighbour (8-way, never cutting a
## boulder corner) with the smallest distance — always strictly smaller, so
## following next steps from any free cell is guaranteed to arrive at the target
## (tests/smoke_flow proves it on every map). Next steps are computed lazily and
## cached until the next rebuild, so a rebuild is one BFS and nothing else.
##
## One field serves the whole horde: 220 enemies cost 220 array lookups instead
## of 220 path searches.

## Neighbour offsets: orthogonals first so they win distance ties.
const DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
]
const NEXT_UNKNOWN := -2

## How many times the field was re-flooded (debug overlay).
var rebuilds: int = 0
var terrain: TerrainData
## The cell the field currently flows toward ((-1,-1) before the first build).
var target: Vector2i = Vector2i(-1, -1)

var _g: int = 0
var _free: PackedByteArray      # 1 = walkable cell
var _dist: PackedInt32Array     # BFS steps to target, -1 = unreachable/blocked
var _next: PackedInt32Array     # cached next cell index; NEXT_UNKNOWN until asked
var _queue: PackedInt32Array


func _init(t: TerrainData) -> void:
	terrain = t
	_g = t.grid_size
	var n := _g * _g
	_free.resize(n)
	for i in n:
		_free[i] = 0 if t.is_blocked_cell(t.index_cell(i)) else 1
	_dist.resize(n)
	_dist.fill(-1)
	_next.resize(n)
	_next.fill(NEXT_UNKNOWN)
	_queue.resize(n)


## Re-flood the field toward `target_cell`. A blocked/out-of-bounds target
## leaves every distance at -1 (callers fall back to a straight chase).
func rebuild(target_cell: Vector2i) -> void:
	rebuilds += 1
	target = target_cell
	_dist.fill(-1)
	_next.fill(NEXT_UNKNOWN)
	if not terrain.in_bounds(target_cell):
		return
	var t := target_cell.y * _g + target_cell.x
	if _free[t] == 0:
		return
	var g := _g
	var head := 0
	var tail := 1
	_queue[0] = t
	_dist[t] = 0
	while head < tail:
		var i := _queue[head]
		head += 1
		var x := i % g
		var nd := _dist[i] + 1
		# Inline 4-neighbour expansion (this is the hot loop).
		if x + 1 < g and _free[i + 1] == 1 and _dist[i + 1] < 0:
			_dist[i + 1] = nd
			_queue[tail] = i + 1
			tail += 1
		if x > 0 and _free[i - 1] == 1 and _dist[i - 1] < 0:
			_dist[i - 1] = nd
			_queue[tail] = i - 1
			tail += 1
		if i + g < g * g and _free[i + g] == 1 and _dist[i + g] < 0:
			_dist[i + g] = nd
			_queue[tail] = i + g
			tail += 1
		if i - g >= 0 and _free[i - g] == 1 and _dist[i - g] < 0:
			_dist[i - g] = nd
			_queue[tail] = i - g
			tail += 1


## BFS steps from `c` to the target (-1 = blocked or unreachable).
func distance(c: Vector2i) -> int:
	if not terrain.in_bounds(c):
		return -1
	return _dist[c.y * _g + c.x]


## The cell to step into from `c` to approach the target. Returns `c` itself at
## the target or where the field has no answer (blocked / unreachable).
func next_cell(c: Vector2i) -> Vector2i:
	if not terrain.in_bounds(c):
		return c
	var i := c.y * _g + c.x
	var cached := _next[i]
	if cached == NEXT_UNKNOWN:
		cached = _compute_next(c, i)
		_next[i] = cached
	return c if cached < 0 else Vector2i(cached % _g, cached / _g)


func _compute_next(c: Vector2i, i: int) -> int:
	var d := _dist[i]
	if d <= 0:
		return -1
	var best := -1
	var best_d := d
	for k in DIRS.size():
		var o := DIRS[k]
		var n := c + o
		if n.x < 0 or n.y < 0 or n.x >= _g or n.y >= _g:
			continue
		var j := n.y * _g + n.x
		var dj := _dist[j]
		if dj < 0 or dj >= best_d:
			continue
		# Diagonals only when both side cells are free (no squeezing past a
		# boulder corner).
		if k >= 4 and (_free[c.y * _g + n.x] == 0 or _free[n.y * _g + c.x] == 0):
			continue
		best = j
		best_d = dj
	return best


## Unit XZ direction for something standing at world `pos`: toward the centre
## of its cell's next step. ZERO at the target or where the field can't help.
func direction_at(pos: Vector2) -> Vector2:
	var c := terrain.cell_at(pos.x, pos.y)
	var n := next_cell(c)
	if n == c:
		return Vector2.ZERO
	var to := terrain.cell_center(n) - pos
	return to.normalized() if to.length_squared() > 0.0001 else Vector2.ZERO
