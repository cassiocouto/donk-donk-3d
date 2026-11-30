extends Resource
class_name TerrainData
## A sampleable heightmap for one terrain variant.
##
## Pure data: a square grid of heights plus the metadata needed to map world
## XZ <-> grid and to sample the surface height at any point. Produced by
## `tools/map_gen.gd` and consumed at runtime so entities can snap to the
## surface. The grid is guaranteed **slope-limited** (every neighbour differs by
## at most `max_step`), which makes the whole surface one connected, walkable
## manifold — no unreachable or trappable zones. `connected` records the
## generator's BFS verification of that.
##
## On top of the heights sits a per-CELL obstacle mask (`blocked`, boulders).
## Nothing walks through a blocked cell; `resolve_move()` slides circles along
## them. The generator guarantees every free cell is connected to every other,
## and that a path at least `Tuning.MAP_MIN_PATH_WIDTH` cells wide joins
## `start_cell` (where the player spawns) to `gate_cell` (the stage's gate).

## Number of cells per side; the grid has (grid_size + 1) vertices per side.
@export var grid_size: int = 64

## World units per cell.
@export var cell_size: float = 28.125

## World XZ of the grid's (0,0) corner (min x, min z).
@export var origin: Vector2 = Vector2(-900, -900)

## Row-major heights, length (grid_size + 1)^2. heights[z * n + x].
@export var heights: PackedFloat32Array = PackedFloat32Array()

## Max allowed height difference between adjacent vertices (the walkable step).
@export var max_step: float = 16.0

@export var min_height: float = 0.0
@export var max_height: float = 0.0
@export var seed: int = 0

## Generator's BFS result: true means every cell is reachable from every other.
@export var connected: bool = true

## Row-major obstacle mask over CELLS, length grid_size^2 (blocked[z * g + x]).
## 1 = boulder (impassable), 0 = free. Empty means "no obstacles".
@export var blocked: PackedByteArray = PackedByteArray()

## Cell the player spawns in (always free, with a clear disc around it).
@export var start_cell: Vector2i = Vector2i(32, 32)

## Cell the stage gate stands in: the free cell farthest from `start_cell` by
## BFS distance that can host the gate's clear footprint.
@export var gate_cell: Vector2i = Vector2i(32, 32)

## BFS steps (4-neighbour, free cells) from start_cell to gate_cell.
@export var gate_distance: int = 0

## Generator's verification: a path >= MAP_MIN_PATH_WIDTH cells wide joins
## start_cell to gate_cell.
@export var wide_path: bool = true
## Boulder-density tier this map was generated for (see Maps / Tuning).
@export var density_tier: int = 0


func verts_per_side() -> int:
	return grid_size + 1


## Bilinearly-sampled surface height at world (wx, wz), clamped to the grid.
func height_at(wx: float, wz: float) -> float:
	var n := grid_size + 1
	if heights.size() < n * n:
		return 0.0
	var fx := (wx - origin.x) / cell_size
	var fz := (wz - origin.y) / cell_size
	fx = clampf(fx, 0.0, float(n - 1) - 0.0001)
	fz = clampf(fz, 0.0, float(n - 1) - 0.0001)
	var x0 := int(fx)
	var z0 := int(fz)
	var tx := fx - x0
	var tz := fz - z0
	var h00 := heights[z0 * n + x0]
	var h10 := heights[z0 * n + x0 + 1]
	var h01 := heights[(z0 + 1) * n + x0]
	var h11 := heights[(z0 + 1) * n + x0 + 1]
	var top := lerpf(h00, h10, tx)
	var bot := lerpf(h01, h11, tx)
	return lerpf(top, bot, tz)


## Approximate surface normal at world (wx, wz), from central differences.
func normal_at(wx: float, wz: float) -> Vector3:
	var e := cell_size
	var hx := height_at(wx + e, wz) - height_at(wx - e, wz)
	var hz := height_at(wx, wz + e) - height_at(wx, wz - e)
	return Vector3(-hx, 2.0 * e, -hz).normalized()


# ---------------------------------------------------------------------------
# Cells + obstacles
# ---------------------------------------------------------------------------

func cell_count() -> int:
	return grid_size * grid_size


func cell_index(c: Vector2i) -> int:
	return c.y * grid_size + c.x


func index_cell(i: int) -> Vector2i:
	return Vector2i(i % grid_size, i / grid_size)


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < grid_size and c.y < grid_size


## The cell containing world (wx, wz). May be out of bounds.
func cell_at(wx: float, wz: float) -> Vector2i:
	return Vector2i(floori((wx - origin.x) / cell_size), floori((wz - origin.y) / cell_size))


## World XZ of a cell's centre.
func cell_center(c: Vector2i) -> Vector2:
	return origin + (Vector2(c) + Vector2(0.5, 0.5)) * cell_size


## True for boulder cells AND for anything outside the grid.
func is_blocked_cell(c: Vector2i) -> bool:
	if not in_bounds(c):
		return true
	if blocked.is_empty():
		return false
	return blocked[c.y * grid_size + c.x] != 0


func is_blocked_at(wx: float, wz: float) -> bool:
	return is_blocked_cell(cell_at(wx, wz))


## Does a circle of radius `r` at world XZ `p` overlap any blocked cell?
func circle_blocked(p: Vector2, r: float) -> bool:
	var c0 := cell_at(p.x - r, p.y - r)
	var c1 := cell_at(p.x + r, p.y + r)
	for cz in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var c := Vector2i(cx, cz)
			if not is_blocked_cell(c):
				continue
			# Closest point of the cell's square to the circle centre.
			var lo := origin + Vector2(c) * cell_size
			var q := Vector2(
				clampf(p.x, lo.x, lo.x + cell_size), clampf(p.y, lo.y, lo.y + cell_size))
			if p.distance_squared_to(q) < r * r:
				return true
	return false


## Move a circle from `from` toward `to` without entering blocked cells.
## Axis-separated, so a blocked axis is dropped and the circle slides along the
## obstacle. A circle that already overlaps an obstacle (e.g. spawned on one) is
## allowed to move so it can never get stuck.
func resolve_move(from: Vector2, to: Vector2, r: float) -> Vector2:
	if blocked.is_empty() or circle_blocked(from, r):
		return to
	var out := from
	var try_x := Vector2(to.x, out.y)
	if not circle_blocked(try_x, r):
		out = try_x
	var try_z := Vector2(out.x, to.y)
	if not circle_blocked(try_z, r):
		out = try_z
	return out


## True when the straight segment a->b crosses no blocked cell (sampled at a
## quarter-cell step — plenty for line-of-sight decisions).
func segment_clear(a: Vector2, b: Vector2) -> bool:
	if blocked.is_empty():
		return true
	var step := cell_size * 0.25
	var n := maxi(1, ceili(a.distance_to(b) / step))
	for i in n + 1:
		var p := a.lerp(b, float(i) / float(n))
		if is_blocked_at(p.x, p.y):
			return false
	return true
