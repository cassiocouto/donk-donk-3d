extends MultiMeshInstance3D
class_name BoulderField
## Draws every boulder of a terrain variant as ONE MultiMesh (one draw call).
##
## Why the transforms live in `transforms` instead of the MultiMesh itself:
## a MultiMesh keeps its per-instance buffer in the RenderingServer, and the
## headless dummy renderer the generator runs on (GPU-free, see AGENTS.md)
## silently drops it — a MultiMesh saved headless comes back with every
## instance missing. So `tools/map_gen.gd` stores the transforms here as plain
## data, and this node pushes them into the MultiMesh when it enters a real
## scene tree.

## One transform per boulder (per blocked terrain cell).
@export var transforms: Array[Transform3D] = []


func _ready() -> void:
	if multimesh == null:
		return
	# A fresh MultiMesh (not a duplicate: copying the saved one would also copy
	# its stale, empty buffer, which Godot rejects for a non-zero count). Being
	# our own, two live instances of a terrain never share a buffer and the
	# saved resource is never written to.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = multimesh.mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	multimesh = mm
