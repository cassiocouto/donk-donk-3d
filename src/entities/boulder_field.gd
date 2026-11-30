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
	# Own copy, so two live instances of the same terrain scene don't share a
	# buffer (and so we never write into the saved resource).
	multimesh = multimesh.duplicate()
	multimesh.instance_count = 0  # the format can only change while empty
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
