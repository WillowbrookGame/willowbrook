extends Control
## A single caption over the breach. Restore the normal controls after splashdown.
const UI:=preload("res://game/scuba/dive_style.gd")
var age:=0.0
var duration:=3.85
var stars:=0

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()

func frame(left: float,active: bool) -> void:
	age=duration-left
	visible=active
	if visible:
		modulate.a=smoothstep(0,.35,age)*smoothstep(0,.46,left)
		queue_redraw()

func _text(title: String,y: float,px: int,col: Color) -> void:
	var font:=ThemeDB.fallback_font
	var origin:=Vector2(-188,y)
	draw_string_outline(font,origin,title,HORIZONTAL_ALIGNMENT_CENTER,376,px,7,UI.INK)
	draw_string(font,origin,title,HORIZONTAL_ALIGNMENT_CENTER,376,px,col)

func _draw() -> void:
	var s:=minf(size.x/390,size.y/443)
	s=minf(1.52,s)
	draw_set_transform(Vector2(size.x*.5,size.y-75*s),0,Vector2.ONE*s)
	var text:="Echo is home!"
	var tip:="Pod reunited   •   +%d Stars"%stars
	if age>2.35:
		text="Echo will remember you"
		tip="Call Echo on every dive"
	_text(text,0,26,Color.WHITE)
	_text(tip,28,17,UI.GOLD)
	for side in [-1,1]:
		for i in 3:
			var at:=Vector2((141+16*i)*side,21)
			var r:=(8-i*1.2)*(1+.15*sin(age*7+i))
			var star:=PackedVector2Array()
			for j in 10:
				star.append(at+Vector2.UP.rotated(j*PI/5)*r*(.51 if j%2 else 1.0))
			draw_colored_polygon(star,UI.GOLD)
