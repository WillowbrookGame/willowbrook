extends Control
const Run := preload("res://game/dino/run.gd")
const Book := preload("res://game/dino/journal.gd")
const Field := preload("res://game/dino/field.gd")
const Trail := preload("res://game/dino/trail.gd")
const INK := Color("082326")
const PANEL := Color("093334f7")
const BLUE := Color("205954")
const WHITE := Color("fff6de")
const GOLD := Color("ffd353")
const MINT := Color("82f3b7")
const SKY := Color("b1ded0")
const CORAL := Color("ff9373")
const DRIVE := {"left":1,"right":2,"drift":4,"use":8,"scan":16}
const BONES := ["Left legs","Right legs","Spine","Ribs","Tail","Neck","Skull"]
const FOODS := ["Leaves","Fish","Berries"]
const DIET := [0,2,1,0,2,0,1,1,1,1,1,2,0,2]
const POSES := ["Stretching","Showing off","Stalking","Calling","Grazing","Dancing","Hunting","Gliding","Roaring","Tracking","Soaring","Singing","Sparkling","Diving"]
const PAINT := ["Sunset","Lagoon","Berry","Orchid"]
const REASONS := ["Snap photos","Find supplies","Open rescue gates","Survive endless stages"]
var mode := "menu"
var book: Book
var run: Run
var view: Camera3D
var stage := 0
var route := 0
var depth := 0
var specimen := 0
var cracks := 0
var part := 0
var tiles := preload("res://game/dino/sediment.gd").new()
var cursor := 0
var pick := true
var flash := 0.
var feedback := ""
var seat := 0
var people := []
var shared := false
var paused := false
var muted := false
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
	# The end stops extend past the drum's center line. Keep both outer
	# edges grabbable without changing the mapping from drag to cable angle.
	if boxes.has("carriage"):
		var rail: Rect2 = boxes.carriage
		var pad_x := 30.*scale_ui
		if rail.grow_individual(pad_x,0,pad_x,0).has_point(p):return "carriage"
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
	# In short landscape windows the roster can cover the region arrows.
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
		if route==4:_dig(run)
		elif route==5:_recover(run)
		else:_race()
		if paused:_break_panel()
		return
	if wreck():
		_wedged()
		return
	var x := 22. if size.x>=size.y else w*.5-175.
	var y := panel_top if size.x>=size.y else h-432.
	_box(Rect2(x,y+5,350,416),INK,26)
	_box(Rect2(x,y,350,416),PANEL,26)
	_box(Rect2(x+143,y+8,64,4),GOLD,2)
	match mode:
		"menu":_menu(x,y)
		"results","vote":_results(x,y)
		"album","museum","nursery":_journal(x,y)
		"lobby":
			_txt("Family expedition",x,y+49,27,GOLD,350)
			_txt(Run.REGIONS[stage]+"   /   "+Run.MODES[route],x+12,y+82,19,WHITE,326)
			for i in 4:
				var s := "Open seat"
				if i<people.size():s = ("Driver   " if not i else "Ranger   ")+str(people[i].alias)
				_txt(s,x+20,y+127+i*39,20,MINT if i==seat else WHITE,310)
			_txt("Everyone can scan and tap targets.",x,y+286,17,SKY,350)
			if seat==0:_button("start",x+18,y+304,314,"Start engine",GOLD)
			else:_txt("Waiting for the driver…",x,y+336,20,GOLD,350)
			_button("menu",x+18,y+358,314,"Leave crew")
		"waiting":
			_txt("Packing the jeep…",x,y+202,26,GOLD,350)
			_button("menu",x+18,y+354,314,"Cancel")
	if message!="":
		var mx := x if size.x<size.y else (w+x+350.)*.5-169.
		var my := y-58. if size.x<size.y else h-67.
		_box(Rect2(mx,my,338,46),INK)
		_txt(message,mx+10,my+30,18,GOLD,318)

