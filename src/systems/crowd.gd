extends RefCounted
class_name Crowd
## Cheap separation for the horde so blobs spread out instead of stacking.
##
## A spatial hash of enemies in buckets one separation-radius wide, rebuilt at
## most once per physics frame (lazily, by whichever enemy asks first — so the
## result doesn't depend on node processing order). Each query scans only the
## 3×3 buckets around the asker and stops after
## `Tuning.ENEMY_SEPARATION_MAX_NEIGHBOURS` pushes.

var _buckets: Dictionary = {}  # Vector2i -> Array[Node3D]
var _frame: int = -1
var _bucket: float = Tuning.ENEMY_SEPARATION_RADIUS


## Re-bucket the children of `root` if this physics frame hasn't been bucketed
## yet (cheap no-op on every later call in the same frame).
func refresh(root: Node) -> void:
	var f := Engine.get_physics_frames()
	if f == _frame:
		return
	_frame = f
	_buckets.clear()
	for m in root.get_children():
		var n := m as Node3D
		if n == null:
			continue
		var k := _key(n.global_position)
		if _buckets.has(k):
			_buckets[k].append(n)
		else:
			_buckets[k] = [n]


## Separation velocity (XZ, world units/sec) pushing `who` away from neighbours
## closer than ENEMY_SEPARATION_RADIUS, stronger the closer they are.
func push(who: Node3D) -> Vector3:
	var r := Tuning.ENEMY_SEPARATION_RADIUS
	var p := who.global_position
	var k := _key(p)
	var force := Vector3.ZERO
	var used := 0
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var list: Array = _buckets.get(k + Vector2i(dx, dz), [])
			for other in list:
				if other == who:
					continue
				var away: Vector3 = p - (other as Node3D).global_position
				away.y = 0.0
				var d := away.length()
				if d >= r:
					continue
				var dir: Vector3
				if d < 0.001:
					# Exactly stacked: split along a stable per-pair direction
					# (the sign flips with order, so the two separate).
					var pair := absi(who.get_instance_id() - other.get_instance_id())
					var a := float(pair % 628) * 0.01
					dir = Vector3(cos(a), 0.0, sin(a))
					if who.get_instance_id() < other.get_instance_id():
						dir = -dir
				else:
					dir = away / d
				force += dir * (1.0 - d / r)
				used += 1
				if used >= Tuning.ENEMY_SEPARATION_MAX_NEIGHBOURS:
					return force * Tuning.ENEMY_SEPARATION_STRENGTH
	return force * Tuning.ENEMY_SEPARATION_STRENGTH


func _key(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / _bucket), floori(p.z / _bucket))
