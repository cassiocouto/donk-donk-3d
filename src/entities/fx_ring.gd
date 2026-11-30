extends MeshInstance3D
class_name FxRing
## A flat ring that expands from the ground and fades out, then frees itself:
## the shared "pop" used for deaths, level-ups and the gate door. Built from a
## TorusMesh in code, so there's nothing to commit.

var radius: float = 20.0
var duration: float = 0.3
var color: Color = Color.WHITE

var _t: float = 0.0
var _mat: StandardMaterial3D


func _ready() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 4
	mesh = torus
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color = color
	_mat.no_depth_test = true
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_apply(0.0)


func _process(delta: float) -> void:
	_t += delta
	var k := _t / duration
	if k >= 1.0:
		queue_free()
		return
	_apply(k)


func _apply(k: float) -> void:
	var e := 1.0 - (1.0 - k) * (1.0 - k)  # ease-out
	var r := maxf(0.01, radius * (0.2 + 0.8 * e))
	scale = Vector3(r, r * 0.25, r)
	_mat.albedo_color.a = color.a * (1.0 - k)
