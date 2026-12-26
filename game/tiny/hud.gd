extends CanvasLayer
const P := preload("paint.gd")
const Fit := preload("res://game/hud_fit.gd")
var font := FontVariation.new()
const INK := Color("173d46")
const FOREST := Color("125758")
const IVORY := Color("fff5d6")
const MELON := Color("ffa537")
const GREEN := Color("a4ed8c")
var host: Node
var board := Control.new()
var stick := preload("res://game/movement_thumbstick.gd").new()
var jump := Button.new()
var use := Button.new()
var book := Button.new()
var retry := Button.new()
var choices: Array[Button]=[]
var page := ""
var selected := 0
var scale_ui := 1.
var extent := Vector2.ZERO
var mobile := false
var wide := true
var goal := ""
var cue := Vector2.ZERO
var message := ""
var ttl := 0.
var compact := false
var origin := Vector2.ZERO
var menu_scale := 1.
var voice: JavaScriptObject
var voice_check := 0.
var voice_left := INF
var voice_bottom := 0.

func setup(game: Node) -> void:
	host=game
	if OS.has_feature("web"):
		voice=JavaScriptBridge.get_interface("document").getElementById("family-voice")
	font.base_font=preload("res://game/mail_dash/post.woff2")
	font.variation_opentype={TextServerManager.get_primary_interface().name_to_tag("wght"):580}
	board.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.draw.connect(_draw)
	mobile=Fit.touch_available()
	add_child(stick)
	stick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	for b: Button in [jump,use,book,retry]: _style(b,b in [jump,use])
	jump.button_down.connect(host.jump)
	use.pressed.connect(host.interact)
	book.pressed.connect(open.bind("map"))
	retry.pressed.connect(host.retry)
	for i in 8:
		var b := Button.new()
		_style(b,false)
		choices.append(b)
		b.pressed.connect(_choose.bind(i))
		b.hide()
	use.hide()
	locked(false)

