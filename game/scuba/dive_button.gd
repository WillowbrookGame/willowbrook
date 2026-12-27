extends Button
## Draw high-contrast symbols at the actual touch scale, including on HiDPI.
const UI = preload("res://game/scuba/dive_style.gd")
var _s := 1.0
var active := false
var _progress:=0.

func set_progress(value: float) -> void:
	_progress=value
	set_active(value>=1.)

func fit(rect: Rect2, s: float, lit := false) -> void:
	_s = s
	set_active(lit or _progress>=1.)
	custom_minimum_size = Vector2.ZERO
	position = rect.position * s
	size = rect.size * s

func set_active(lit: bool) -> void:
	active = lit
	var s := _s
	UI.button(self, s, lit)
	for state in ["normal", "hover", "pressed"]:
		var panel := get_theme_stylebox(state)
		panel.content_margin_left = 23*s
		panel.content_margin_right = 0
	add_theme_font_size_override("font_size", roundi(15*s))
	queue_redraw()

func _draw() -> void:
	var ink := UI.INK if active else UI.FOAM
	var x := (size.x - get_theme_font("font").get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,get_theme_font_size("font_size")).x) * .5 - 4*_s
	draw_set_transform(Vector2(x, size.y*.5), 0, Vector2.ONE*_s)
	match text:
		"Photo":
			draw_rect(Rect2(-9,-5,18,12),ink,false,2)
			draw_rect(Rect2(-4,-8,8,3),ink)
			draw_circle(Vector2(0,1),3.4,ink,false,1.6,true)
		"Book":
			for side in [-1,1]:
				var page := PackedVector2Array([Vector2.ZERO, Vector2(side*8,-2), Vector2(side*8,11), Vector2(0,13)])
				for i in 4:
					page[i].y -= 6
				draw_colored_polygon(page, ink)
			draw_line(Vector2(0,-6),Vector2(0,7),UI.INK,1.6)
		"Sonar":
			draw_circle(Vector2.ZERO,8,ink,false,1.8,true)
			draw_circle(Vector2.ZERO,4,ink,false,1.4,true)
			draw_line(Vector2.ZERO,Vector2(7,-7),ink,2,true)
			draw_circle(Vector2.ZERO,1.7,ink)
		"Dive shop":
			var track:=Vector2(14-x/_s,15)
			draw_line(track,track+Vector2(size.x/_s-28,0),Color(ink,.25),3.)
			draw_line(track,track+Vector2((size.x/_s-28)*_progress,0),UI.GOLD if not active else ink,3.)
			draw_line(Vector2(-8,0),Vector2(8,0),ink,2,true)
			draw_polyline(PackedVector2Array([Vector2(-2,-6),Vector2(-8,0),Vector2(-2,6)]),ink,2,true)
		"Up", "Down":
			var d := 1 if text == "Up" else -1
			draw_polyline(PackedVector2Array([Vector2(-7,3*d),Vector2(0,-4*d),Vector2(7,3*d)]),ink,2.5,true)
