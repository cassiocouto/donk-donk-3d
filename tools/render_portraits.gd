extends Node
## Dev-only: render the portraits of finished fighters from their real models.
##
## Needs a GL context, so it is NOT part of the GPU-free generator (AGENTS.md
## principle 2) — it's a separate tool whose output PNGs are committed and
## listed in `ArtManifest.KEEP` so the generator leaves them alone:
##   xvfb-run -a godot --rendering-driver opengl3 res://tools/render_portraits.tscn
## The bust is rendered small and pasted on the same dark panel + outline the
## generated portraits use, so finished and placeholder tiles match.

const SIZE := 96
const INSET := 6


func _ready() -> void:
	await _run()
	get_tree().quit()


func _run() -> void:
	for def in Roster.all():
		if not def.finished:
			continue
		var img := await _render_bust(def)
		var out := _panel(img, def)
		out.save_png(ProjectSettings.globalize_path(def.portrait_path()))
		print("[portraits] ", def.portrait_path())


func _render_bust(def: CharacterDef) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE - INSET * 2, SIZE - INSET * 2)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	add_child(vp)

	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.74, 0.85)
	env.environment.ambient_light_energy = 0.9
	vp.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-25, 150, 0)  # from the front-left, as faces go
	key.light_energy = 1.3
	vp.add_child(key)

	var model: Node3D = load(def.model_path()).instantiate()
	vp.add_child(model)
	var shadow := model.get_node_or_null("Shadow") as Node3D
	if shadow:
		shadow.visible = false
	ModelAnim.new(model).loop("idle")

	# The model faces -Z; frame head and shoulders from slightly to its right.
	var h := ArtFit.aabb_of(model).size.y
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	cam.position = Vector3(h * 0.4, h * 0.8, -h * 1.45)
	cam.look_at(Vector3(0, h * 0.68, 0))
	cam.current = true

	for _i in 6:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img


## Paste the bust on the generated-portrait panel (dark fill + outline).
func _panel(bust: Image, def: CharacterDef) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var inner := SIZE - INSET * 2
	img.fill_rect(Rect2i(INSET, INSET, inner, inner), Color(0.10, 0.09, 0.13, 1.0))
	bust.convert(Image.FORMAT_RGBA8)
	img.blend_rect(bust, Rect2i(0, 0, inner, inner), Vector2i(INSET, INSET))
	for i in inner:
		for p in [Vector2i(INSET + i, INSET), Vector2i(INSET + i, SIZE - INSET - 1),
				Vector2i(INSET, INSET + i), Vector2i(SIZE - INSET - 1, INSET + i)]:
			img.set_pixelv(p, def.outline)
	return img