func skin(c: Color,r: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color=c
	box.set_corner_radius_all(r)
	box.shadow_size=3
	box.shadow_offset=Vector2(0,3)
	box.shadow_color=Color("102a3348")
	return box

func _style(b: Button,primary: bool) -> void:
	add_child(b)
	b.focus_mode=Control.FOCUS_NONE
	b.clip_text=true
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",font)
	_colors(b,MELON if primary else INK,INK if primary else IVORY)

func _colors(b: Button,bg: Color,fg: Color) -> void:
	for k in ["normal","hover","pressed","disabled"]:
		b.add_theme_stylebox_override(k,skin(bg.lightened(.12) if k=="hover" else bg.darkened(.08) if k=="pressed" else bg,18))
	for k in ["font_color","font_hover_color","font_pressed_color","font_disabled_color"]: b.add_theme_color_override(k,fg)

func _place(b: Button,words: String,at: Vector2,size: Vector2,fs: int,s: float) -> void:
	b.text=words
	_fit_label(b,words,roundi(fs*s),size.x*s)
	b.position=at*s
	b.size=size*s

func _fit_label(b: Button,words: String,fs: int,width: float) -> void:
	while fs>8 and font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>width-10: fs-=1
	b.add_theme_font_size_override("font_size",fs)

# Voice lives outside the Godot canvas and stays connected during travel.
# Only reflow when the browser changes the size of its control strip.
func _process(dt: float) -> void:
	if voice==null: return
	voice_check-=dt
	if voice_check>0: return
	voice_check=.33
	var box: JavaScriptObject=voice.getBoundingClientRect()
	var units := extent.x / maxf(1.,float(JavaScriptBridge.get_interface("window").innerWidth))
	var left := float(box.left)*units if not voice.hidden else INF
	var bottom := float(box.bottom)*units if not voice.hidden else 0.
	if left==voice_left and bottom==voice_bottom: return
	voice_left=left
	voice_bottom=bottom
	if page!="": _arrange()
	board.queue_redraw()

func fit() -> void:
	var size := get_viewport().get_visible_rect().size
	scale_ui=maxf(.5,minf(Fit.touch_scale(get_viewport()),minf(size.x/326.,size.y/296.)))
	extent=size/scale_ui
	wide=extent.x>640.
	compact=extent.y<422.
	if mobile: stick.fit_hud(size.x,scale_ui)
	var lift := 20. if wide else (145. if extent.x<505 else 16.)
	var y := extent.y-lift-44.
	var mid := extent.x*.5
	_place(book,"Map" if mobile else "Map  ·  Tab",Vector2(mid-95,y),Vector2(99,44),15,scale_ui)
	_place(retry,"Retry" if mobile else "Retry  ·  R",Vector2(mid+11,y),Vector2(87,44),15,scale_ui)
	var w := 131. if wide else 119.
	_place(jump,"Jump",Vector2(extent.x-w-15,extent.y-83),Vector2(w,65),21,scale_ui)
	_place(use,"",Vector2(extent.x-w-23,extent.y-145),Vector2(w+8,54),17,scale_ui)
	if page!="": _arrange()
	board.queue_redraw()

func locked(value: bool) -> void:
	for b: Button in [jump,use,book,retry]: b.disabled=value
	book.visible=page==""
	retry.visible=page==""
	jump.visible=mobile and page==""
	stick.visible=jump.visible
	if value: use.hide()
	for i in choices.size(): choices[i].visible=page=="map" or page!="" and i==0 or page=="won" and i==1
	board.queue_redraw()

func flash(text: String,seconds:=2.) -> void:
	message=text
	ttl=seconds

func update_play(dt: float,text: String,prompt: String,target: Vector3) -> void:
	ttl=maxf(0.,ttl-dt)
	var line := target-(host.player.position as Vector3)
	cue=Vector2(line.x,line.z)
	goal=text
	use.visible=prompt!=""
	if use.visible:
		var label := prompt+("" if mobile else ("  X" if host.pad.device>=0 else "  E"))
		if use.text!=label:
			use.text=label
			_fit_label(use,label,roundi(17*scale_ui),use.size.x)
	jump.visible=mobile and host.silk<0 and host.ride!=6
	jump.text="Burst" if host.ride==4 else host.Craft.HINT[host.ride]
	board.queue_redraw()

func open(which: String) -> void:
	if host.modal or host.exiting: return
	page=which
	selected=host.area if page=="map" else 0
	host._clear()
	host._lock()
	_arrange()

func close() -> void:
	page=""
	host._clear()
	host._lock()

func _arrange() -> void:
	var size := get_viewport().get_visible_rect().size
	var reserve := minf(voice_bottom*scale_ui,size.y*.36)
	menu_scale=minf(scale_ui*1.13,minf(size.x/496.,(size.y-reserve)/385.))
	origin=(size/menu_scale-Vector2(466,354))*.5
	origin.y=maxf(origin.y,(reserve+6.*scale_ui)/menu_scale)
	if page=="map":
		for i in 8:
			var word: String
			if i<6:
				word=host.PLAN.data.areas[i]
				if i<5 and host.bits&(1<<i): word="✓  "+word
				if i==host.area and host.finished: word="Replay   •   %.1f s"%float(host.records[i])
				if i in host.swarm.trails: word="✦ "+word
				if i==5 and host.invited!="": word="Bell!   "+word
			else: word="Keep exploring" if i==6 else ("Grow & return" if host.bits&4096 else "Leave safely")
			var pos := origin+Vector2(19+218*(i%2),89+55*(i/2)+(9 if i>=6 else 0))
			_place(choices[i],word,pos,Vector2(210,48),16,menu_scale)
			_colors(choices[i],MELON if i==selected else FOREST if i<6 else INK,INK if i==selected else IVORY)
	else:
		if page=="won":
			_place(choices[0],"Grow big!",origin+Vector2(19,277),Vector2(210,54),22,menu_scale)
			_place(choices[1],"Stay tiny",origin+Vector2(237,277),Vector2(210,54),22,menu_scale)
			_colors(choices[1],MELON if selected==1 else INK,INK if selected==1 else IVORY)
		else:
			_place(choices[0],"Let's go!",origin+Vector2(117,277),Vector2(232,54),23,menu_scale)
		_colors(choices[0],MELON if selected==0 else INK,INK if selected==0 else IVORY)
	board.queue_redraw()

func navigate(key: int,joy: int) -> bool:
	if key in [KEY_TAB,KEY_ESCAPE] or joy==JOY_BUTTON_B:
		close()
	elif key in [KEY_ENTER,KEY_SPACE,KEY_E] or joy in [JOY_BUTTON_A,JOY_BUTTON_X]:
		_choose(selected)
	elif page=="won" and (key in [KEY_LEFT,KEY_RIGHT] or joy in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]):
		selected=selected^1
		_arrange()
	elif page=="map" and (joy>=0 or key!=0):
		if key in [KEY_LEFT,KEY_RIGHT] or joy in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]: selected=selected^1
		if key==KEY_UP or joy==JOY_BUTTON_DPAD_UP: selected=(selected+6)%8
		if key==KEY_DOWN or joy==JOY_BUTTON_DPAD_DOWN: selected=(selected+2)%8
		_arrange()
	else: return false
	return true