func _below_voice(rect: Rect2) -> float:
	if not voice_area.has_area():return rect.position.y
	var bar := Rect2(voice_area.position/scale_ui,voice_area.size/scale_ui).grow(6)
	return bar.end.y if bar.intersects(rect) else rect.position.y

func _menu(x: float,y: float) -> void:
	var cleared: int = book.data[book.track(route)]
	_txt("DINO ISLAND",x+18,y+44,26,GOLD)
	_txt("%d amber"%book.data.amber,x+205,y+42,17,MINT,133)
	_button("prev",x+14,y+62,48,"<")
	_button("next",x+288,y+62,48,">")
	_txt("%d   /   %s"%[stage+1,Run.REGIONS[stage]],x+67,y+91,19,WHITE,216)
	for i in 7:
		_box(Rect2(x+71+30*i,y+108,26,5),GOLD if i==stage else (MINT if cleared&(1<<i) else BLUE),3)
	var locked := not book.unlocked(stage,route)
	var note: String = "Clear "+Run.REGIONS[stage-1]+" first" if locked else "First clear   +%d Stars"%Run.PRIZES[stage]
	if cleared&(1<<stage):note = "Cleared   /   Find missing discoveries"
	if route==4 and cleared&(1<<stage):note = BONES[stage]+"   /   Fossil recovered"
	if route==5 and not locked:note = Field.JOBS[stage]+"   /   "+("Recovered" if cleared&(1<<stage) else "+%d Stars"%Run.PRIZES[stage])
	if route==3:note = "Clear all regions first" if locked else "Great Extinction   /   Best %d"%book.data.best
	_txt(note,x+12,y+137,16,SKY,326)
	_button("route",x+14,y+148,109,(Run.MODES[route]+" >") if route<4 else "Jeep runs",GOLD if route<4 else BLUE,41,15)
	_button("site",x+129,y+148,99,"Fossil dig",GOLD if route==4 else BLUE,41,16)
	_button("tow",x+234,y+148,102,"Recovery",GOLD if route==5 else BLUE,41,16)
	if not locked:_button("solo",x+14,y+202,157,"Dig solo" if route==4 else ("Tow solo" if route==5 else "Drive solo"),GOLD,49,20)
	else:_button("first",x+14,y+202,157,"Go to frontier",MINT,49)
	_button("join",x+179,y+202,157,"Family crew",MINT,49)
	_button("album",x+14,y+264,101,"Album",BLUE,41,16)
	_button("museum",x+124,y+264,101,"Fossils",BLUE,41,16)
	_button("nursery",x+234,y+264,102,"Hatchery",BLUE,41,16)
	_button("paint",x+14,y+316,156,"Jeep   /   "+PAINT[book.data.paint],BLUE,38,16)
	_button("walk",x+179,y+316,157,"Explore camp",BLUE,38,16)
	_button("exit",x+14,y+364,156,"Fly home",SKY,38,16)
	_button("sound",x+179,y+364,157,"Sound off" if muted else "Sound on",BLUE,38,16)

