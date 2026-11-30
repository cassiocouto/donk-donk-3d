extends Node
class_name Tutorial
## First-run hints. Exists only while SaveState.tutorial_done is false: it
## watches the run and shows one contextual tip per milestone on the HUD —
## move, find the gate, start it, hold the ring, close the door — then marks
## the tutorial done once the player reaches stage 2. Each tip shows once.
## Pure observer: it never changes gameplay.

var game: Node = null
var hud: HUD

var _shown := {}
var _t: float = 0.0


func _ready() -> void:
	_tip("tut.move")


func _process(delta: float) -> void:
	_t += delta
	var gate: Gate = game.get_gate() if game else null
	if gate == null:
		return
	if RunState.stage >= 2:
		SaveState.finish_tutorial()
		hud.hide_tip()
		queue_free()
		return
	match gate.state:
		Gate.State.IDLE:
			if gate.player_inside():
				_tip("tut.activate")
			elif _t >= Tuning.TUTORIAL_FIND_GATE_DELAY:
				_tip("tut.find_gate")
		Gate.State.CHARGING:
			_tip("tut.charge")
		Gate.State.READY:
			_tip("tut.close")


## Show tip `key` the first time it's asked for.
func _tip(key: String) -> void:
	if _shown.has(key):
		return
	_shown[key] = true
	hud.show_tip(key)


func shown(key: String) -> bool:
	return _shown.has(key)
