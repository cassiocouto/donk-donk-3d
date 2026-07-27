extends SceneTree
## Headless entry point for the placeholder generator.
##
## Run from a terminal (no editor, no GPU needed):
##   godot --headless --script res://tools/gen_headless.gd
##
## Regenerates every placeholder asset, then quits. Run an import pass
## afterwards so Godot picks up the new files:
##   godot --headless --import


func _init() -> void:
	PlaceholderGen.generate_all()
	quit()
