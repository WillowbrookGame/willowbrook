extends Control
## Echo the call exactly. The last match submits the phrase automatically.
## A miss gives a hint. No beat deadline, lives or lost progress.
signal answered(index: int, notes: Array)
signal dismissed
const COLORS := [Color("69f6b4"),Color("62c7ff"),Color("ffca57")]
const TITLES := ["Leaf","Drop","Star"]
const FIGURES := ["Maple","Trout","Comet"]
const PITCH := [0,4,7]
const INK := Color("101a30")
const PAPER := Color("fff5d8")
const CENTERS := [Vector2(-196,46),Vector2(0,46),Vector2(196,46)]
enum Stage { DEMO, ECHO, SENDING, MATCHED }
var stage := Stage.DEMO
var index := -1
var song := []
var played := []
var audio: Node
var _age := 0.
var _wait := 0.
var _step := 0
var _retries := 0
var _nudge := false
var _hit := [0.,0.,0.]
var _halo := GradientTexture2D.new()
var _unit := 1.
var _pad := false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	z_index=60
	mouse_filter=MOUSE_FILTER_STOP
	_halo.fill=GradientTexture2D.FILL_RADIAL
	_halo.fill_from=Vector2(.5,.5)
	_halo.fill_to=Vector2(1,.5)
	_halo.gradient=Gradient.new()
	_halo.gradient.offsets=PackedFloat32Array([0,.36,1])
	_halo.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.38),Color(1,1,1,0)])
	hide()


func begin(i: int, notes: Array, sound: Node) -> void:
	index=i
	song=notes.duplicate()
	played=[]
	_retries=0
	audio=sound
	_age=0
	_hit=[0.,0.,0.]
	_pad=not Input.get_connected_joypads().is_empty()
	_nudge=false
	show()
	_demo()


func _demo() -> void:
	stage=Stage.DEMO
	_step=0
	_wait=.28


func _pulse(i: int) -> void:
	_hit[i]=1.
	audio.play([PITCH[i]])


func _process(delta: float) -> void:
	if not visible: return
	_age+=delta
	_wait-=delta
	for i in 3: _hit[i]=maxf(0,_hit[i]-delta*2.9)
	if stage==Stage.DEMO and _wait<=0:
		if _step<song.size():
			_pulse(int(song[_step]))
			_step+=1
			_wait=.55
		else:
			stage=Stage.ECHO
			_wait=2.8
	elif stage==Stage.SENDING and _wait<=0:
		# A stale pose can drop an answer. Resubmit the same phrase once.
		if _retries==0:
			_retries+=1
			_submit()
		else:
			dismissed.emit()
	elif stage==Stage.MATCHED and _wait<=0:
		dismissed.emit()
	queue_redraw()


func _submit() -> void:
	stage=Stage.SENDING
	_wait=2.
	answered.emit(index,played)


func confirm() -> void:
	stage=Stage.MATCHED
	_wait=.48
	_hit=[1.,1.,1.]


func _play(i: int) -> void:
	if stage!=Stage.ECHO: return
	_pulse(i)
	if i!=int(song[played.size()]):
		_nudge=true
		_wait=0.
		return
	played.append(i)
	_wait=1.9
	if played.size()==song.size():
		_submit()


func handle(event: InputEvent) -> void:
	var key: int=event.physical_keycode if event is InputEventKey and event.pressed and not event.echo else KEY_NONE
	var joy: int=event.button_index if event is InputEventJoypadButton and event.pressed else JOY_BUTTON_INVALID
	if joy!=JOY_BUTTON_INVALID: _pad=true
	if key!=KEY_NONE: _pad=false
	if key in [KEY_ESCAPE,KEY_F] or joy==JOY_BUTTON_B:
		dismissed.emit()
		return
	if key in [KEY_1,KEY_LEFT] or joy==JOY_BUTTON_DPAD_LEFT: _play(0)
	elif key in [KEY_2,KEY_UP,KEY_DOWN] or joy in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]: _play(1)
	elif key in [KEY_3,KEY_RIGHT] or joy==JOY_BUTTON_DPAD_RIGHT: _play(2)
	elif key in [KEY_SPACE,KEY_R] or joy==JOY_BUTTON_X:
		if stage in [Stage.DEMO,Stage.ECHO]: _demo()
	elif event is InputEventScreenTouch or event is InputEventMouseButton:
		if not event.pressed or event.device==-1: return
		if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT: return
		_pad=false
		var at: Vector2=(event.position-size*.5)/_unit
		if at.distance_to(Vector2(295,-180))<40:
			dismissed.emit()
		elif at.distance_to(Vector2(-295,-180))<40:
			if stage in [Stage.DEMO,Stage.ECHO]: _demo()
		elif at.y>=-40 and at.y<=192 and absf(at.x)<288:
			_play(clampi(roundi(at.x/196.),-1,1)+1)


