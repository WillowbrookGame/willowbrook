extends Control
const UI:=preload("res://game/scuba/dive_style.gd")
const LOG:=preload("res://game/scuba/reef_events.gd")
const NAMES:=["Drive rotor","Power cell","Echo dish"]
var sonar:=false
var panel:=0
var strikes:=0
var t:=0.0
var miss:=0.0
var scale_ui:=1.0
var width:=310.0

func fit(s: float,area: Vector2) -> void:
	scale_ui=s
	width=minf(area.x-26,328)
	size=Vector2(width,76)*s
	position=Vector2((area.x-width)*.5,area.y-144 if area.x>=620 else area.y-114)*s

func _dial() -> void:
	var focus:=Vector2(width*.5,26.)
	var angle:=t*TAU/3.6
	var goal:=.4+strikes*2.07
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*scale_ui)
	draw_circle(focus,54,Color("#062645ea"))
	draw_arc(focus,49,0,TAU,64,UI.FOAM,2,true)
	for r in [15,30,42]: draw_arc(focus,r,0,TAU,56,Color("#326180"),1.4,true)
	for i in 12:
		var dir:=Vector2.RIGHT.rotated(i*TAU/12)
		draw_line(focus+dir*40,focus+dir*45,UI.FOAM,1.5)
	draw_arc(focus,43,goal-.5,goal+.5,20,UI.GOLD,9,true)
	for j in 14:
		draw_line(focus,focus+Vector2.RIGHT.rotated(angle-j*.035)*46,Color("#58ffcf",.35-.024*j),2,true)
	draw_line(focus,focus+Vector2.RIGHT.rotated(angle)*48,Color.WHITE,3,true)
	draw_circle(focus,4,UI.FOAM)
	draw_style_box(UI.box(UI.INK,12),Rect2(width*.5-104,82,208,25))
	draw_string(ThemeDB.fallback_font,Vector2(width*.5-104,100),"Ping in gold   •   %d / 3"%strikes if miss<=0 else "Wait for the gold arc",HORIZONTAL_ALIGNMENT_CENTER,208,15,UI.GOLD)

func _draw() -> void:
	if sonar:
		_dial()
		return
	var rules: Dictionary=LOG.TABLE.data
	var beats: Array=rules.beats[panel]
	if strikes>=beats.size(): return
	var marker:=LOG.needle(t,panel)
	var dest:=float(beats[strikes])
	var w:=float(rules.windows[panel])
	var length:=width-38.
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*scale_ui)
	draw_style_box(UI.box(UI.GLASS,17,Color("#fb7378") if miss>0 else UI.FOAM,2),Rect2(0,0,width,76))
	var caption: String=NAMES[panel]+"   •   Tap in gold" if miss<=0 else "Missed   •   Try again"
	draw_string(ThemeDB.fallback_font,Vector2(16,26),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color.WHITE)
	for i in beats.size(): draw_circle(Vector2(width-17-14*(beats.size()-i-1),21),4.7,UI.GOLD if i<strikes else Color("#467693"))
	draw_style_box(UI.box(Color("#123f5d"),10),Rect2(16,39,width-32,22))
	draw_style_box(UI.box(UI.GOLD,7),Rect2(19+(dest-w)*length,39,2*w*length,22))
	var x:=19+marker*length
	draw_line(Vector2(x,34),Vector2(x,66),UI.INK,8,true)
	draw_line(Vector2(x,34),Vector2(x,66),Color.WHITE,4,true)
	draw_circle(Vector2(x,34),4,Color.WHITE)
