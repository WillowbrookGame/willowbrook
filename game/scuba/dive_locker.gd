extends Control
## Previews are local to this viewport. Only Equip changes the player's saved look.
const LOGBOOK:=preload("res://game/scuba/dive_log.gd")
const VIEW:=preload("res://game/scuba/diver_presentation.gd")
const TANK:=preload("res://game/home/reef_tank.gd")
const UI:=preload("res://game/scuba/dive_style.gd")
const RULES:=LOGBOOK.RULES
var _account: Node
var _profile: RefCounted
var _character: String
var _data: Dictionary
var _category:=0
var _tier:=0
var _pending:=""
var _deck_host: Node
var _wait:=0.
var _spin:=0.

var _card:=Panel.new()
var _title:=Label.new()
var _count:=Label.new()
var _hint:=Label.new()
var _close:=Button.new()
var _equip:=Button.new()
var _tabs: Array[Button]=[]
var _options: Array[Button]=[]
var _stage:=SubViewportContainer.new()
var _scene:=Node3D.new()
var _subject: Node3D
var _water:=Panel.new()
var _clock:=0.
var _strip:=Control.new()

func display(shop: Node,profile: RefCounted,account: Node,character: String,unlock:=0,deck:=false) -> void:
	if deck: _deck_host=shop
	_profile=profile
	_account=account
	_character=character
	_data=LOGBOOK.read(profile,account)
	if account!=null and account.has_signal("dive_style_result"): account.dive_style_result.connect(_reply)
	name="DiveLocker"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var veil:=ColorRect.new()
	veil.color=Color("#031529bb")
	add_child(veil)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_card)
	_title.text="Dive locker"
	_close.text="Cancel" if deck else "Done"
	_close.pressed.connect(shop.close_modal)
	_card.add_child(_water)
	_water.mouse_default_cursor_shape=Control.CURSOR_DRAG
	_water.gui_input.connect(_turn)
	_water.draw.connect(_rays)
	_card.add_child(_stage)
	TANK.install_view(_stage,_scene)
	for label in [_title,_count,_hint]:
		_card.add_child(label)
		label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_count.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_card.add_child(_strip)
	_strip.draw.connect(_draw_progress)
	for i in 6:
		var b:=Button.new()
		_tabs.append(b)
		_card.add_child(b)
		b.text=RULES.data.categories[i]
		b.pressed.connect(_select.bind(i))
	for i in 3:
		var b:=Button.new()
		_options.append(b)
		_card.add_child(b)
		b.pressed.connect(_preview.bind(i))
	_card.add_child(_equip)
	_equip.pressed.connect(_save)
	_card.add_child(_close)
	resized.connect(_layout)
	_layout()
	if unlock>0 and not LOGBOOK.reward(unlock).is_empty():
		_category=(unlock-1)%6
		_preview(1 if unlock<=6 else 2)
	else: _select(0)
	_tabs[_category].grab_focus()

func _turn(event: InputEvent) -> void:
	if _category==5: return
	if event is InputEventScreenDrag or (event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT):
		_spin+=event.relative.x*TAU/_water.size.x
		_water.accept_event()

func _rays() -> void:
	var span:=_water.size
	for pair in [[.42,.16],[.52,.043],[.77,.088],[.93,.032]]:
		var a:=Vector2(pair[0]*span.x,0)
		var b:=Vector2(pair[1]*span.x,0)
		var d:=Vector2(-.32*span.x,span.y)
		_water.draw_polygon(PackedVector2Array([a,a+b,a+d+b,a+d]),PackedColorArray([Color("#62ede624"),Color("#62ede61a"),Color.TRANSPARENT,Color.TRANSPARENT]))
	for i in 25:
		var p:=Vector2(.06+.88*fmod(i*.83,1.),.07+.86*fmod(i*.357,1.))*span
		_water.draw_circle(p,span.x*(.002+.001*(i%3)),Color("#acfffb50"))

func _draw_progress() -> void:
	var w:=_strip.size.x/12.
	var h:=_strip.size.y
	for i in 12:
		var color:=UI.GOLD if i<_data.dives else Color("#22607a")
		_strip.draw_rect(Rect2(i*w,0,w-h*.8,h),color)

func _layout() -> void:
	var narrow:=size.x<size.y*1.13
	var base:=Vector2(352,610) if narrow else Vector2(696,384)
	var s:=minf(size.x/(base.x+14),size.y/(base.y+14))
	_card.add_theme_stylebox_override("panel",UI.box(Color("#06233d"),roundi(s*21),Color("#438ba4"),maxi(1,roundi(s))))
	_card.position=(size-base*s)*.5
	_card.size=base*s
	_label(_title,Rect2(18,6,155,40),23,s,Color.WHITE)
	_label(_count,Rect2(base.x-200,6,119,40),15,s,UI.GOLD)
	_button(_close,Rect2(base.x-74,9,60,34),14,s,false)
	_strip.position=Vector2(17,50)*s
	_strip.size=Vector2(base.x-30,5)*s
	_strip.queue_redraw()
	var frame:=Rect2(16,66,320,216 if narrow else 270)
	_water.queue_redraw()
	_water.add_theme_stylebox_override("panel",UI.box(Color("#0e5472"),roundi(16*s),Color("#218594"),maxi(1,roundi(s))))
	for item in [_water,_stage]:
		item.position=frame.position*s
		item.size=frame.size*s
	var x:=16. if narrow else 352.
	var y:=292. if narrow else 66.
	for i in 6:
		_button(_tabs[i],Rect2(x+(i%3)*109,y+floorf(i/3.)*42,102,36),14,s,i==_category)
	for i in 3:
		_button(_options[i],Rect2(x,y+92+i*45,320,39),15,s,false)
		if i==_tier:
			_options[i].add_theme_stylebox_override("normal",UI.box(Color("#0c686d"),roundi(14*s),UI.FOAM,roundi(2*s)))
	_button(_equip,Rect2(x,y+234,320,40),16,s,not _equip.disabled)
	_label(_hint,Rect2(5,base.y-39,base.x-10,32),13 if narrow else 15,s,UI.FOAM)
	_frame()

