@tool
extends EditorScript
## Editor entry point for the terrain/map generator.
##
## Open this file and choose File > Run (Ctrl+Shift+X) to (re)generate all
## terrain variants. Idempotent; the editor rescans afterwards.
##
## Headless equivalent:
##   godot --headless --script res://tools/gen_map_headless.gd


func _run() -> void:
	MapGen.generate_all()
	var fs := EditorInterface.get_resource_filesystem()
	if fs:
		fs.scan()
	print("[map] editor filesystem rescan requested.")
