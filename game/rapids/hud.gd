extends Control
const River := preload("res://game/rapids/river.gd")
const Book := preload("res://game/rapids/logbook.gd")
const Wild := preload("res://game/firefly/wildlight.gd")
const INK := Color("092444")
const PANEL := Color("0a2a49f5")
const BLUE := Color("195075")
const WHITE := Color("fff9e6")
const GOLD := Color("ffda56")
const MINT := Color("62f8ce")
const SKY := Color("a6defb")
const CORAL := Color("ff8568")
const MODES := ["Save friends on a 1,800 m ride","Three hearts. How far can you go?","Race four rafts with surprise gifts"]
const DRIVE := {"left":1,"right":2,"paddle":4,"throw":8,"brace":16,"use":32}
var mode := "menu"
var embedded := false
var target := -1
var book: Book
var visit := preload("res://game/rapids/visit.gd").new()
var run: River
var selected := 0
var me := 0
var seat := 0
var people := []
var shared := false
var paused := false
var message := ""
var choice := 0
var touch := false
var pad := false
var boxes := {}
var options := []
var fingers := {}
var scale_ui := 1.
var w := 0.
var h := 0.
var t := 0.
var voice_area := Rect2()
var voice_check := 0.
var voice_view := Vector2.ZERO
var panel_top := 0.
var font := ThemeDB.fallback_font
var style := StyleBoxFlat.new()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _process(dt: float) -> void:
	t += dt
	if OS.has_feature("web") and mode!="walk" and (size!=voice_view or t>=voice_check):
		voice_view = size
		voice_check = t+.25
		voice_area = _voice_bounds()
	queue_redraw()

func _voice_bounds() -> Rect2:
	# The roster can wrap or disappear while a run is in progress.
	var doc := JavaScriptBridge.get_interface("document")
	var panel: JavaScriptObject = doc.getElementById("family-voice")
	var canvas: JavaScriptObject = doc.getElementById("canvas")
	if not panel or panel.hidden or not canvas:return Rect2()
	var frame: JavaScriptObject = canvas.getBoundingClientRect()
	if frame.width<=0 or frame.height<=0:return Rect2()
	var box: JavaScriptObject = panel.getBoundingClientRect()
	var units := size/Vector2(frame.width,frame.height)
	return Rect2(Vector2(box.left-frame.left,box.top-frame.top)*units,Vector2(box.width,box.height)*units)

func hit(p: Vector2) -> String:
	for key in boxes:
		if boxes[key].has_point(p):return key
	return ""

func _box(r: Rect2,col: Color,radius:=14) -> void:
	style.set_corner_radius_all(radius)
	style.bg_color = col
	draw_style_box(style,r)

func _txt(s: String,x: float,y: float,px: int,col:=WHITE,width:=-1.,line:=0) -> void:
	var align := HORIZONTAL_ALIGNMENT_CENTER if width>=0 else HORIZONTAL_ALIGNMENT_LEFT
	if width>0: px = mini(px,floori(px*width/maxf(1,font.get_string_size(s,align,-1,px).x)))
	if line:draw_string_outline(font,Vector2(x,y),s,align,width,px,line,INK)
	draw_string(font,Vector2(x,y),s,align,width,px,col)

func _button(key: String,x: float,y: float,width: float,s: String,col:=BLUE,height:=44.,px:=18) -> void:
	var rect := Rect2(x,y,width,height)
	boxes[key] = Rect2(rect.position*scale_ui,rect.size*scale_ui)
	var focus := false
	if not DRIVE.has(key) and key not in ["prev","next","pause"]:
		focus = options.size()==choice
		options.append(key)
	if fingers.values().has(key):col = WHITE
	if focus and (pad or not touch):_box(rect.grow(3),WHITE,16)
	_box(Rect2(x,y+3,width,height),INK)
	_box(rect,col)
	_txt(s,x+4,y+height*.5+px*.36,px,WHITE if col==BLUE else INK,width-8)

