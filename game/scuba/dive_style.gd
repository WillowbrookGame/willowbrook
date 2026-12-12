extends RefCounted

const INK := Color("#072b43")
const GLASS := Color("#082e48e8")
const GOLD := Color("#ffda65")
const FOAM := Color("#bafbf4")

static func box(fill: Color, radius: int, edge := Color.TRANSPARENT, border := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.border_color = edge
	style.set_border_width_all(border)
	return style

static func button(b: Button, s: float, primary := false) -> void:
	var radius := roundi(15*s)
	var border := maxi(1, roundi(1.3*s))
	b.add_theme_stylebox_override("normal", box(GOLD if primary else GLASS, radius, Color("#fff2a3") if primary else Color("#78dbde99"), border))
	b.add_theme_stylebox_override("hover", box(Color("#ffed9a") if primary else Color("#125879"), radius, FOAM, border))
	b.add_theme_stylebox_override("pressed", box(Color("#ffbb49") if primary else Color("#067785"), radius, FOAM, border))
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, radius, Color.WHITE, border*2))
	for key in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(key, INK if primary else Color.WHITE)
	b.add_theme_font_size_override("font_size", roundi(16*s))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
