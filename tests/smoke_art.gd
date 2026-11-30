extends Node
## Headless test for the art pipeline: every stable asset path loads and
## exposes what game code expects, whether it holds a placeholder or vendored
## real art — this is what catches a broken drop-in. Run:
##   godot --headless res://tests/smoke_art.tscn
##
## Prints "ART PASS" / "ART FAIL" and sets the exit code.

const VENDOR := "res://assets/vendor/"

var _fails: Array[String] = []


func _ready() -> void:
	SaveState.use_file("user://smoke_art_save.cfg")
	_run()


func _check(name: String, cond: bool) -> void:
	print(("  ok  " if cond else "  FAIL ") + name)
	if not cond:
		_fails.append(name)


func _run() -> void:
	# 1) Every fighter: model loads, idles and walks (by role), has a shadow.
	for def in Roster.all():
		var model := _instance(def.model_path())
		_check("%s model loads" % def.id, model != null)
		if model == null:
			continue
		var anim := ModelAnim.new(model)
		_check("%s has idle + walk" % def.id, anim.has("idle") and anim.has("walk"))
		_check("%s has a Shadow" % def.id, model.get_node_or_null("Shadow") != null)
		_check("%s portrait loads" % def.id, load(def.portrait_path()) is Texture2D)
		model.free()

	# 2) The enemy walks.
	var blob := _instance("res://assets/enemies/blob.tscn")
	_check("enemy model loads and walks", blob != null and ModelAnim.new(blob).has("walk"))
	if blob:
		blob.free()

	# 3) Every real-art wrapper: instances its vendored model, fitted to the
	#    manifest height, and every mapped role names a real clip.
	for path in ArtManifest.MODELS:
		var spec: Dictionary = ArtManifest.MODELS[path]
		var w := _instance(path)
		_check("%s wrapper loads" % path, w != null)
		if w == null:
			continue
		var model := w.get_node_or_null("Model")
		_check("%s wraps %s" % [path, spec.source],
			model != null and model.scene_file_path == spec.source)
		var h := ArtFit.aabb_of(w).size.y
		_check("%s is ~%d units tall (%.1f)" % [path, spec.height, h],
			absf(h - spec.height) < spec.height * 0.1)
		var anim := ModelAnim.new(w)
		for role in spec.get("anims", {}):
			_check("%s plays %s" % [path, role], anim.has(role))
		w.free()

	# 4) Map art: every vendored source the generators bake in has a mesh.
	var sources: Array = [ArtManifest.GATE_FRAME.source]
	if not ArtManifest.GATE_RUINS.is_empty():
		sources.append(ArtManifest.GATE_RUINS.source)
	for list in [ArtManifest.OBSTACLES, ArtManifest.BORDER, ArtManifest.DRESSING]:
		for e in list:
			sources.append(e.source)
	for src in sources:
		var n := _instance(src)
		_check("%s has a mesh" % src, n != null and not ArtFit.meshes_of(n).is_empty())
		if n:
			n.free()

	# 5) Hygiene: every vendored model is used, every pack ships its licence.
	var used := {}
	for src in sources:
		used[src] = true
	for path in ArtManifest.MODELS:
		used[ArtManifest.MODELS[path].source] = true
	for f in _files(VENDOR, ".glb"):
		_check("%s is referenced by the manifest" % f, used.has(f))
	for pack in DirAccess.get_directories_at(VENDOR):
		_check("%s has LICENSE.txt" % pack, FileAccess.file_exists(VENDOR + pack + "/LICENSE.txt"))
	for path in ArtManifest.KEEP:
		_check("kept file %s exists" % path, ResourceLoader.exists(path))

	# 6) The gate keeps the node names Gate drives.
	var gate := _instance("res://assets/props/gate.tscn")
	for n in ["Frame", "Portal", "Door", "Ring"]:
		_check("gate has %s" % n, gate != null and gate.get_node_or_null(n) != null)
	if gate:
		gate.free()

	_finish()


func _instance(path: String) -> Node:
	var scene := load(path) as PackedScene
	return scene.instantiate() if scene else null


## Every file under `dir` (recursive) ending in `ext`.
func _files(dir: String, ext: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(ext):
			out.append(dir + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir + d + "/", ext))
	return out


func _finish() -> void:
	SaveState.delete_file()
	if _fails.is_empty():
		print("ART PASS")
		get_tree().quit(0)
	else:
		print("ART FAIL: ", _fails)
		get_tree().quit(1)