func _journal(x: float,y: float) -> void:
	var id := specimen
	var key := 1<<id
	var data := book.data
	_txt({"album":"Field album","museum":"Fossil Hall","nursery":"Hatchery"}[mode],x,y+46,27,GOLD,350)
	_button("prev",x+14,y+64,50,"<")
	_button("next",x+286,y+64,50,">")
	var title: String = BONES[id] if mode=="museum" else Run.SPECIES[id]
	_txt(title,x+68,y+94,22,WHITE,214)
	var region: String = Run.REGIONS[id if mode=="museum" else int(id/2)]
	_txt(region,x,y+141,19,SKY,350)
	var detail := ""
	var tip := ""
	if mode=="museum":
		detail = "Recovered" if data.bones&key else "Missing"
		tip = "Dig on a successful expedition"
		if data.mount&key:
			detail = "Museum complete!" if data.mount==127 else "On display"
			tip = "All seven pieces build one Starhorn."
		elif data.bones&key:
			tip = "Pick the matching piece"
			for i in 3:_button("part%d"%i,x+14+109*i,y+247,103,BONES[posmod(id+i-part,7)],GOLD,53,17)
	elif mode=="nursery":
		detail = "Rescue the egg"
		tip = "Winch the nest at the finish and win."
		if data.eggs&key:
			detail = Run.FRIENDS[id]+"   /   "+Run.SPECIES[id]
			if data.released&key:
				tip = "Wild again! Look for this family on drives."
				_button("hello",x+14,y+247,322,"Call "+Run.FRIENDS[id],MINT)
			elif data.fed&key:
				tip = "Ready to join a wild herd"
				_button("release",x+14,y+247,322,"Release into the wild",MINT)
			elif data.hatch&key:
				tip = "Hungry for "+FOODS[DIET[id]].to_lower()+"!"
				for i in 3:_button("food%d"%i,x+14+109*i,y+247,103,FOODS[i],GOLD,53,17)
			else:
				tip = "Tap gently to help the shell open"
				_button("crack",x+14,y+247,322,"Hatch   %d / 3"%cracks,GOLD,54,22)
	else:
		detail = Run.RARITY[id]+"   /   "+(POSES[id] if data.shots&key else "No photo yet")
		tip = "Photo safari   /   Tap when aligned"
		_txt("Daily   /   2 species in one run    "+("Done" if data.day==book.today else "+2 Stars"),x+15,y+261,17,GOLD,320)
		_txt("Weekly   /   4 rescues in one run    "+("Done" if data.week==int((book.today+3)/7) else "+5 Stars"),x+15,y+292,17,MINT,320)
	_txt(detail,x+14,y+182,22,MINT,322)
	_txt(tip,x+14,y+218,17,WHITE,322)
	_txt("%d   /   %d"%[id+1,7 if mode=="museum" else 14],x,y+334,17,SKY,350)
	_button("menu",x+14,y+353,322,"Back to expeditions")

func _results(x: float,y: float) -> void:
	var won := book.ok and book.gain>0
	var title := "Stage clear!" if won else ("Out of repairs" if not run.hp else "Try again")
	if route==4:title = BONES[run.tier]+" recovered!" if won else "Excavation stopped"
	if route==5:title = "Vehicle recovered!" if won else "Recovery stopped"
	if mode=="vote":title = "Waiting for crew…"
	_txt(title,x+18,y+53,29,GOLD,314)
	_txt("%s   /   %d of %d %s"%[Run.REGIONS[run.tier],run.points,run.goal,"tiles" if route==4 else ("crates" if route==5 else "jobs")],x+14,y+94,20,WHITE,322)
	if won:
		_txt("+%d Stars     +%d amber"%[book.earned,book.gain],x+14,y+138,23,MINT,322)
		var find := PackedStringArray()
		if run.eggs:find.append("Egg")
		if route==5:find.append("Perfect haul!" if run.points==2 else "Tow complete")
		if run.bones:find.append("Fossil")
		if run.shots:find.append("Photo")
		_txt("   /   ".join(find),x,y+173,18,WHITE,350)
		_txt("%d safe    /    %d at risk"%[book.data.amber,book.cargo],x,y+215,20,GOLD,350)
		_button("bank",x+17,y+239,316,"Bank %d amber and return"%book.cargo,MINT,49)
		if mode!="vote" and (route==3 or stage<6):
			_button("push",x+17,y+303,316,"Press on   /   %sx amber"%str(Run.MULT[mini(4,depth+1)]*.5),GOLD,49)
			_txt("%s    /    At least %d amber"%[Run.REGIONS[mini(6,stage+1)],book.gain+5],x+15,y+385,17,SKY,320)
	else:
		var reason := "Steer into gold and tap the lit button."
		if not book.ok:reason = "Could not save this run."
		elif run.win:reason = "Help twice to earn your share."
		elif route==4:reason = "Pick thick layers. Brush the sand."
		elif route==5:reason = "Let the drum cool." if not run.hp else "Time ran out. Aim for the arrows."
		elif not run.hp:reason = "Dodge red and grab repairs."
		_txt(reason,x+14,y+163,18,CORAL,322)
		_txt("%d safe    /    %d lost"%[book.data.amber,book.cargo],x,y+212,19,SKY,350)
		_button("retry",x+17,y+276,316,"Try solo",GOLD)
		_button("menu",x+17,y+341,316,"Expeditions")

