extends "res://game/scuba/turtle_hint.gd"
var width:=0.0

func _draw() -> void:
	super()
	if width<=0: return
	var w:=size.x/scale_ui-28
	var x:=14+progress*w
	draw_rect(Rect2(14,49,w,9),Color("#1b4667"))
	draw_rect(Rect2(14+w*(.5-width),49,width*2*w,9),UI.GOLD)
	draw_rect(Rect2(x-2.5,46,5,15),Color.WHITE)
