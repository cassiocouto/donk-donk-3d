extends RefCounted
class_name ArtFit
## Sizing helpers to fit vendored models to world units (the generators fit
## models with them; ScatterField reads the same mesh order at runtime).
## GPU-free: works from mesh AABBs only, so it runs headless in CI.


## Every visible mesh under `root` with its transform relative to `root`
## (contact shadows excluded). Pairs of [MeshInstance3D, Transform3D].
static func meshes_of(root: Node) -> Array:
	var out: Array = []
	_collect(root, Transform3D.IDENTITY, out, true)
	return out


static func _collect(n: Node, xf: Transform3D, out: Array, is_root: bool) -> void:
	var x := xf
	if n is Node3D and not is_root:
		x = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh and n.name != "Shadow":
		out.append([n, x])
	for c in n.get_children():
		_collect(c, x, out, false)


## Bounding box of `root`'s meshes in `root`'s own space.
static func aabb_of(root: Node) -> AABB:
	var box := AABB()
	var first := true
	for pair in meshes_of(root):
		var a: AABB = (pair[1] as Transform3D) * (pair[0] as MeshInstance3D).mesh.get_aabb()
		box = a if first else box.merge(a)
		first = false
	return box


## Uniform scale that makes `box` `size` world units tall ("height") or wide
## across its larger horizontal side ("foot").
static func scale_for(box: AABB, fit: String, size: float) -> float:
	var extent := box.size.y if fit == "height" else maxf(box.size.x, box.size.z)
	return size / maxf(extent, 0.0001)


## Transform that scales `box` by `s`, turns it by `yaw` and puts its lowest
## point at y = 0. `center` also moves its x/z centre onto the origin — right
## for props, wrong for rigged characters, whose authored origin is between
## the feet (their bind-pose box is skewed by arms and gear).
static func ground_transform(box: AABB, s: float, yaw: float, center: bool = true) -> Transform3D:
	var c := box.get_center() if center else Vector3.ZERO
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)
	var offset := basis * Vector3(-c.x, -box.position.y, -c.z)
	return Transform3D(basis, offset)
