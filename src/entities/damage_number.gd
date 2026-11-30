extends Label3D
class_name DamageNumber
## A floating damage number: pops at a hit, rises and fades, then frees itself.
## Billboarded and drawn over everything so it reads through the horde. The
## play scene caps how many are alive at once (Tuning.DAMAGE_NUMBER_MAX).

var _t: float = 0.0


func setup(amount: float, heavy: bool = false) -> void:
	text = str(maxi(1, roundi(amount)))
	modulate = Color("#ffe8a0") if not heavy else Color("#ff9a50")


func _ready() -> void:
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	double_sided = true
	render_priority = 10
	font_size = 32
	outline_size = 10
	outline_modulate = Color("#1a1420")
	pixel_size = 0.3


func _process(delta: float) -> void:
	_t += delta
	var k := _t / Tuning.DAMAGE_NUMBER_TIME
	if k >= 1.0:
		queue_free()
		return
	position.y += Tuning.DAMAGE_NUMBER_RISE / Tuning.DAMAGE_NUMBER_TIME * delta
	# Quick pop in, then ease out of sight.
	var s := 1.0 + 0.6 * maxf(0.0, 1.0 - k * 6.0)
	scale = Vector3(s, s, s)
	modulate.a = 1.0 - k * k
	outline_modulate.a = modulate.a
