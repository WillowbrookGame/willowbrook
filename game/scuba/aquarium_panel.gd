extends Control
## The live aquarium is also the Dive Master's assignment board.
const TANK := preload("res://game/scuba/aquarium.gd")
const MISSION := preload("res://game/scuba/photo_missions.gd")
const UI := preload("res://game/scuba/dive_style.gd")
const FIT := preload("res://game/hud_fit.gd")
const PALE := Color("#abdadf")
var tank := TANK.new()
var action := Button.new()
var back := Button.new()
var feed := Button.new()
var _shop: Node3D
var _account: Node
var _profile: RefCounted
var _state := {}
var _stage := SubViewportContainer.new()
var _sheet := Panel.new()
var _title := Label.new()
var _summary := Label.new()
var _number := Label.new()
var _task := Label.new()
var _reward := Label.new()
var _note := Label.new()
var _names: Array[Label] = []
var _areas: Array[Label] = []
var _checks: Array[Label] = []
var _rows: Array[Panel] = []
var _waiting := false

func display(shop: Node3D,profile: RefCounted,account: Node) -> void:
	_shop=shop
	_profile=profile
	_account=account
	if account!=null: account.survey_reply.connect(_reply)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.mouse_filter=MOUSE_FILTER_IGNORE
	bg.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	var sea := GradientTexture2D.new()
	sea.gradient=Gradient.new()
	sea.gradient.colors=PackedColorArray([Color("#146379"),Color("#062338")])
	sea.fill=GradientTexture2D.FILL_RADIAL
	sea.fill_from=Vector2(.3,.42)
	sea.fill_to=Vector2(.94,.92)
	sea.width=256
	sea.height=256
	bg.texture=sea
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_stage)
	_stage.stretch=true
	_stage.mouse_filter=MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.own_world_3d=true
	view.transparent_bg=true
	view.msaa_3d=Viewport.MSAA_2X
	_stage.add_child(view)
	view.add_child(tank)
	var cam := Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect=Camera3D.KEEP_WIDTH
	cam.size=4.31
	cam.position=Vector3(0,1.4,5)
	cam.rotation_degrees.x=-2.2
	cam.environment=Environment.new()
	cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color=Color("#dcf5ff")
	cam.environment.ambient_light_energy=.92
	view.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-36,-27,0)
	sun.light_energy=.85
	view.add_child(sun)
	_sheet.add_theme_stylebox_override("panel",UI.box(Color("#082d43"),23,Color("#3693a2"),2))
	add_child(_sheet)
	for label in [_title,_summary,_number,_task,_reward,_note]:
		add_child(label)
		label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter=MOUSE_FILTER_IGNORE
		label.clip_text=true
	for i in 2:
		var row := Panel.new()
		_rows.append(row)
		add_child(row)
		_names.append(Label.new())
		_areas.append(Label.new())
		_checks.append(Label.new())
		for l in [_names[i],_areas[i],_checks[i]]:
			add_child(l)
			l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		_checks[i].horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_title.text="Reef aquarium"
	_note.add_theme_constant_override("line_spacing",0)
	_number.modulate=UI.GOLD
	_summary.modulate=PALE
	_reward.modulate=UI.GOLD
	_note.modulate=UI.FOAM
	_note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	for b in [action,back,feed]:
		b.clip_text=true
		add_child(b)
	back.text="Back"
	feed.text="Feed fish"
	feed.pressed.connect(tank.feed)
	back.pressed.connect(shop.close_modal)
	action.pressed.connect(_act)
	resized.connect(_layout)
	_refresh()
	_layout()
	if not action.disabled: action.grab_focus()
	else: back.grab_focus()