func _race() -> void:
	if not run:return
	if run.done:
		_txt("Recording discoveries…",0,h*.5,26,GOLD,w,5)
		return
	var r := run
	var row: Dictionary = r.rows[r.index]
	var k: String = row.kind
	var d := int(row.at)-r.s
	var hazard := k in Run.HAZARDS
	var scan := not r.spotted and d<=3000 and d>=1900
	var now := r.ready(seat)
	var middle := w*.5
	var tall := w<600
	var bar := _below_voice(Rect2(12,11,w-24,54))
	_box(Rect2(12,bar,w-97,52),PANEL)
	_txt("%d / %d jobs"%[r.points,r.goal],20,bar+24,18,MINT if r.points>=r.goal else WHITE,110)
	for i in 4:_box(Rect2(29+i*24,bar+33,20,9),CORAL if i<r.hp else BLUE,3)
	if not tall:
		_txt("%s    /    %s"%[Run.REGIONS[r.tier],Run.EVENTS[r.event]],142,bar+23,18,SKY,w-400)
		_box(Rect2(150,bar+33,w-418,8),BLUE,4)
		_box(Rect2(150,bar+33,(w-418)*r.s/(r.spacing*r.length),8),MINT,4)
	_txt("%s amber    %sx"%[r.amber,str(Run.MULT[mini(4,depth)]*.5)],w-246,bar+22,17,GOLD,150)
	var status := "BOOST" if r.boost else ("Release drift!" if r.slide>=6 else "%d m"%int(r.s/100))
	if shared:status = ("Drive" if r.driver==seat else "Ranger")+"   /   %d helps"%r.credit[seat]
	_txt(status,w-246,bar+43,16,WHITE,150)
	_button("pause",w-73,bar,61,"II",SKY,52,23)
	var high := bar+61
	var aim := r.target(r.index,r.tick)
	var cue: String = Trail.SIGNS[k]
	var tone := CORAL if hazard else (MINT if now else GOLD)
	if k=="fork":cue = "<  BONUS     REPAIR  >"
	elif hazard:cue = "DODGE   "+k.to_upper()
	elif now:cue = ("PERFECT   " if d<=720+r.v and absi(aim-r.x)<=120 else "TAP   ")+cue
	elif k in Run.WORK and r.tick<r.retry_at[seat]:cue = "Wait…"
	else:
		if aim-r.x>r.width():cue += "   >>"
		elif aim-r.x< -r.width():cue = "<<   "+cue
	_box(Rect2(middle-135,high,270,61),PANEL)
	_txt(cue+"    %d m"%ceili(d*.01),middle-131,high+26,20,tone,262)
	var track := high+44
	_box(Rect2(middle-112,track-4,224,8),BLUE,4)
	if k=="fork":
		_box(Rect2(middle-110,track-5,78,10),GOLD,4)
		_box(Rect2(middle+32,track-5,78,10),MINT,4)
	else:
		var span := 38. if hazard else r.width()*.14
		_box(Rect2(middle+aim*.14-span,track-5,2*span,10),tone,5)
		if now:_box(Rect2(middle+aim*.14-17,track-6,34,12),GOLD,4)
	draw_circle(Vector2(middle+.14*r.x,track),10,INK)
	draw_circle(Vector2(middle+.14*r.x,track),7,WHITE)
	var bottom := h-97
	var bw := 78. if tall else 96.
	_button("left",12,bottom,bw,"<",SKY,81,34)
	_button("right",20+bw,bottom,bw,">",SKY,81,34)
	_button("drift",12,bottom-63,bw*2+8,"Drift" if touch else ("A  Drift" if pad else "W  Drift"),GOLD if r.slide else BLUE,52)
	var action: String = Trail.SIGNS[k] if k in Run.WORK else "STEER"
	if not touch and k in Run.WORK:action = ("X  " if pad else "Space   ")+action
	_button("use",w-2*bw-20,bottom,2*bw+8,action,MINT if now else BLUE,81,23)
	_button("scan",w-2*bw-20,bottom-63,2*bw+8,"Spotted!" if r.spotted else ("Scan" if touch else ("Y  Scan" if pad else "S  Scan")),GOLD if scan else BLUE,52)
	if r.tick<0:
		var tip := "Line up the dots. Tap green!"
		if shared and seat!=0:tip = "Scan gold. Tap green to help!"
		if route==3:tip = "Extinction   /   Stage %d"%(depth+1)
		_txt(str(ceili(-r.tick*.05)),0,h*.44,46,GOLD,w,6)
		_txt(tip,0,h*.44+32,21,WHITE,w,6)
	elif flash>t:
		_txt(feedback,0,high+89,21,CORAL if r.tag<0 else GOLD,w,5)
	elif r.index==1 and stage==0:
		_txt("Scan gold, then tap green!",0,high+89,19,WHITE,w,5)