func _choose(i: int) -> void:
	if page=="" or host.modal or host.exiting: return
	if page=="won" and i==0 or page=="map" and i==7:
		host.leave()
		return
	if page=="map" and i<6 and (i!=host.area or host.finished):
		host.visit(i)
		return
	close()

func _text(words: String,at: Vector2,fs: int,c: Color,width: float,center:=false) -> void:
	while fs>10 and font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>width: fs-=1
	board.draw_string(font,at,words,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,width,fs,c)

func _daisy(at: Vector2,r: float,col: Color) -> void:
	for i in 8: board.draw_circle(at+Vector2.RIGHT.rotated(i*PI*.25)*r*.65,r*.33,col)
	board.draw_circle(at,r*.47,MELON)
	board.draw_circle(at-Vector2.ONE*r*.11,r*.117,IVORY)

func _draw() -> void:
	if page!="":
		_draw_page()
		return
	board.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*scale_ui)
	var w := 313. if wide else minf(extent.x-157,282.)
	var top := 0.
	if voice_left<232.: top=voice_bottom
	else: w=minf(w,voice_left-20.)
	board.draw_set_transform(Vector2(0,top*scale_ui),0,Vector2.ONE*scale_ui)
	var scoring: bool=host.area!=5
	var card := Rect2(12,13,w,110 if scoring else 78)
	board.draw_style_box(skin(INK,21),card)
	_text(host.PLAN.data.areas[host.area],Vector2(27,40),21,IVORY,w-85)
	_text("%d / 5"%host.count(host.bits&31),Vector2(w-42,40),17,P.GOLD,51)
	board.draw_circle(Vector2(36,65),14,GREEN)
	if cue.length()>.6:
		var a := cue.angle()
		var poly := PackedVector2Array()
		for v: Vector2 in [Vector2(9,0),Vector2(-7,-7),Vector2(-4,0),Vector2(-7,7)]: poly.append(Vector2(36,65)+v.rotated(a))
		board.draw_colored_polygon(poly,INK)
	else: board.draw_circle(Vector2(36,65),5,INK)
	_text(goal,Vector2(57,70),16,GREEN,w-54)
	if scoring: _score(w)
	if ttl>0:
		var length := minf(font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+40,extent.x-28.)
		var y := 24. if extent.x>length+694. else (130. if scoring else 102.)
		y=maxf(y,voice_bottom+7.-top)
		board.draw_style_box(skin(IVORY,18),Rect2((extent.x-length)*.5,y,length,39))
		_text(message,Vector2((extent.x-length)*.5+8,y+26),19,INK,length-16,true)
	board.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*scale_ui)
	if host.pulse>0. or host.spark>0. or host.boost>0.:
		_accents()
	if host.silk>=0.: _directions()
	if not mobile and extent.x>745:
		board.draw_style_box(skin(INK,16),Rect2(12,extent.y-60,255,40))
		var help: String="Move   WASD   /   "+("Burst" if host.ride==4 else str(host.Craft.HINT[host.ride]))+"   Space"
		if host.silk>=0 or host.ride==6: help="Steer   A / D   or   ← / →"
		_text(help,Vector2(18,extent.y-34),16,IVORY,243,true)
	if host.chase:
		var danger := clampf((host.world.cleaner.position.z-host.player.position.z)/12.,0.,1.)
		board.draw_style_box(skin(INK,9),Rect2(extent.x*.5-88,extent.y-89,176,15))
		board.draw_style_box(skin(P.CORAL if danger<.41 else GREEN,6),Rect2(extent.x*.5-85,extent.y-86,170.*danger,9))

func _score(w: float) -> void:
	var score: float=host.run_time+host.faults*3.
	var value: String="%.1f s"%score
	var tag: String="Gold  %ds"%int(host.PAR[host.area])
	var amount:=0
	var total:=5
	var col:=P.GOLD
	match host.area:
		0:
			var rail=host.world.express
			amount=rail.done
			tag="Lift"
			if host.silk>=0 or rail.cleared:
				tag="Bugs"
				amount=rail.caught
		1:
			total=3
			amount=host.count(host.sugar)
			tag="Sugar"
		2:
			amount=host.count(host.surf)
			tag="Surf"
			if not host.pancakes:
				tag="Climb"
				amount=clampi(floori(host.player.position.y/1.31),0,5)
		3:
			amount=host.count(host.gates)
			tag="Gates"
			if host.lap>0.:
				value="%.1f s"%host.lap
				col=P.CORAL if host.lap<3. else GREEN
			elif host.ride==6:
				tag="Wind"
				value=">>> " if host.wind>0 else "<<< "
		4:
			amount=host.world.hazards.stamina
			total=3
			tag="Lives"
			col=P.CORAL
	if host.finished:
		tag=host.medal
		col=P.GOLD if tag=="Gold" else (P.ICE if tag=="Silver" else MELON)
	board.draw_line(Vector2(26,86),Vector2(w-4,86),Color("ffffff38"),1.3)
	_text(tag,Vector2(26,111),16,IVORY,54)
	var gap:=minf((w-132.)/total,25.)
	for i in total:
		var at:=Vector2(82+(i+.5)*gap,104)
		var r:=minf(7.,.38*gap)
		board.draw_circle(at,r,Color("0a2734"))
		if i<amount:
			board.draw_circle(at,r,col)
			board.draw_circle(at-Vector2.ONE*r*.26,r*.25,IVORY)
	_text(value,Vector2(w-58.,111),17,col,61,true)