func _refresh() -> void:
	_state=MISSION.read(_profile,_account)
	action.disabled=_waiting or _state.is_empty()
	if _state.is_empty():
		_task.text="Sign in to take a mission."
		feed.disabled=true
		return
	var done: int = _state.done
	var shots: int = _state.shots
	var targets := MISSION.pair(done)
	tank.decorate(_shop._tank.storm_log)
	tank.fill(done)
	_shop._tank.fill(done)
	feed.disabled=done==0
	_summary.text="%d / 5 species   ·   %d / 5 relics   ·   %d fish" % [mini(done,5),mini(done,5),tank.fish.size()]
	_number.text="PHOTO MISSION   %02d" % (done+1)
	_task.text="Both photos ready!" if shots==3 else "Bring back two photos"
	for i in 2:
		var got: bool = shots>=0 and (shots & (1<<i))!=0
		_names[i].text=targets[i].name
		_areas[i].text=targets[i].zone
		_areas[i].modulate=PALE
		_checks[i].text="✓" if got else ("%02d"%(i+1))
		_checks[i].modulate=UI.FOAM if got else UI.GOLD
		_rows[i].add_theme_stylebox_override("panel",UI.box(Color("#116459") if got else Color("#114257"),12))
	var prize := "%s + %s" % [targets[0].name,targets[1].relic] if done<5 else ("Another "+str(targets[0].name) if done<15 else "Reef collection complete")
	_reward.text="%s   ·   +%d Stars" % [prize,int(MISSION.ROUTE.data.stars)]
	action.text="Saving…" if _waiting else ("Take mission" if shots<0 else ("Add to aquarium" if shots==3 else "Start dive"))
	_note.text="Find both subjects with Sonar.\nHold steady, then press Photo." if shots!=3 else "Turn in both photos for your reward."

func _act() -> void:
	if _waiting or _state.is_empty(): return
	if _state.shots in [0,1,2]:
		_shop._start_trip()
		return
	var subject := "start" if _state.shots<0 else "claim"
	if not MISSION.submit(_profile,_account,subject,_state.done):
		_note.text="Could not save. Please try again."
		return
	if _account!=null:
		_waiting=true
		_refresh()
	else: _reply(subject,true,"")

func _reply(subject: String,ok: bool,text: String) -> void:
	_waiting=false
	_refresh()
	if not ok: _note.text=text
	elif subject=="claim":
		_note.text="Mission complete!  +%d Stars" % int(MISSION.ROUTE.data.stars)
		tank.feed()
	if not action.disabled: action.grab_focus()

func _place(node: Control,rect: Rect2,s: float,origin: Vector2,font:=0) -> void:
	if font>0: node.add_theme_font_size_override("font_size",roundi(font*s))
	node.position=origin+rect.position*s
	node.size=rect.size*s

func _layout() -> void:
	if _rows.size()!=2: return
	if size.x<=0 or size.y<=0: return
	var portrait := size.x<size.y
	var compact := not portrait and (size.x/FIT.touch_scale(get_viewport())<800 or size.aspect()<1.6)
	var canvas := Vector2(360,680) if portrait else (Vector2(690,366) if compact else Vector2(954,474))
	var s := minf(size.x/canvas.x,size.y/canvas.y)
	if s<=0: return
	s=minf(s,1.44*FIT.touch_scale(get_viewport()))
	var o := (size-canvas*s)*.5
	var small := portrait or compact
	var x := 12.0 if small else 18.0
	var width := 324.0 if compact else (336.0 if portrait else 560.0)
	var base := 53.0 if small else 69.0
	var h := width*.584
	for b in [back,action,feed]: UI.button(b,s,b==action)
	_place(_title,Rect2(x,7,width-116,42),s,o,23 if small else 30)
	_place(feed,Rect2(x+width-108,7,108,42),s,o)
	_place(_stage,Rect2(x,base,width,h),s,o)
	_place(_summary,Rect2(x+4,base+h+1,width,29),s,o,15)
	_place(_note,Rect2(x,636 if portrait else (290 if compact else 429),width,42),s,o,14 if small else 16)
	var start := o+(Vector2(12,288) if portrait else (Vector2(344,13) if compact else Vector2(600,38)))*s
	_place(_sheet,Rect2(0,0,336,340),s,start)
	_place(_number,Rect2(18,11,300,24),s,start,14)
	_place(_task,Rect2(18,35,300,36),s,start,22)
	for i in 2:
		var y := 82+i*72
		_place(_rows[i],Rect2(16,y,304,64),s,start)
		_place(_checks[i],Rect2(19,y,50,64),s,start,17)
		_place(_names[i],Rect2(73,y+6,242,26),s,start,18)
		_place(_areas[i],Rect2(73,y+31,242,23),s,start,14)
	_place(_reward,Rect2(18,221,303,46),s,start,15)
	_place(back,Rect2(16,274,86,48),s,start)
	_place(action,Rect2(112,274,208,48),s,start)