func _button(b: Button,r: Rect2,font: int,s: float,lit: bool) -> void:
	UI.button(b,s,lit)
	b.add_theme_stylebox_override("disabled",UI.box(Color("#10445a"),roundi(14*s)))
	b.add_theme_color_override("font_disabled_color",UI.FOAM)
	b.add_theme_font_size_override("font_size",roundi(font*s))
	b.position=r.position*s
	b.size=r.size*s

func _label(l: Label,r: Rect2,font: int,s: float,color: Color) -> void:
	l.add_theme_color_override("font_color",color)
	l.add_theme_font_size_override("font_size",roundi(font*s))
	l.position=r.position*s
	l.size=r.size*s

func _selected() -> int:
	return int(_data.look[_category]) if _category<5 else 0

func _select(index: int) -> void:
	_spin=0.
	_category=index
	_preview(_selected())

func _choice() -> String:
	return _data.look.erase(_category,1).insert(_category,str(_tier))

func _refresh() -> void:
	var dives:int=_data.dives
	_count.text="%d dive%s"%[dives,"" if dives==1 else "s"]
	var req: Array=RULES.data.unlock[_category]
	for i in 3:
		var tag:="    •    Dive %d"%int(req[i]) if dives<req[i] else ""
		if _category<5 and _selected()==i: tag="    •    Selected" if _deck_host else "    •    Equipped"
		_options[i].text=RULES.data.names[_category][i]+tag
	_equip.disabled=true
	if not _pending.is_empty(): _equip.text="Saving…"
	elif dives<req[_tier]:
		var left:=int(req[_tier])-dives
		_equip.text="%d more dive%s to unlock"%[left,"" if left==1 else "s"]
	elif _category==5: _equip.text="Choose Light at your home tank"
	elif _deck_host:
		_equip.text="Put on gear"
		_equip.disabled=false
	elif _selected()==_tier: _equip.text="Equipped"
	else:
		_equip.text="Equip "+RULES.data.names[_category][_tier]
		_equip.disabled=false
	_hint.text="Explore %d m, then return to the shop."%int(RULES.data.meters) if dives<12 else "All 12 rewards unlocked!"
	if _deck_host:
		_close.disabled=not _pending.is_empty()
		_hint.text="Try on your gear. Cancel keeps your saved look."
	_layout()

func _preview(tier: int) -> void:
	_tier=tier
	# LOGBOOK.read returns a private copy. Only commit the whole outfit on confirmation.
	if _deck_host and _category<5 and RULES.data.unlock[_category][tier]<=_data.dives:
		_data.look=_choice()
	if is_instance_valid(_subject): _subject.free()
	if _category==5:
		var tank:=TANK.new()
		_subject=tank
		_scene.add_child(tank)
		tank.arrange({"fish":[1,1,1,1,1],"decor":[0,-1,1,-1,2],"light":[0,3,4][tier]})
	else:
		_subject=VIEW.instantiate(_character)
		_scene.add_child(_subject)
		var swim:=VIEW.fit(_subject,_choice())
		_subject.position.y-=5.
		VIEW.ride(_subject,swim,_category==2 or _category==3,"ride" if _category==3 else "")
	_clock=0.
	_refresh()

func _frame() -> void:
	if not is_instance_valid(_subject): return
	var cam:=_stage.get_child(0).get_camera_3d() as Camera3D
	if cam==null: return
	var aspect:=_stage.size.x/maxf(1.,_stage.size.y)
	if _category==5:
		cam.position=Vector3(0,1.25,5.)
		cam.size=maxf(4.35,2.67*aspect)
		cam.rotation_degrees.x=-2.
	else:
		cam.position=Vector3(0,-4.84,5.)
		cam.size=maxf(2.9,2.72*aspect)
		cam.rotation_degrees.x=0.
		if _category==3:
			cam.size=maxf(3.45,2.4*aspect)
			cam.rotation_degrees.x=-11.
			cam.position.y=-4.05
		if _category==4:
			cam.size=1.5*aspect
			cam.position.y=-4.27

func _process(delta: float) -> void:
	if not _pending.is_empty():
		_wait-=delta
		if _wait<=0.: _reply("equip",false,"Check your connection and try again.")
	if not is_instance_valid(_subject) or _category==5: return
	_clock+=delta
	_subject.rotation.y=_spin+[.42,.65,1.15,.56,.12][_category]+sin(_clock*.87)*(.34 if _category==4 else .58)

func _save() -> void:
	if _equip.disabled: return
	_wait=5.
	_pending=_choice()
	_refresh()
	if _deck_host:
		if not _account._send_packet({"type":"islandTravel","op":"wear","look":_pending}):
			_reply("equip",false,"Reconnect to save your look.")
	elif _account==null:
		_reply("equip",LOGBOOK.save(_profile,_pending),"")
	elif not _account.save_dive_style(_pending):
		_reply("equip",false,"Reconnect to save your look.")

func _reply(op: String,ok: bool,message: String) -> void:
	if op!="equip": return
	if _deck_host and _pending.is_empty(): return
	_pending=""
	if _deck_host and ok:
		_deck_host.close_modal()
		return
	_data=LOGBOOK.read(_profile,_account)
	_refresh()
	if not ok: _hint.text=message if not message.is_empty() else "Couldn't save. Try again."
