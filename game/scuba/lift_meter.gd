extends Control
const UI:=preload("res://game/scuba/dive_style.gd")
var left:=Button.new()
var right:=Button.new()
var row: Array=[]
var cap:=0
var warning:=0.
var touch:=false
var width:=304.0

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	for button in [left,right]:
		button.focus_mode=FOCUS_NONE
		add_child(button)

func fit(s: float,area: Vector2,mobile: bool,middle: float) -> void:
	touch=mobile
	width=minf(middle,minf(314,area.x-30))
	scale=Vector2.ONE*s
	size=Vector2(width,110)
	position=Vector2((area.x-width)*.5,area.y-(127 if mobile else 167))*s
	for button in [left,right]:
		UI.button(button,1.,true)
		button.clip_text=width<250
		button.size=Vector2(width*.5-12,44)
		button.position=Vector2(8 if button==left else width*.5+4,58)

func display(state: Array,capacity: int,pad: bool) -> void:
	cap=capacity
	row=state
	for i in 2:
		var button:=right if i else left
		var prefix: String="" if touch else (["B   ","X   "] if pad else ["Q   ","E   "])[i]
		var verb: String="Clip" if row[i]==0 else ("Air" if width<250 else "Pump")
		button.text=verb if width<250 else prefix+verb+(" right" if i else " left")
		button.disabled=row[i]>=cap or row[i]>0 and row[1-i]==0
	queue_redraw()

func _draw() -> void:
	if row.is_empty(): return
	draw_style_box(UI.box(UI.GLASS,16,UI.FOAM if warning<=0 else Color("#ff7761"),2),Rect2(0,0,width,110))
	var title:="Clip both lift bags" if minf(row[0],row[1])==0 else "Keep both sides level"
	if warning>0: title="Air vented! Pump the lower side"
	if width<250: title="Air vented!" if warning>0 else ("Clip bags" if minf(row[0],row[1])==0 else "Balance air")
	draw_string(ThemeDB.fallback_font,Vector2(0,23),title,HORIZONTAL_ALIGNMENT_CENTER,width,15,Color.WHITE)
	var step:=(width*.5-17)/cap
	for i in 2:
		var lower: bool=row[i]<row[1-i]
		for j in cap:
			var c:=UI.GOLD if j<row[i] else (UI.FOAM if j==row[i] and lower else Color("#3f6883"))
			draw_style_box(UI.box(c,4),Rect2(11+i*width*.5+j*step,33,step-minf(4,step*.36),15))
