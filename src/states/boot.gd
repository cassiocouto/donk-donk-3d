extends Node
## Entry point (main scene). Immediately hands off to the Splash screen via the
## SceneManager. Kept as its own scene so the SceneManager owns every real
## screen uniformly.


func _ready() -> void:
	# Defer one frame so autoloads are fully ready before the first transition.
	call_deferred("_go")


func _go() -> void:
	SceneManager.change_to(SceneManager.SPLASH)