func _accents() -> void:
	var hit: bool=host.pulse>0.
	var fraction: float=minf(1.,host.pulse*2.3 if hit else maxf(host.spark*2.3,host.boost))
	var tint:=P.CORAL if hit else P.GOLD
	tint.a=.66*fraction
	for i in 24:
		var t:=fposmod(i*.414+host.clock*1.74,1.)
		var at:=Vector2(0. if i%2 else extent.x,fposmod(i*.313,1.)*extent.y)
		var v:=(extent*.5-at).normalized()
		board.draw_line(at+v*t*37.,at+v*(5.+t*37.+fraction*(i%4+1)*12.),tint,2.7,true)

func _directions() -> void:
	var rail=host.world.express
	if rail.next>=5: return
	var side: float=host.Rail.SIDE[rail.next]
	var p:=Vector2(extent.x*(.5+.211*side),extent.y*.456)
	for i in 2:
		var x:=side*(i*19.+sin(host.clock*7.)*4.)
		var arrow:=PackedVector2Array([p+Vector2(x,-14),p+Vector2(x+side*12,0),p+Vector2(x,14)])
		board.draw_polyline(arrow,INK,10.,true)
		board.draw_polyline(arrow,P.GOLD,5.,true)

func _draw_page() -> void:
	board.draw_rect(Rect2(Vector2.ZERO,get_viewport().get_visible_rect().size),Color("0c263972"))
	board.draw_set_transform(origin*menu_scale,0,Vector2.ONE*menu_scale)
	board.draw_style_box(skin(IVORY,33),Rect2(0,0,466,354))
	if page=="map":
		_daisy(Vector2(38,38),21,P.CORAL)
		_text("Tiny trails",Vector2(71,45),32,INK,206)
		_text("%d of 5 parts"%host.count(host.bits&31),Vector2(283,42),21,FOREST,165,true)
		_text("Home   %d / 4     •     Friends   %d / 3     •     Supplies   %d / 4"%[host.home,host.count((host.bits>>9)&7),host.count((host.bits>>5)&15)],Vector2(12,73),16,FOREST,442,true)
		var foot := "Glowbugs   %d / 5   •   Complete a perfect trail to hatch one"%host.swarm.trails.size()
		if host.area<5:
			foot="Gold under %d s   •   Mistakes add 3 s"%int(host.PAR[host.area])
			if host.records.has(host.area): foot+="   •   Best %.1f"%float(host.records[host.area])
			if host.area not in host.swarm.trails:
				var trick: String="all 5 fireflies" if host.area==0 else ("all 5 hoops" if host.area in [2,3] else "no hits")
				foot="Gold %ds  •  Hatch a glowbug with %s + no mistakes"%[int(host.PAR[host.area]),trick]
		_text(foot,Vector2(11,337),15,INK,444,true)
	else:
		var won := page=="won"
		for i in 2:
			_daisy(Vector2(53+i*360,53),26,P.ROSE if i else P.CORAL)
			_daisy(Vector2(30+i*406,89),11,GREEN)
		_text("MOONWATER MUSEUM",Vector2(0,41),16,FOREST,466,true)
		_text("You fixed the" if won else "The Incredible",Vector2(58,86),38,INK,350,true)
		_text("Shrinking Machine!" if won else "Shrinking Adventure",Vector2(12,130),44,INK,442,true)
		var lines := ["Zap! You're as tiny as an ant.","Ride three bugs. Catch the silk lift.","Win five parts to fix the machine."] if not won else ["Your pocket ray is ready.","Open your Backpack in Town to shrink","and visit your tiny home again."]
		for i in 3: _text(lines[i],Vector2(19,174+i*30),21,FOREST,428,true)
		_text("Your home and friends will be here when you return." if won else "Map lets you leave safely at any time",Vector2(18,259),15,INK,430,true)
