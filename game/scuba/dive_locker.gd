extends Control
## Previews are local to this viewport. Only Equip changes the player's saved look.
const LOGBOOK:=preload("res://game/scuba/dive_log.gd")
const VIEW:=preload("res://game/scuba/diver_presentation.gd")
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
var _scene: Node3D
var _subject: Node3D
var _diver: Node3D
var _tank: Node3D
var _swim: AnimationPlayer
var _body: MeshInstance3D
var _stock: Mesh
var _stock_material: Material
var _pattern: ArrayMesh
var _worn:="00000"
var _scale:=1.
var _lit_tab:=-1
var _lit_option:=-1
var _lit_equip:=false
var _build_step:=0
var _water:=Panel.new()
var _clock:=0.
var _strip:=Control.new()

func display(shop: Node,profile: RefCounted,account: Node,character: String,unlock:=0,deck:=false) -> void:
	if deck:
		_deck_host=shop
		hide()
		process_mode=PROCESS_MODE_DISABLED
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
	if deck: return
	_install()
	_arrange()
	_build_diver()
	_fit_diver()
	if unlock>0 and not LOGBOOK.reward(unlock).is_empty():
		_category=(unlock-1)%6
		_preview(1 if unlock<=6 else 2)
	else: _select(0)
	_tabs[_category].grab_focus()

func _install() -> void:
	_scene=Node3D.new()
	UI.install_view(_stage,_scene)

func _arrange() -> void:
	resized.connect(_layout)
	_layout()

func _build_diver() -> void:
	_diver=VIEW.instantiate(_character)
	_scene.add_child(_diver)
	_diver.position.y=-5.5
	_diver.scale=Vector3.ONE*2.8
	_subject=_diver
	_body=_diver.find_child("Walker-mesh",true,false)
	if _body:
		_stock=_body.mesh
		_stock_material=_body.material_override

func _fit_diver() -> void:
	_swim=VIEW.fit(_diver)
	_diver.position.y-=5.

# Prepare only after landing. Each offscreen draw is a single frame.
func prepare_next() -> bool:
	match _build_step:
		0: _install()
		1: _arrange()
		2:
			_build_diver()
			_frame()
			_stage.get_child(0).render_target_update_mode=SubViewport.UPDATE_ONCE
		3:
			if _body: _pattern=VIEW.LOOK.patterned_mesh(_stock)
		4:
			_fit_diver()
			_stage.get_child(0).render_target_update_mode=SubViewport.UPDATE_ONCE
		5:
			if _body:
				_set_look("10000")
				_stage.get_child(0).render_target_update_mode=SubViewport.UPDATE_ONCE
		6:
			_select(0)
			_stage.get_child(0).render_target_update_mode=SubViewport.UPDATE_ONCE
		7:
			_stage.get_child(0).render_target_update_mode=SubViewport.UPDATE_DISABLED
			return true
	_build_step+=1
	return false

func open_deck() -> void:
	_data=LOGBOOK.read(null,_account)
	_select(0)
	process_mode=PROCESS_MODE_INHERIT
	show()
	_stage.get_child(0).render_target_update_mode=SubViewport.UPDATE_ALWAYS
	_tabs[0].grab_focus()

func dismiss() -> void:
	hide()
	process_mode=PROCESS_MODE_DISABLED
	_stage.get_child(0).render_target_update_mode=SubViewport.UPDATE_DISABLED

func prepared_mesh(character: String) -> ArrayMesh:
	return _pattern if character==_character else null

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
	_scale=s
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
	_lit_tab=_category
	_lit_option=_tier
	_lit_equip=not _equip.disabled
	_frame()

func _button(b: Button,r: Rect2,font: int,s: float,lit: bool) -> void:
	_style(b,font,s,lit)
	b.position=r.position*s
	b.size=r.size*s

func _style(b: Button,font: int,s: float,lit: bool) -> void:
	UI.button(b,s,lit)
	b.add_theme_stylebox_override("disabled",UI.box(Color("#10445a"),roundi(14*s)))
	b.add_theme_color_override("font_disabled_color",UI.FOAM)
	b.add_theme_font_size_override("font_size",roundi(font*s))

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
	var can_equip:=false
	if not _pending.is_empty(): _equip.text="Saving…"
	elif dives<req[_tier]:
		var left:=int(req[_tier])-dives
		_equip.text="%d more dive%s to unlock"%[left,"" if left==1 else "s"]
	elif _category==5: _equip.text="Choose Light at your home tank"
	elif _deck_host:
		_equip.text="Put on gear"
		can_equip=true
	elif _selected()==_tier: _equip.text="Equipped"
	else:
		_equip.text="Equip "+RULES.data.names[_category][_tier]
		can_equip=true
	_equip.disabled=not can_equip
	if _deck_host:
		_close.disabled=not _pending.is_empty()
		_hint.text="Try on your gear. Cancel keeps your saved look."
	else:
		_hint.text="Explore %d m, then return to the shop."%int(RULES.data.meters) if dives<12 else "All 12 rewards unlocked!"
	# Positions and scale change only on resize.
	if _lit_tab!=_category:
		_style(_tabs[_lit_tab],14,_scale,false)
		_style(_tabs[_category],14,_scale,true)
		_lit_tab=_category
	if _lit_option!=_tier:
		_style(_options[_lit_option],15,_scale,false)
		_options[_tier].add_theme_stylebox_override("normal",UI.box(Color("#0c686d"),roundi(14*_scale),UI.FOAM,roundi(2*_scale)))
		_lit_option=_tier
	if _lit_equip!=can_equip:
		_lit_equip=can_equip
		_style(_equip,16,_scale,_lit_equip)
	_frame()

func _set_look(look: String) -> void:
	if look==_worn: return
	if _body and look[0]!=_worn[0]:
		_body.mesh=_stock
		_body.material_override=_stock_material
		if look[0]!="0" and not _pattern: _pattern=VIEW.LOOK.patterned_mesh(_stock)
		VIEW.LOOK.suit(_diver,look,_pattern)
	if look[1]!=_worn[1]: VIEW.LOOK.fins(_diver,look)
	if look[2]!=_worn[2]:
		var bubbles:=_diver.get_node_or_null("RegulatorBubbles")
		if bubbles: bubbles.change_trail(int(look[2]))
	if look[3]!=_worn[3]:
		var scooter:=_diver.get_node_or_null("SeaScooter")
		if scooter: scooter.free()
	if look[4]!=_worn[4]: VIEW.LOOK.mask_for(_diver,look,VIEW.mask_depth(_diver))
	_diver.set_meta("dive_look",look)
	_worn=look

func _preview(tier: int) -> void:
	_tier=tier
	# LOGBOOK.read returns a private copy. Only commit the whole outfit on confirmation.
	if _deck_host and _category<5 and RULES.data.unlock[_category][tier]<=_data.dives:
		_data.look=_choice()
	_diver.visible=_category!=5
	if _tank: _tank.visible=_category==5
	if _category==5:
		if not _tank:
			_tank=load("res://game/home/reef_tank.gd").new()
			_scene.add_child(_tank)
		_subject=_tank
		_tank.arrange({"fish":[1,1,1,1,1],"decor":[0,-1,1,-1,2],"light":[0,3,4][tier]})
	else:
		_subject=_diver
		_set_look(_choice())
		VIEW.ride(_subject,_swim,_category==2 or _category==3,"ride" if _category==3 else "")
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
		_deck_host.prepare_dive()
		return
	_data=LOGBOOK.read(_profile,_account)
	_refresh()
	if not ok: _hint.text=message if not message.is_empty() else "Couldn't save. Try again."