func _draw() -> void:
	boxes.clear()
	options.clear()
	if mode=="walk" or not book:return
	scale_ui = minf(size.x/762.,size.y/490.)
	if size.x<size.y:scale_ui = minf(size.x/438.,size.y/760.)
	if scale_ui<=0:return
	# In short landscape windows the roster can cover the habitat arrows.
	# Leave the full map available to the camera and fit only the menu.
	var inset := 0.
	if mode!="run" and size.x>=size.y and voice_area.has_area() and voice_area.position.x<374.*scale_ui:
		inset = minf(voice_area.end.y+6.*scale_ui,size.y*.38)
		scale_ui = minf(scale_ui,(size.y-inset)/428.)
	w = size.x/scale_ui
	h = size.y/scale_ui
	panel_top = maxf((h-416.)*.5,inset/scale_ui)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*scale_ui)
	if mode=="run":
		_race()
		return
	if mode=="visit":
		visit.draw(self)
		return
	var x := 24. if size.x>=size.y else w*.5-175.
	var y := panel_top if size.x>=size.y else h-438.
	_box(Rect2(x-4,y+5,358,417),Color("09203e77"),26)
	_box(Rect2(x,y,350,416),PANEL,22)
	x += 18
	if mode=="menu":
		_txt("WILDWATER",x,y+47,44,WHITE,314)
		_txt("R A P I D S",x,y+76,26,MINT,314)
		_txt("%d / 12 in sanctuary     •     %s"%[book.count(),"Daily complete" if book.day==book.today else "3 rescues = +3 ★"],x,y+108,16,GOLD,314)
		_button("prev",x,y+126,47,"‹",BLUE,48,32)
		_button("next",x+267,y+126,47,"›",BLUE,48,32)
		_txt(River.MODES[selected],x+53,y+159,25,WHITE,208)
		_txt(MODES[selected],x,y+201,16,SKY,314)
		_button("solo",x,y+221,151,"Ride solo",GOLD,52,20)
		_button("join",x+163,y+221,151,"Family crew",MINT,52)
		_button("shop",x,y+286,151,"Raft shop")
		_button("guide",x+163,y+286,151,"Field guide")
		if embedded:
			if target>=0:
				_button("rescue",x,y+344,192,"Rescue "+Wild.TITLES[target],GOLD,48,17)
				_button("walk",x+201,y+344,113,"Dock")
			else: _button("walk",x,y+344,314,"Back to dock")
		else:
			_button("walk",x,y+344,151,"Sanctuary")
			_button("exit",x+163,y+344,151,"To woods")
	elif mode=="shop":
		_txt("Raft shop",x,y+48,32,GOLD,314)
		_txt("New friends unlock more gear",x,y+78,17,SKY,314)
		for i in 4:
			var p := book.part(i)
			var next := ""
			if p<2 and book.count()<Book.LEVEL[i][p+1]:next = "  •  %d friends"%Book.LEVEL[i][p+1]
			_button(str(i),x,y+100+i*58,314,"%s    %s%s  ›"%[Book.LABELS[i],Book.OPTIONS[i][p],next])
		_button("menu",x,y+345,314,"Done",MINT)
	elif mode=="guide":
		_txt("Field guide",x,y+37,29,GOLD,314)
		_txt("Choose a friend   •   %d / 12 home"%book.count(),x,y+61,17,WHITE,314)
		for i in 12:
			var found := bool(book.mask&(1<<i))
			var crest := bool(book.crests&(1<<i))
			_button("home"+str(i),x+162*(i%2),y+76+41*int(i/2),152,("★ " if crest else ("✓ " if found else ""))+Wild.TITLES[i],GOLD if crest else (MINT if found else BLUE),35,16)
		var grotto := "Lantern Grotto open!" if book.cave else "Fix the mill to open Lantern Grotto"
		_txt("Endless best %d m  •  %s"%[book.best,grotto],x,y+340,16,SKY,314)
		_button("walk",x,y+352,151,"Back to woods" if embedded else "Sanctuary",MINT)
		_button("menu",x+163,y+352,151,"Back")
	elif mode=="results":
		var b := run.boats[me]
		var title := "%s place!"%["1st","2nd","3rd","4th"][run.order().find(b)] if selected==2 else ("End of run" if selected==1 else "Back at camp!")
		_txt(title,x,y+49,32,GOLD,314)
		_txt("%s    •    %d m    •    %.1f s"%[River.MODES[selected],int(b.s/100),b.finish*.05],x,y+89,18,WHITE,314)
		_txt("%d rescued"%b.saved,x,y+140,30,MINT,314)
		_txt("%d spins    •    %d crystals    •    %d in sync"%[b.spins,b.gems,b.syncs],x,y+174,16,SKY,314)
		if run.mission>=0 and book.mask&(1<<run.mission):
			_button("home"+str(run.mission),x,y+184,314,"Visit "+Wild.TITLES[run.mission]+"  ›",MINT,39)
		else:_txt("%d / 12 in sanctuary"%book.count(),x,y+213,19,WHITE,314)
		var note := "+%d Stars!"%book.earned if book.earned else ("Daily complete" if book.day==book.today else "Save 3 in one run for +3 Stars")
		if run.mission>=0:
			note = ("★ Rescue crest!" if b.first_reach&(1<<run.mission) else "Missed the rescue mission") + ("   +%d Stars"%book.earned if book.earned else "")
		if not book.saved_ok:note = "Save failed • check your connection"
		if run.contributions[seat]<3:note = "Tap paddle 3 times to keep rescues"
		_txt(note,x,y+253,19,GOLD,314)
		if run.mission>=0:
			_button("retry",x,y+281,314,"Replay mission",GOLD,49,21)
		else:_button("join" if shared else "solo",x,y+281,314,"Rejoin crew" if shared else "Ride again",GOLD,49,21)
		_button("walk",x,y+346,151,"Back to dock" if embedded else "Visit friends",MINT)
		_button("menu",x+163,y+346,151,"Menu")
	else:
		_txt("Family crew" if mode=="lobby" else "Getting ready…",x,y+52,31,GOLD,314)
		_txt(River.MODES[selected],x,y+88,24,MINT,314)
		if mode=="lobby":
			for i in 4:
				_txt((str(people[i].alias).left(17)+("  •  captain" if i==0 else "")) if i<people.size() else ("Computer" if selected==2 else "Open seat"),x,y+130+i*33,19,WHITE if i<people.size() else SKY,314)
			_txt("One boat each" if selected==2 else "Steer and paddle together",x,y+265,17,MINT,314)
			if seat==0:_button("start",x,y+286,314,"Launch crew",GOLD)
			else:_txt("Waiting on your captain",x,y+309,17,WHITE,314)
		_button("menu",x,y+345,314,"Cancel")
	if message!="":
		_box(Rect2(w*.5-203,h-53,406,44),INK)
		_txt(message,w*.5-194,h-23,18,GOLD,388)