func _break_panel() -> void:
	var middle := w*.5
	if paused:
		draw_rect(Rect2(0,0,w,h),Color(0,0,0,.55))
		boxes.clear()
		options.clear()
		_box(Rect2(middle-176,h*.5-109,352,218),PANEL)
		_txt("Crew still driving" if shared else "Trail break",middle-165,h*.5-65,25,GOLD,330)
		var advice := "Drift to turn faster. Release to boost."
		if route==4:advice = "Pick hits a cross. Brush one tile safely."
		if route==5:advice = "Slide the winch. Avoid head-on hits!"
		_txt(advice,middle-160,h*.5-32,16,WHITE,320)
		_button("resume",middle-152,h*.5-10,151,"Continue",MINT)
		_button("sound",middle+7,h*.5-10,145,"Sound off" if muted else "Sound on",BLUE,44,16)
		_button("menu",middle-152,h*.5+48,304,"Quit and lose unbanked amber")

func _field_bar(r: Field,info: String) -> float:
	var y := _below_voice(Rect2(12,9,w-24,51))
	_box(Rect2(12,y,w-93,51),PANEL)
	_txt(Run.MODES[route]+"   /   "+Run.REGIONS[r.tier],22,y+22,18,GOLD,w-233.)
	_txt(info,22,y+42,16,WHITE,w-233.)
	_txt("Condition",w-205,y+21,15,SKY,114)
	for i in 4:_box(Rect2(w-197+i*26,y+30,22,10),CORAL if i<r.hp else BLUE,3)
	_button("pause",w-70,y,58,"II",SKY,50,22)
	return y+56