func _text(words: String, at: Vector2, points: int, color := PAPER) -> void:
	var font := ThemeDB.fallback_font
	at.x-=font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x*.5
	at.y+=points*.34
	draw_string_outline(font,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,points,5,Color("09162c99"))
	draw_string(font,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,points,color)


func _glow(at: Vector2, radius: float, color: Color, intensity: float) -> void:
	draw_texture_rect(_halo,Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2.),false,Color(color,intensity))


func _symbol(i: int, at: Vector2, r: float, color: Color) -> void:
	var outline := PackedVector2Array()
	for j in (10 if i==2 else 32):
		var a := TAU*j/(10. if i==2 else 32.)
		var p := Vector2.from_angle(a)
		if i==0: p=Vector2(p.x*(.69-.36*p.y*p.y),p.y*1.1).rotated(.69)
		if i==1: p=Vector2(p.x*(.68+.27*p.y),p.y)
		if i==2: p=p.rotated(-PI*.5)*(1. if j%2==0 else .51)
		outline.append(at+p*r)
	draw_colored_polygon(outline,color)
	if i==0: draw_line(at+Vector2(-.68,.86)*r,at+Vector2(.35,-.4)*r,COLORS[i],r*.13,true)
	if i==1: draw_arc(at+Vector2(0,.24)*r,r*.45,1.75,3.,8,COLORS[i],r*.12,true)


func _firefly(i: int, guide: bool) -> void:
	var pulse: float=_hit[i]
	var c: Color=COLORS[i]
	var center: Vector2=CENTERS[i]
	var hover := sin(_age*2.9+i*2.3)
	var at := center+Vector2(0,4.*hover-13.*pulse)
	var r := 46.+pulse*8.
	var shimmer := .5+.5*sin(_age*6.)
	_glow(at,111.,c,.26+pulse*.56+(.27*shimmer if guide else 0.))
	if guide or pulse>0:
		draw_arc(at,r+10.+5.*shimmer,0,TAU,52,Color(c,.95 if guide else pulse),3.,true)
		for j in 9:
			var pos := at+Vector2.from_angle(_age+TAU*j/9.)*(r+18.+15.*sin(4.*j+_age))
			draw_circle(pos,1.7+1.4*shimmer,Color(PAPER,.9 if guide else pulse))
	for s in [-1.,1.]:
		var wing := PackedVector2Array()
		var tilt: float=s*(.63+.18*sin(_age*13+i))
		for j in 25:
			var v := Vector2.from_angle(j*TAU/25.)
			wing.append(at+Vector2(31*s,-13)+Vector2(v.x*18,v.y*35-25).rotated(tilt))
		draw_colored_polygon(wing,Color(c.lightened(.55),.58))
		wing.append(wing[0])
		draw_polyline(wing,Color(PAPER,.75),2,true)
		var tip := at+Vector2(22*s,-r-30+hover*3.)
		draw_line(at+Vector2(6*s,-r+2),tip,PAPER,2,true)
		draw_circle(tip,4,c)
	draw_circle(at,r+3.,INK)
	draw_circle(at,r,c)
	draw_circle(at-Vector2(0,4),r-5.,c.lightened(.2+.67*pulse))
	var head := at+Vector2(0,-r+3)
	draw_circle(head,22,INK)
	for s in [-1.,1.]:
		var eye := head+Vector2(8*s,0)
		if pulse>.2: draw_arc(eye,4.,PI,TAU,10,PAPER,2.,true)
		else: draw_circle(eye,3.1,PAPER)
		draw_circle(head+Vector2(13*s,6),2.4,Color("ff9678"))
	draw_arc(head+Vector2(0,4),4.,.24,PI-.24,9,PAPER,1.7,true)
	_symbol(i,at+Vector2(0,5),23.,INK)
	_text(TITLES[i],center+Vector2(0,79),21,c)
	if _pad:
		var dir: Vector2=[Vector2.LEFT,Vector2.UP,Vector2.RIGHT][i]
		var pos := center+Vector2(0,110)
		draw_line(pos-dir*10.,pos+dir*10.,PAPER,2.4,true)
		for sign_x in [-1,1]:
			draw_line(pos+dir*10.,pos+dir.orthogonal()*7.*sign_x,PAPER,2.4,true)
	else: _text(str(i+1),center+Vector2(0,110),18)