func _mission_hint(b: River.Boat) -> String:
	var target := River.marker(run.mission)
	if b.first_reach&(1<<run.mission):return "Rescued!"
	if b.next>target:return "Missed"
	if target==6:
		if b.next<=4:return "Left at 100 m"
		if b.branch>=0:return "Missed"
	return "%d m"%(target*25)

func _below_voice(rect: Rect2) -> float:
	if not voice_area.has_area():return rect.position.y
	var bar := Rect2(voice_area.position/scale_ui,voice_area.size/scale_ui).grow(6)
	return bar.end.y if bar.intersects(rect) else rect.position.y

func _race() -> void:
	var b := run.boats[me]
	var wide := w>610
	var info := "%d m    •    %d saved"%[int(b.s/100),b.saved]
	var idx := int(b.s/30000)%6 if not b.finish or selected==1 else 5
	if selected==2:info += "   %d/4"%(run.order().find(b)+1)
	if selected==1:info += "    "+"♥".repeat(b.hull)
	var top := _below_voice(Rect2(14,14,217,72))
	_box(Rect2(14,top,217,72),PANEL)
	_txt(River.REGIONS[idx],26,top+29,22,MINT)
	_txt(info,26,top+55,16,WHITE,192)
	if selected!=1:
		_box(Rect2(18,top+67,209*minf(1,b.s/180000.),5),GOLD,3)
	if paused:
		_box(Rect2(w*.5-176,h*.5-96,352,192),PANEL)
		_txt("Crew still moving!" if shared else "River break",w*.5-150,h*.5-48,25,GOLD,300)
		_button("pause",w*.5-152,h*.5-27,304,"Resume",MINT)
		options.append("pause")
		_button("menu",w*.5-152,h*.5+33,304,"Leave without saving")
		return
	_button("pause",w-75,_below_voice(Rect2(w-75,78,60,44)),60,"II")
	var mission_visible := run.mission>=0 and b.s<30000
	if mission_visible:
		# Keep the mission under the odometer, clear of the browser voice bar.
		var hint := _mission_hint(b)
		_box(Rect2(14,top+78,217,37),PANEL)
		_txt("%s  •  %s"%[Wild.TITLES[run.mission],hint],19,top+103,17,MINT if b.first_reach&(1<<run.mission) else GOLD,207)
	if b.finish:
		_txt("Waiting for the fleet…" if not run.done else "Saving…",0,h*.35,27,GOLD,w,7)
		return
	var size_x := 80. if wide else 62.
	var bottom := h-95
	var right := w-size_x-17
	var line := bottom-71.
	var n := b.next
	var delta := n*2500-b.s
	var rescue := run.kind(n)==River.SAVE or (run.kind(n)==River.DROP and b.branch<0)
	var err := (0 if run.kind(n)==River.DROP else run.lane(n))-b.x
	var ready := rescue and b.cast_target!=n and delta<=1400 and absi(err)<=290 and not b.cast
	var keys := ["W","Space","S","E"] if not pad else ["A","X","B","Y"]
	_button("left",16,bottom,size_x,"‹",BLUE,73,46)
	_button("right",25+size_x,bottom,size_x,"›",BLUE,73,46)
	_button("paddle",right,bottom,size_x,("Spin" if b.air else "Paddle") if touch else keys[0]+"  Paddle",MINT,73,18)
	_button("throw",right-size_x-10,bottom,size_x,"Throw" if touch else keys[1]+"  Throw",GOLD if ready else BLUE,73,17)
	_button("brace",right,line,size_x,"Brace" if touch else keys[2]+"  Brace",CORAL if b.air else BLUE,58,17)
	if b.gift:_button("use",right-126,line,115,("" if touch else keys[3]+"  ")+River.GIFTS[b.gift],GOLD,58,16)
	var cue := ""
	var tint := WHITE
	var width := minf(348,w-181)
	var x := (w-width)*.5
	var y := maxf(123.,h*.22) if wide else 162.
	if x<237.:y = maxf(y,top+(148. if mission_visible else 105.))
	y = _below_voice(Rect2(x,y-26,width,38))+26.
	if run.tick<=0:
		_txt(str(1+int(-run.tick/20)) if run.tick> -60 else "3",0,maxf(h*.42,y+76),59,GOLD,w,9)
		cue = "Tap paddle 3 times to keep rescues"
	elif ready:
		cue = "Throw now!"
		tint = GOLD
	elif rescue and b.cast_target!=n:
		cue = "Line up  "+("‹  Left" if err<0 else "Right  ›") if absi(err)>290 else "Get ready to throw!"
	elif b.air:cue = "Brace to land!" if b.spin or b.air<9 else "Tap paddle to spin!"
	elif run.kind(n)==River.FORK:cue = "‹  Rescue    •    Falls    •    "+("Grotto" if run.cave else "Fast")+"  ›"
	elif b.flash:cue = b.note
	elif run.tick<55:cue = "Steer with arrows   •   W to paddle" if not touch and not pad else "Paddle to speed up!"
	elif run.contributions[seat]<3:cue = "Paddle or rescue %d more to save"%(3-run.contributions[seat])
	if cue!="":
		_box(Rect2(x,y-26,width,38),PANEL)
		_txt(cue,x+7,y,19,tint,width-14)
