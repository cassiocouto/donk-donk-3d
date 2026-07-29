extends SceneTree
## Headless entry point for the terrain/map generator.
##
## Regenerates every terrain variant (heightmaps + meshes), verifying full
## reachability, then quits. Run:
##   godot --headless --script res://tools/gen_map_headless.gd
##   godot --headless --import          # pick up the new .tscn/.tres
##
## GPU-free — needs no display.


func _init() -> void:
	MapGen.generate_all()
	quit()
