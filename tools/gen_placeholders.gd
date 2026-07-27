@tool
extends EditorScript
## Editor entry point for the placeholder generator.
##
## In the Godot editor: open this file and choose File > Run (Ctrl+Shift+X),
## or attach it to a tool button. It regenerates EVERY placeholder asset and is
## safe to re-run (idempotent). Afterwards the editor rescans the filesystem and
## re-imports the new textures/scenes automatically.
##
## For a one-command headless run, use instead:
##   godot --headless --script res://tools/gen_headless.gd


func _run() -> void:
	PlaceholderGen.generate_all()
	# Ask the editor to pick up the freshly written files.
	var fs := EditorInterface.get_resource_filesystem()
	if fs:
		fs.scan()
	print("[gen] editor filesystem rescan requested.")
