extends MultiMeshInstance3D
class_name ScatterField
## Many copies of one mesh as ONE MultiMesh (one draw call): the boulders and
## trees on blocked cells, the border forest, the grass. `tools/map_gen.gd`
## writes one field per (model, mesh) pair into each terrain scene.
##
## Why the mesh and transforms are stored as plain data and the MultiMesh is
## built here at runtime:
##   * the headless dummy renderer the generator runs on (GPU-free, see
##     AGENTS.md) silently drops a MultiMesh's per-instance buffer, so a field
##     saved headless would come back with every instance missing;
##   * the mesh lives inside a vendored model (`source`); referencing it from
##     the terrain scene would copy it into every map. So the field names the
##     source scene + which of its meshes (`mesh_index`, in `ArtFit.meshes_of`
##     order) and fetches it once per run (cached).

## Scene the mesh comes from (a vendored .glb or a generated placeholder).
@export var source: String = ""
## Which mesh of `source`, in `ArtFit.meshes_of` order.
@export var mesh_index: int = 0
## One transform per instance; already includes the mesh's own transform
## inside `source`, the fit scale and the placement.
@export var transforms: Array[Transform3D] = []
## Where each instance stands (bottom centre), for tests and tools.
@export var anchors: PackedVector3Array = PackedVector3Array()
## Wind sway strength (0 = still). See `_sway_material`.
@export var sway: float = 0.0

## source -> Array of [Mesh, Material override or null].
static var _cache: Dictionary = {}
static var _sway_shader: Shader


func _ready() -> void:
	var mesh := _source_mesh()
	if mesh == null:
		return
	# A fresh MultiMesh (not a duplicate: copying a saved one would also copy
	# its stale, empty buffer). Each live field owns its own buffer.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	multimesh = mm


func _source_mesh() -> Mesh:
	if source.is_empty():
		return multimesh.mesh if multimesh else null
	if not _cache.has(source):
		var list: Array = []
		var scene := load(source) as PackedScene
		if scene:
			var inst := scene.instantiate()
			for pair in ArtFit.meshes_of(inst):
				var mi := pair[0] as MeshInstance3D
				list.append([mi.mesh, mi.material_override])
			inst.free()
		_cache[source] = list
	var entries: Array = _cache[source]
	if mesh_index >= entries.size():
		push_warning("ScatterField: %s has no mesh #%d" % [source, mesh_index])
		return null
	var mesh: Mesh = entries[mesh_index][0]
	if entries[mesh_index][1] != null:
		material_override = entries[mesh_index][1]
	if sway > 0.0:
		mesh = _sway_mesh(mesh)
	return mesh


## Tint every surface (multiplies albedo by `tint`); used per stage.
func apply_tint(tint: Color) -> void:
	if multimesh == null or multimesh.mesh == null:
		return
	if material_override is StandardMaterial3D:
		var m := material_override.duplicate() as StandardMaterial3D
		m.albedo_color *= tint
		material_override = m
		return
	var mesh := multimesh.mesh.duplicate() as Mesh
	for s in mesh.get_surface_count():
		var mat := mesh.surface_get_material(s)
		if mat is StandardMaterial3D:
			var m := mat.duplicate() as StandardMaterial3D
			m.albedo_color *= tint
			mesh.surface_set_material(s, m)
		elif mat is ShaderMaterial:
			var m := mat.duplicate() as ShaderMaterial
			m.set_shader_parameter("albedo", (m.get_shader_parameter("albedo") as Color) * tint)
			mesh.surface_set_material(s, m)
	multimesh.mesh = mesh


## A copy of `mesh` whose StandardMaterial3D surfaces bend in the wind: the
## same albedo/texture/alpha-scissor, plus a vertex sway that grows with height.
func _sway_mesh(mesh: Mesh) -> Mesh:
	var out := mesh.duplicate() as Mesh
	for s in out.get_surface_count():
		var mat := out.surface_get_material(s) as StandardMaterial3D
		if mat == null:
			continue
		out.surface_set_material(s, _sway_material(mat))
	return out


func _sway_material(src: StandardMaterial3D) -> ShaderMaterial:
	if _sway_shader == null:
		_sway_shader = load("res://src/shaders/sway.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _sway_shader
	m.set_shader_parameter("albedo", src.albedo_color)
	m.set_shader_parameter("albedo_texture", src.albedo_texture)
	m.set_shader_parameter("use_texture", src.albedo_texture != null)
	m.set_shader_parameter("alpha_scissor", src.alpha_scissor_threshold
		if src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else 0.0)
	m.set_shader_parameter("strength", sway * Tuning.SWAY_STRENGTH)
	m.set_shader_parameter("speed", Tuning.SWAY_SPEED)
	return m
