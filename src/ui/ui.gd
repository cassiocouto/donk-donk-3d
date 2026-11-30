extends RefCounted
class_name UI
## Shared UI palette and small widget factories, so every screen reads the same.
## Deliberately code-driven (no bundled pixel font yet) — the logo texture
## carries the retro identity; body text uses Godot's default font, upsized.

const BG := Color(0.058824, 0.05098, 0.078431)
const TEXT := Color(0.93, 0.91, 0.86)
const DIM := Color(0.58, 0.55, 0.64)
const ACCENT := Color("#f2c94c")   # yellow
const ACCENT2 := Color("#f07040")  # orange
const DANGER := Color("#e04848")
## Elite enemy tints (additive overlay): armoured gold, fast cyan, explosive red.
const ELITE_COLORS := {
	"armoured": Color("#f2c94c"),
	"fast": Color("#5ad8ff"),
	"explosive": Color("#ff5a3a"),
}
const PANEL := Color(0.12, 0.11, 0.15, 0.92)


static func label(text: String, size: int, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## A full-rect ColorRect used as a dark veil for legibility over the 3D backdrop.
static func veil(alpha: float = 0.55) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(BG.r, BG.g, BG.b, alpha)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## A CanvasLayer to host 2D UI above the 3D world.
static func layer() -> CanvasLayer:
	var cl := CanvasLayer.new()
	cl.layer = 8
	return cl