func _draw() -> void:
	if index<0: return
	_unit=minf(size.x/708.,size.y/465.)
	draw_rect(Rect2(Vector2.ZERO,size),Color("081428e7"))
	draw_set_transform(size*.5,0,Vector2.ONE*_unit)
	for i in 46:
		var pos := Vector2(sin(39.*i)*382.,sin(19.8*i+_age*.24)*213.)
		draw_circle(pos,1.6,Color(COLORS[i%3],.24+.18*sin(i+_age*2.)))
	_text(TITLES[index]+"  /  Firefly Chorus",Vector2(0,-202),16,COLORS[index])
	var instruction: String=["Watch the fireflies","Play it back","Sending your song…","You got it!"][stage]
	_text(instruction,Vector2(0,-161),32)
	for j in song.size():
		var p := Vector2((j-(song.size()-1)*.5)*59.,-101.)
		var note := int(song[j])
		var seen := j<played.size() or (stage==Stage.DEMO and j<_step)
		var help := stage==Stage.ECHO and (_nudge or _wait<=0) and j==played.size()
		var c: Color=COLORS[note] if seen or help else Color("51647d")
		if j>0: draw_line(p-Vector2(38,0),p-Vector2(20,0),c,3.,true)
		draw_circle(p,21.,c)
		if seen or help: _symbol(note,p,13.,INK)
		else: draw_circle(p,17.,INK)
		if j<played.size(): draw_arc(p,24.,0,TAU,32,PAPER,2.,true)
	for i in 3:
		var guide := stage==Stage.ECHO and (_nudge or _wait<=0) and i==int(song[played.size()])
		_firefly(i,guide)
	for side in [-1,1]:
		if stage==Stage.MATCHED or (side<0 and stage==Stage.SENDING): continue
		var center := Vector2(295*side,-180)
		draw_circle(center,28.,Color("293c59"))
		draw_arc(center,28.,0,TAU,48,Color("7494ae"),1.7,true)
		# Draw both controls explicitly. The Web font lacks the replay glyph.
		if side>0:
			for s in [-1,1]:
				var offset := Vector2(8,8*s)
				draw_line(center-offset,center+offset,PAPER,2.8,true)
		else:
			draw_arc(center,11.,-PI*.5,PI*.98,32,PAPER,2.5,true)
			draw_colored_polygon(PackedVector2Array([center+Vector2(-6,-11),center+Vector2(3,-17),center+Vector2(3,-5)]),PAPER)
	var help := "Tap a glow or press 1  2  3" if not _pad else "Use the D-pad    •    X to hear again    •    B to leave"
	if stage==Stage.ECHO and _nudge: help="Follow the ring  •  Your notes are safe"
	elif stage==Stage.MATCHED: help=FIGURES[int(song.back())]+" lights up the sky!"
	elif stage==Stage.SENDING: help=""
	elif stage==Stage.DEMO: help="Listen and watch which ones light up"
	_text(help,Vector2(0,199),16,Color("d0e6f3"))
