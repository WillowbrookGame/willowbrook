extends Control
const UI:=preload("res://game/scuba/dive_style.gd")
const ART:=preload("res://game/scuba/otter_art.gd")
var buttons: Array[Button]=[]
var width:=320.
var touch:=false
var caption:=""
var shown:=""
var fraction:=0.
var highlight:=-1
var alert:=false
var rare:=false
var top:=0.

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	for i in 2:
		var b:=Button.new()
		b.focus_mode=FOCUS_NONE
		buttons.append(b)
		add_child(b)

func fit(s: float,area: Vector2,mobile: bool,middle: float) -> void:
	scale=Vector2.ONE*s
	touch=mobile
	width=minf(middle,minf(area.x-30,322))
	size=Vector2(width,128)
	top=(area.y-(142 if mobile else 179))*s
	position=Vector2((area.x-width)*.5*s,top)
	for b in buttons:
		UI.button(b,1.,true)
		b.clip_text=width<246

func display(title: String,cues: String,pulse: int,ratio: float,mode: String,pad: bool,rare_find: bool) -> void:
	rare=rare_find
	caption=title
	shown=cues
	highlight=pulse
	fraction=clampf(ratio,0.,1.)
	alert=mode=="miss"
	if width<246:
		if mode=="watch": caption="Rare! Watch" if rare else "Watch"
		elif mode=="wait": caption="Get ready"
		elif mode=="closer": caption="Swim closer"
		elif mode=="chase": caption="Chase gear"
		elif mode=="miss": caption="Try again"
		elif mode=="repeat": caption="Your turn"
		else: caption="In reach!"
	for i in 2:
		var b:=buttons[i]
		b.visible=mode=="repeat" or (mode=="catch" and i==1)
		if not b.visible: continue
		var key: String="" if touch else (["B   ","X   "] if pad else ["Q   ","E   "])[i]
		if width<246: b.text="Catch" if mode=="catch" else ("←" if i==0 else "→")
		else: b.text=key+("Catch gear" if mode=="catch" else ["Left paw","Right paw"][i])
		b.size=Vector2(width-20 if mode=="catch" else width*.5-14,44)
		b.position=Vector2(10 if mode=="catch" or i==0 else width*.5+4,75)
	position.y=top if buttons[1].visible else top+47*scale.y
	queue_redraw()

func _draw() -> void:
	var h:=128 if buttons[1].visible else 77
	var ink:=Color("#ff9463") if alert else (UI.GOLD if rare else UI.FOAM)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	draw_style_box(UI.box(UI.GLASS,17,ink,2),Rect2(0,0,width,h))
	var font:=ThemeDB.fallback_font
	var font_size:=15 if font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x<=width-12 else 13
	draw_string(font,Vector2(0,23),caption,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,UI.GOLD if rare else Color.WHITE)
	var n:=shown.length()
	var spacing:=minf(44,(width-8.)/maxi(n,1))
	for j in n:
		var p:=Vector2(width*.5+spacing*(j-(n-1)*.5),44)
		var on:=j==highlight
		var known:=shown[j]!="?"
		var side:=1 if shown[j]=="1" else 0
		var tint: Color=ART.PAWS[side] if known else Color("#396385")
		draw_circle(p,minf(spacing*.45,15.5 if on else 13.5),Color.WHITE if on else tint)
		if known:
			var v:=Vector2((side*2-1)*5,0)
			draw_line(p-v,p+v,UI.INK,3.,true)
			for d in [-1,1]: draw_line(p+v,p+Vector2(-v.x*.25,d*5.8),UI.INK,3.,true)
		else: draw_circle(p,3.,UI.FOAM)
	draw_style_box(UI.box(Color("#153852"),3),Rect2(16,63,width-32,5))
	if fraction>.01: draw_style_box(UI.box(UI.GOLD,3),Rect2(16,63,(width-32)*fraction,5))
