extends RefCounted
class_name ModelAnim
## Plays a model's animations by ROLE — idle, walk, attack, hit, die — rather
## than by clip name, so a placeholder and a vendored model are interchangeable.
##
## The generator writes the role -> clip map as an `anims` meta on the model
## scene's root (see `tools/art_manifest.gd`). A role the model doesn't have is
## a silent no-op, so placeholders without attack/hit/die clips just skip them.

signal one_shot_finished(role: String)

var player: AnimationPlayer
var _names: Dictionary = {}
var _current: String = ""


func _init(model: Node) -> void:
	if model == null:
		return
	player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if model.has_meta("anims"):
		_names = model.get_meta("anims")
	if player:
		player.animation_finished.connect(_on_finished)


func has(role: String) -> bool:
	return player != null and _names.has(role) and player.has_animation(_names[role])


## The role playing right now ("" when none).
func current() -> String:
	return _current


## Loop `role` (idle/walk). `offset` seeks into it so a crowd doesn't move in
## lockstep. No-op if the role is already looping.
func loop(role: String, offset: float = 0.0) -> void:
	if not has(role) or _current == role:
		return
	var anim := player.get_animation(_names[role])
	anim.loop_mode = Animation.LOOP_LINEAR
	player.play(_names[role], 0.15)
	if offset > 0.0:
		player.seek(fmod(offset, maxf(anim.length, 0.01)), true)
	_current = role


## Play `role` once (attack/hit/die); `one_shot_finished` fires at its end.
func once(role: String, speed: float = 1.0) -> bool:
	if not has(role):
		return false
	var anim := player.get_animation(_names[role])
	anim.loop_mode = Animation.LOOP_NONE
	player.play(_names[role], 0.08, speed)
	_current = role
	return true


func _on_finished(clip: StringName) -> void:
	for role in _names:
		if _names[role] == String(clip):
			_current = ""
			one_shot_finished.emit(role)
			return