func _dig(r: Field) -> void:
	var y := _field_bar(r,"%d moves left    /    %d of %d tiles clear"%[r.moves,r.points,r.goal])
	var span := minf(h*.64,w*.86)
	var start := Vector2((w-span)*.5,(h-span)*.5)
	var unit := span/r.side
	var border := Rect2(start,Vector2.ONE*span)
	for i in 4:
		var a := border.position
		var b := border.end
		draw_line([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)][i],[Vector2(b.x,a.y),b,Vector2(a.x,b.y),a][i],GOLD,4.)
	tiles.draw_to(self,r,start,unit)
	for i in r.goal:
		var rect := Rect2(start+Vector2(i%r.side,int(i/r.side))*unit,Vector2.ONE*unit)
		boxes["tile%d"%i] = Rect2(rect.position*scale_ui,rect.size*scale_ui)
		var n: int = r.soil[i]
		if n>1:_txt(str(n),rect.position.x,rect.get_center().y+6,23,WHITE,unit,3)
		if r.hit and i in r.cracked:draw_rect(rect.grow(-2.),CORAL,false,4.)
	if not touch:
		var cells := r.cross_at(cursor) if pick else [cursor]
		for i in cells:
			var rect: Rect2 = boxes["tile%d"%i]
			draw_rect(Rect2(rect.position/scale_ui,rect.size/scale_ui).grow(-4.),WHITE if cursor==i else MINT,false,3.)
	if r.done:return
	var tip := "Pick clears a cross. Avoid hitting gold sand." if pick else "Brush a single layer. Clear every tile."
	if r.hit:tip = "Cracked a fossil! Brush the gold sand."
	if not touch:tip = "Pick rock in a +, brush sand.   Y / Tab   Switch"
	if y>start.y:tip = "Pick rock, brush sand."
	var by := h-79.
	_box(Rect2(w*.5-199,by-7,398,76),PANEL)
	_txt(tip,w*.5-189,by+12,15,CORAL if r.hit else WHITE,378)
	_button("pick",w*.5-188,by+20,183,"Pick   +",GOLD if pick else BLUE,40)
	_button("brush",w*.5+5,by+20,183,"Brush",MINT if not pick else BLUE,40)

func wreck() -> bool:
	return mode=="results" and run is Field and run.mode==Field.TOW and run.wedged

func _wedged() -> void:
	var mid := w*.5
	var y := h-154.
	_box(Rect2(mid-199,y,398,141),PANEL,22)
	_txt("Jeep wedged!",mid-180,y+34,25,CORAL,360)
	_txt(("Try a wider angle   /   %d loose amber lost"%book.cargo) if book.cargo else "Pull around the rock at a wider angle.",mid-186,y+61,16,WHITE,372)
	_button("retry",mid-185,y+75,209,"Restart solo",GOLD,49,19)
	_button("menu",mid+33,y+75,152,"Camp",BLUE,49,18)

func _project(x: float,y: float,z: float) -> Vector2:
	return view.unproject_position(Vector3(x,y,z))/scale_ui

func _warn(r: Field) -> bool:
	var origin := Vector2(r.x,r.z)
	var axis := Vector2(r.target_x-r.x,r.RAIL_Z-r.z).normalized()
	var nearest := 10000.
	for b in r.rocks:
		var delta := Vector2(b[0],b[1])-origin
		var forward := delta.dot(axis)
		var across := absf(delta.cross(axis))
		var radius := b[2]+80. as float
		if forward<=0. or across>=radius:continue
		var offset := sqrt(radius*radius-across*across)
		if offset<=.8*radius:continue
		nearest = minf(nearest,forward-offset)
	if nearest>950.:return false
	var impact := (origin+axis*nearest)*.01
	var p := _project(impact.x,.85,impact.y)
	var color := Color("ff573c")
	draw_arc(p,12.,0.,TAU,20,INK,6.)
	draw_arc(p,12.,0.,TAU,20,color,3.)
	for side: int in [-1,1]:
		var v := Vector2(5.,5.*side)
		draw_line(p-v,p+v,INK,5.)
		draw_line(p-v,p+v,color,3.)
	return true

