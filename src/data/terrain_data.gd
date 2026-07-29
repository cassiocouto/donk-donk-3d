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
