extends Control
## Bands are departure windows. The vent itself runs ahead of that
## display by the pup's travel time from the previous shelter.
const UI:=preload("res://game/scuba/dive_style.gd")
const LOG:=preload("res://game/scuba/nursery_log.gd")
var record:=1
var phase:=0.0
var caption:=""
var _box:=UI.box(Color("#041b30f2"),14,Color("#81efdb"),1)
var _scale:=1.0

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	hide()

func layout(s: float,area: Vector2) -> void:
	_scale=s
	position=Vector2(area.x-315,62)*s
	if area.x<582:
		_scale*=.84
		position=Vector2(9,238)*s
	elif area.y<532 or area.x<810:
		_scale*=.79
		position=Vector2(area.x-357,55)*s
	size=Vector2(302,155)*_scale

func _line(message: String,y: float,tint: Color,px:=14) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(4,y),message,HORIZONTAL_ALIGNMENT_CENTER,294,px,tint)

func track(n: int,now: float,tip: String) -> void:
	record=n
	phase=fposmod(now,float(LOG.RULES.data.period))/float(LOG.RULES.data.period)
	caption=tip
	queue_redraw()

func _draw() -> void:
	var stage:=record&15
	if stage<1 or stage>3: return
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*_scale)
	draw_style_box(_box,Rect2(0,0,302,155))
	_line(["Single vent","Twin jets","Linked sluices"][stage-1]+"   ·   6 s cycle",22,UI.GOLD,16)
	_line("Safe call times for each vent",43,UI.FOAM)
	var left:=38
	var width:=247
	var period:=float(LOG.RULES.data.period)
	var half:=float(LOG.RULES.data.lanes[stage-1].half)/period
	for j in stage:
		var y:=56+10*(3-stage)+j*21
		draw_string(ThemeDB.fallback_font,Vector2(15,y+12),str(j+1),HORIZONTAL_ALIGNMENT_LEFT,20,14,Color.WHITE)
		draw_rect(Rect2(left,y,width,13),Color("#3e526d"))
		var peak:=LOG.center(record,j)/period
		for shift in range(-1,2):
			var start:=clampf(peak-half+shift,0,1)
			var end:=clampf(peak+half+shift,0,1)
			if end>start: draw_rect(Rect2(left+start*width,y,(end-start)*width,13),Color("#36cfc5"))
		for q in range(1,4):
			var x:=left+width*.25*q
			draw_line(Vector2(x,y),Vector2(x,y+13),Color("#0e355881"),1)
	var needle:=left+width*phase
	draw_line(Vector2(needle,51),Vector2(needle,115),Color.WHITE,2.8)
	draw_colored_polygon([Vector2(needle-5,48),Vector2(needle+5,48),Vector2(needle,55)],Color.WHITE)
	_line(caption,132,UI.GOLD)
	if stage==3: _line("West  %d°     East  %d°"%[90*LOG.turn(record,0),90*LOG.turn(record,1)],148,UI.FOAM,13)
	else: _line("Ripple swims each leg in 3.6 s",148,UI.FOAM,13)