func _recover(r: Field) -> void:
	var mid := w*.5
	var top := _below_voice(Rect2(10,8,w-20,53))
	var tall := w<704
	var left_width := 178. if tall else 221.
	_box(Rect2(10,top,left_width,54),PANEL)
	_txt(r.JOBS[r.tier],20,top+23,19,GOLD,left_width-20.)
	_txt(r.LOADS[r.tier],20,top+44,15,WHITE,left_width-20.)
	var right := w-235.
	_box(Rect2(right,top,162,54),PANEL)
	_txt("%d s"%ceili(r.time_left/20.),right+6,top+24,19,CORAL if r.time_left<200 else WHITE,58)
	_txt("%d / 2 crates"%r.points,right+65,top+23,15,GOLD,92)
	for j in 4:_box(Rect2(right+12+j*36,top+34,31,9),CORAL if j<r.hp else BLUE,4)
	_button("pause",w-63,top,53,"II",SKY,54,21)
	var meter := top+60. if tall else top
	_box(Rect2(mid-115,meter,230,54),PANEL)
	var heat := CORAL if r.strain>69 else GOLD if r.strain>38 else MINT
	_txt("DRUM HEAT    %d%%"%r.strain,mid-105,meter+23,16,heat,210)
	_box(Rect2(mid-98,meter+32,196,10),BLUE,5)
	if r.strain:_box(Rect2(mid-98,meter+32,1.96*r.strain,10),heat,5)
	if r.done:return
	var a := _project(-10.,1.,6.25)
	var b := _project(10.,1.,6.25)
	var grip := a.lerp(b,.5+r.anchor*.0005)
	var rail := Rect2(a.x,a.y-32.,b.x-a.x,64.)
	boxes["carriage"] = Rect2(rail.position*scale_ui,rail.size*scale_ui)
	var danger := _warn(r) if not r.recovered else false
	if not r.recovered:
		var c := CORAL if danger else WHITE
		var v := _project(r.x*.01,.85,r.z*.01)
		if absi(r.target_x-r.anchor)>54:
			var aim := a.lerp(b,.5+r.target_x*.0005)
			draw_dashed_line(v,aim,c,1.6,8.)
		var offset := clampf((b.x-a.x)*.057,22.,37.)
		for s: int in [-1,1]:
			var p := grip+Vector2((offset+2.6*sin(t*6.))*s,0)
			var q := p+Vector2(9*s,0)
			for j: int in [-1,1]:
				draw_line(p+Vector2(0,8*j),q,INK,7.)
				draw_line(p+Vector2(0,8*j),q,c,3.)
	for i in r.vents.size():
		if r.vent_phase(i)<67:continue
		var p := _project(r.vents[i][0]*.01,.5,r.vents[i][1]*.01)
		var radius := (b.x-a.x)*.0745
		draw_arc(p,radius,0,TAU,22,CORAL if r.vent_phase(i)>=96 else GOLD,3.)
		_txt("!",p.x-15,p.y+7,23,WHITE,30,4)
	var by := h-73.
	var width := minf(156.,w*.224)
	var label := "Slide the drum. Reel to the arrows."
	if not touch:label = "Stick to slide. A to center." if pad else "A / D   Slide     W   Center"
	if r.started:label = "Two crates   /   +25 amber each" if r.points<2 else "Reel to the arrows"
	if r.muddy() and r.pulling:label = "Mud! Keep pulling"
	if r.tide() and r.started:label = "Current   >>>" if r.tide()>0 else "<<<   Current"
	if r.strain>69:label = "Release Reel to cool!"
	if r.notice:label = r.note
	if danger and not r.recovered:label = "Rock ahead! Slide the drum" if touch else ("Rock ahead! Stick to slide" if pad else "Rock ahead! Slide with A / D")
	if r.braking:label = "Brake locked"
	var inner := minf(366.,w-2.*width-46.)
	_box(Rect2(mid-inner*.5,by+9,inner,43),PANEL)
	_txt(label,mid-inner*.5+8,by+37,17,CORAL if danger else WHITE,inner-16)
	_button("scan",10,by,width,"Brake" if touch else ("Y   Brake" if pad else "S   Brake"),SKY,61,19)
	_button("use",w-width-10,by,width,"Cooling" if r.cooldown else ("Reel" if touch else ("X   Reel" if pad else "Space   Reel")),CORAL if r.strain>69 else GOLD,61,20)
