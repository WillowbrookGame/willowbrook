extends Control
## An isolated close-up of the shop model keeps other visitors out of the
## camera. Browsing a guest only changes this copy, never the room or save.
const FIT := preload("res://game/hud_fit.gd")
const CASE := preload("res://game/scuba/prize_case.tscn")
const MODEL := preload("res://game/scuba/prize_case.gd")
const REWARDS := preload("res://game/scuba/coral_rewards.gd")
const UI := preload("res://game/scuba/dive_style.gd")

const RECORDS:=preload("res://game/scuba/race_records.gd")
const CANYON:=preload("res://game/scuba/canyon_log.gd")
var own_canyon:=0
var _relics:={}
const Shelf:=MODEL.Shelf
const GEAR:=MODEL.GEAR
var _gear_link:=Button.new()
var _page:=Shelf.CORAL
var own_gear:=0
var own_storm:=0
var own_sub:=0
var _gear:={}
var _storms:={}
var _subs:={}
var own_night:=0
var _night:={}
var own_deep:=0
var _deep:={}
var own_nursery:=0
var _nurseries:={}
var own_city:=0
var _cities:={}
var own_prisms:=0
var _prisms:={}
var own_cups:=0
var _cups:={}
var _switch:=Button.new()
var wins: Array
var balance: int
var _own: Array
var _bag: int
var _guest := ""
var _session: Node
var _close: Callable
var _selected := -1
var _case: MODEL
var _stage := SubViewportContainer.new()
var _camera := Camera3D.new()
var _title := Label.new()
var _caption := Label.new()
var _hint := Label.new()
var _back := Button.new()
var _others := Button.new()
var _slots: Array[Button] = []
var _menu := PanelContainer.new()
var _list := VBoxContainer.new()
var _dismiss := Button.new()
var _s := 1.0
var _entries := {}
var _turn := 0.0
var _glow := GradientTexture2D.new()

func display(counts: Array, stars: int, bag: int, session: Node, close: Callable, initial_shelf:=Shelf.CORAL) -> void:
	_page=initial_shelf
	_glow.gradient = Gradient.new()
	_glow.gradient.colors = PackedColorArray([Color("#0e6070"),Color("#031e35")])
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(.5,.5)
	_glow.fill_to = Vector2(1,1)
	_glow.width = 256
	_glow.height = 256
	_own = counts.duplicate()
	balance = stars
	_bag = bag
	_close = close
	_session = session
	if _session!=null: _session.roster_changed.connect(_refresh_roster)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_stage.stretch = true
	_stage.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_stage)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_2X
	_stage.add_child(view)
	_case = CASE.instantiate()
	_case.gallery_mode=true
	view.add_child(_case)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.environment = Environment.new()
	_camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_camera.environment.ambient_light_color = Color("#deefff")
	_camera.environment.ambient_light_energy = .75
	view.add_child(_camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-37,-30,0)
	sun.light_energy = .9
	view.add_child(sun)
	for label in [_title,_caption,_hint]:
		add_child(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.mouse_filter = MOUSE_FILTER_IGNORE
	_caption.modulate = UI.GOLD
	_hint.modulate = UI.FOAM
	for i in GEAR.TITLES.size():
		var slot := Button.new()
		slot.name = "Inspect"+str(i)
		slot.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		slot.pressed.connect(_inspect.bind(i))
		for state in ["normal","pressed","disabled"]:
			slot.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		slot.add_theme_stylebox_override("hover",UI.box(Color("#fff8c817"),12,Color("#fff8c86b"),2))
		slot.add_theme_stylebox_override("focus",UI.box(Color.TRANSPARENT,12,UI.GOLD,2))
		add_child(slot)
		_slots.append(slot)
	add_child(_back)
	add_child(_others)
	add_child(_switch)
	add_child(_gear_link)
	_gear_link.text="Gear"
	_gear_link.pressed.connect(func():
		_page=Shelf.GEAR
		_show_case(_guest))
	_switch.pressed.connect(func():
		_page=(_page+1)%MODEL.HEADERS.size()
		_show_case(_guest)
		_switch.grab_focus())
	_back.pressed.connect(go_back)
	_others.pressed.connect(_browse)
	_build_menu()
	resized.connect(_layout)
	_refresh_roster()
	_show_case("")

func _build_menu() -> void:
	_menu.hide()
	add_child(_menu)
	_menu.add_theme_stylebox_override("panel",UI.box(Color("#0b344d"),22,Color("#53bcbd"),2))
	var box := VBoxContainer.new()
	_menu.add_child(box)
	var heading := Label.new()
	heading.text = "Other divers"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.follow_focus = true
	box.add_child(scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_dismiss.text = "Back to my case"
	_dismiss.pressed.connect(go_back)
	box.add_child(_dismiss)

func _refresh_roster() -> void:
	var next := {}
	var cups := {}
	var relics:={}
	var gear:={}
	var storms:={}
	var subs:={}
	var night:={}
	var deep:={}
	var nurseries:={}
	var cities:={}
	var prisms:={}
	if _session!=null and _session.admitted:
		for row: Dictionary in _session.roster:
			if row.has("reefWins"):
				gear[row.alias]=int(row.get("gearPrizes",0))
				storms[row.alias]=int(row.get("stormPrizes",0))
				subs[row.alias]=int(row.get("subPrizes",0))
				night[row.alias]=int(row.get("nightPrizes",0))
				deep[row.alias]=int(row.get("deepPrizes",0))
				nurseries[row.alias]=int(row.get("nurseryPrizes",0))
				cities[row.alias]=int(row.get("cityPrizes",0))
				prisms[row.alias]=int(row.get("prismPrizes",0))
				relics[row.alias]=int(row.get("canyonPrizes",0))
				cups[row.alias]=int(row.get("raceCups",0))
				next[row.alias] = row.reefWins.map(func(n): return int(n))
	if next==_entries and cups==_cups and relics==_relics and gear==_gear and storms==_storms and subs==_subs and night==_night and deep==_deep and nurseries==_nurseries and cities==_cities and prisms==_prisms: return
	_gear=gear
	_storms=storms
	_subs=subs
	_night=night
	_deep=deep
	_nurseries=nurseries
	_cities=cities
	_prisms=prisms
	_relics=relics
	_cups=cups
	_entries = next
	if _menu.visible: _populate()
	elif not _guest.is_empty():
		if not _entries.has(_guest): _show_case("")
		elif _page!=Shelf.CORAL or wins!=_entries[_guest]: _show_case(_guest)

func _mask(visitor: String) -> int:
	match _page:
		Shelf.CANYON: return own_canyon if visitor.is_empty() else _relics.get(visitor,0)
		Shelf.GEAR: return own_gear if visitor.is_empty() else _gear.get(visitor,0)
		Shelf.STORM: return own_storm if visitor.is_empty() else _storms.get(visitor,0)
		Shelf.SUB: return own_sub if visitor.is_empty() else _subs.get(visitor,0)
		Shelf.NIGHT: return own_night if visitor.is_empty() else _night.get(visitor,0)
		Shelf.DEEP: return own_deep if visitor.is_empty() else _deep.get(visitor,0)
		Shelf.NURSERY: return own_nursery if visitor.is_empty() else _nurseries.get(visitor,0)
		Shelf.CITY: return own_city if visitor.is_empty() else _cities.get(visitor,0)
		Shelf.CAVERNS: return own_prisms if visitor.is_empty() else _prisms.get(visitor,0)
		_: return own_cups if visitor.is_empty() else _cups.get(visitor,0)

func _populate() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var names := _entries.keys()
	names.sort()
	for visitor: String in names:
		var choice := Button.new()
		var count: int=4-_entries[visitor].count(0)
		if _page==Shelf.GEAR:
			count=GEAR.count(_mask(visitor))
		elif _page!=Shelf.CORAL:
			count=0
			for i in 4:
				if _mask(visitor)&(1<<i): count+=1
		choice.text = visitor+"     ·     %d / %d" % [count,GEAR.TOTAL if _page==Shelf.GEAR else 4]
		choice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		choice.pressed.connect(_show_case.bind(visitor))
		_list.add_child(choice)
	if names.is_empty():
		var empty := Label.new()
		empty.text = "No other divers online yet." if _session!=null and _session.admitted else "Play together to see other divers’ cases."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.modulate = UI.FOAM
		_list.add_child(empty)
	_layout()
	if names.is_empty(): _dismiss.grab_focus()
	else: _list.get_child(0).grab_focus()

func _browse() -> void:
	if not _guest.is_empty():
		_show_case("")
		return
	_menu.show()
	_stage.hide()
	_hint.hide()
	_title.hide()
	_caption.hide()
	_back.hide()
	_others.hide()
	_switch.hide()
	_gear_link.hide()
	for slot in _slots: slot.hide()
	_populate()
	queue_redraw()

func _show_case(visitor: String) -> void:
	_selected=-1
	_guest = visitor
	wins = _own if visitor.is_empty() else _entries[visitor]
	if _page!=Shelf.CORAL:
		wins=MODEL.prize_counts(_mask(visitor),_page)
	_switch.text=["Racing","Canyon","Caverns","City","Nursery","Deep","Night","Kestrel","Cargo","Gear","Coral"][_page]
	for i in wins.size(): _slots[i].accessibility_name=MODEL.TITLES[_page][i]
	_case.fill(wins,_bag if visitor.is_empty() and _page==Shelf.CORAL else 0,_page)
	_menu.hide()
	_title.show()
	_caption.show()
	_hint.show()
	_stage.show()
	_back.show()
	_others.show()
	_others.text = "Other divers" if visitor.is_empty() else "My case"
	_inspect(-1)
	_others.grab_focus()

func go_back() -> void:
	if _menu.visible:
		_show_case("")
	elif _selected>=0:
		var previous := _selected
		_inspect(-1)
		_slots[previous].grab_focus()
	elif not _guest.is_empty():
		_show_case("")
		_browse()
	else:
		_close.call()

func _inspect(index: int) -> void:
	if index>=0 and _case.items[index]==null: return
	if _selected>=0 and _case.items[_selected]!=null: _case.items[_selected].rotation.y = 0
	_case.isolate(index)
	_selected = index
	_turn = 0
	set_process(index>=0)
	for i in _slots.size(): _slots[i].visible = index<0 and i<wins.size() and wins[i]>0
	_gear_link.visible=index<0 and _page not in [Shelf.GEAR,Shelf.STORM]
	_others.visible = index<0
	_switch.visible=index<0
	if index<0:
		_back.text = "Back" if _guest.is_empty() else "Divers"
		_title.text = "My reef prizes" if _guest.is_empty() else _guest+"’s reef prizes"
		_caption.text = "%d of 4 collected" % (4-wins.count(0))
		if _guest.is_empty(): _caption.text += "    •    %d Stars" % balance
		if _page==Shelf.CORAL and REWARDS.complete(wins): _caption.text += "    •    Royal pearl trail"
		_hint.text = "Choose a prize for a closer look" if wins.max()>0 else "Help the sunfins and crabs to fill the case"
		if _guest.is_empty() and wins.max()==0: _hint.text = "Collect all four for a pearl trail and 4 bonus Stars"
		if _page==Shelf.GEAR:
			_title.text="Stolen Equipment" if _guest.is_empty() else _guest+"   •   Stolen Equipment"
			var count:=GEAR.count(_mask(_guest))
			_caption.text="%d of %d found   •   %d of 3 rare"%[count,GEAR.TOTAL,wins[13]+wins[14]+wins[15]]
			if _guest.is_empty(): _caption.text+="   •   %d Stars"%balance
			_hint.text="Find any 3 different items to unlock Pockets" if not wins[GEAR.TROPHY] else "Pockets unlocked   •   Choose a prize"
			if count==GEAR.TOTAL: _hint.text="Complete collection   •   Choose a prize"
		if _page==Shelf.STORM:
			_title.text="Storm Salvage" if _guest.is_empty() else _guest+"   •   Storm Salvage"
			_hint.text="Lift lost containers to decorate the reef aquarium" if wins.max()==0 else "Aquarium treasures   •   Choose a prize"
		if _page==Shelf.SUB:
			_title.text="Lantern Sound" if _guest.is_empty() else _guest+"   •   Lantern Sound"
			_hint.text="Repair Kestrel and scan the shoal" if wins[3]==0 else "Survey pack unlocked   •   Choose a prize"
		if _page==Shelf.NIGHT:
			_title.text="Night Dive" if _guest.is_empty() else _guest+"   •   Night Dive"
			_hint.text="Circle the moon jellies after dark" if wins.count(0)>0 else "Moonbell companion   •   Choose a prize"
		if _page==Shelf.DEEP:
			_title.text="The Deep" if _guest.is_empty() else _guest+"   •   The Deep"
			_hint.text="Ride the thermals and follow Inky" if wins.count(0)>0 else "Garden restored   •   Choose a prize"
		if _page==Shelf.NURSERY:
			_title.text="Manta Nursery" if _guest.is_empty() else _guest+"   •   Manta Nursery"
			_hint.text="Guide Ripple home and fly the sky gates" if wins.count(0)>0 else "Garden restored   •   Choose a prize"
		if _page==Shelf.CITY:
			_title.text="Sunken City" if _guest.is_empty() else _guest+"   •   Sunken City"
			_hint.text="Align three carvings and light the beacon" if wins.count(0)>0 else "Guardian awake   •   Choose a prize"
		if _page==Shelf.CAVERNS:
			_title.text="Crystal Caverns" if _guest.is_empty() else _guest+"   •   Crystal Caverns"
			_hint.text="Light all three halls for the Prism Lantern" if wins.count(0)>0 else "All halls lit   •   Choose a prize"
		if _page==Shelf.CANYON:
			_title.text="Shark Canyon" if _guest.is_empty() else _guest+"   •   Shark Canyon"
			_hint.text="Find three relics with Echo for golden fins" if wins[0] else "Free Echo in Shark Canyon"
			if wins.count(0)==0: _hint.text="Golden fins unlocked   •   Choose a prize"
		if _page==Shelf.RACING:
			_title.text="My race trophies" if _guest.is_empty() else _guest+"   •   Race trophies"
			_hint.text="Race at the checkered buoy in Current Valley" if wins.max()==0 else "Choose a trophy for a closer look"
	elif _page==Shelf.GEAR:
		_back.text="View case"
		_back.grab_focus()
		_title.text=GEAR.TITLES[index]
		_caption.text="Rare find" if GEAR.rare(index) else "Recovered equipment"
		if index==GEAR.TROPHY: _caption.text="Trophy for 3 different finds"
		_hint.text="Sunbeam Shallows   •   Pockets the sea otter"
	else:
		_back.text = "View case"
		_back.grab_focus()
		_title.text = REWARDS.TITLES[index]
		var level := mini(4,wins[index])
		_caption.text = "%s    •    %d %s" % [REWARDS.tier(level),wins[index],"rescue" if wins[index]==1 else "rescues"]
		_hint.text = ["Sunfins herded","Pip’s shell","Fizz’s shell","Dot’s shell"][index]
		if level<4 and _guest.is_empty(): _hint.text += "    •    Next prize is "+REWARDS.tier(level+1)
		if _page==Shelf.STORM:
			_title.text=MODEL.STORM.TITLES[index]
			_caption.text="Rare find" if index==3 else "Storm salvage"
			_hint.text="Shipwreck Bay   •   Reef aquarium"
		if _page==Shelf.SUB:
			_title.text=MODEL.SUB.TITLES[index]
			_caption.text="Research expedition"
			_hint.text="Kestrel   •   "+MODEL.SUB.TASKS[index]
		if _page==Shelf.NIGHT:
			_title.text=MODEL.NIGHT.TITLES[index]
			_caption.text="Moon jelly"
			_hint.text="Night Dive   •   "+MODEL.NIGHT.TASKS[index]
		if _page==Shelf.DEEP:
			_title.text=MODEL.DEEP.TITLES[index]
			_caption.text=["West bell","Both thermals","East bell","Inky’s garden"][index]
			_hint.text="The Deep   •   "+MODEL.DEEP.TASKS[index]
		if _page==Shelf.NURSERY:
			_title.text=MODEL.NURSERY.TITLES[index]
			_caption.text=["First crossing","Twin jets","Friend of the guardian","Four sky gates"][index]
			_hint.text="Manta Nursery   •   "+MODEL.NURSERY.TASKS[index]
		if _page==Shelf.CITY:
			_title.text=MODEL.RUINS.TITLES[index]
			_caption.text=MODEL.RUINS.RULES.data.sites[index].name
			_hint.text="Sunken City   •   "+MODEL.RUINS.TASKS[index]
		if _page==Shelf.CAVERNS:
			_title.text=MODEL.PRISMS.TITLES[index]
			_caption.text=["Sunstone Hall","Tide Gallery","Prism Vault","A light for every dive"][index]
			_hint.text="Crystal Caverns   •   "+MODEL.PRISMS.TASKS[index]
		if _page==Shelf.CANYON:
			_title.text=CANYON.TITLES[index]
			_caption.text=["Friend of the pod","West of the twin spires","In the eastern trench","Beyond the first arch"][index]
			_hint.text="Shark Canyon   •   Echo and the lost relics"
		if _page==Shelf.RACING:
			_title.text=RECORDS.TITLES[index]
			_caption.text=RECORDS.TASKS[index]
			_hint.text="Current Valley   •   Scooter racing"
	_layout()
	queue_redraw()

func _process(dt: float) -> void:
	_turn += dt
	_case.items[_selected].rotation.y = _turn*.71

func _layout() -> void:
	if size.x<1 or size.y<1: return
	_s = minf(minf(size.x/348,size.y/360),maxf(1.45,FIT.touch_scale(get_viewport())))
	var s := _s
	var center := size.x*.5
	var bottom := size.y-58*s
	_title.add_theme_font_size_override("font_size",roundi(25*s))
	_caption.add_theme_font_size_override("font_size",roundi(15*s))
	_hint.add_theme_font_size_override("font_size",roundi(14*s))
	_title.position = Vector2(14*s,8*s)
	_caption.position = Vector2(14*s,44*s)
	_hint.position = Vector2(4*s,bottom-31*s)
	for label in [_title,_caption,_hint]:
		label.size = Vector2(size.x-label.position.x*2,(35 if label==_title else 24)*s)
	_stage.position = Vector2(0,71*s)
	_stage.size = Vector2(size.x,maxf(1,bottom-106*s))
	var aspect := _stage.size.aspect()
	var full := _selected<0
	_camera.size = maxf(2.10,3.84/aspect) if full else maxf(.90,.91/aspect)
	var target := Vector3(0,.955,0) if full else Vector3(0,1.255,0)
	_camera.position = target+Vector3(0,.62 if full else .88,6)
	_camera.look_at(target)
	var unit := _stage.size.y/_camera.size
	for i in 4:
		_slots[i].position = _stage.position+_stage.size*.5+Vector2(MODEL.slot_x(i)-.39,-.66)*unit
		_slots[i].size = Vector2(.78,1.13)*unit
	if full and _page==Shelf.GEAR: _layout_gear()
	UI.button(_back,s)
	UI.button(_gear_link,s)
	UI.button(_others,s,true)
	UI.button(_switch,s)
	_back.size = Vector2(82 if full else 131,44)*s
	_others.size = Vector2(137,44)*s
	_switch.size=Vector2(92,44)*s
	_back.position = Vector2(center-(164 if full else 65.5)*s,bottom)
	_switch.position=Vector2(center-74*s,bottom)
	_others.position = Vector2(center+26*s,bottom)
	if _gear_link.visible:
		var left:=center-169*s
		for button in [_back,_switch,_gear_link,_others]:
			var w: float=116 if button==_others else (67 if button==_gear_link else 69)
			button.add_theme_font_size_override("font_size",roundi(14*s))
			button.size=Vector2(w,44)*s
			button.position=Vector2(left,bottom)
			left+=(w+5)*s
	var style := _menu.get_theme_stylebox("panel")
	for side in [SIDE_TOP,SIDE_BOTTOM,SIDE_LEFT,SIDE_RIGHT]:
		style.set_content_margin(side,16*s)
	_menu.size = Vector2(minf(size.x-24*s,400*s),minf(size.y-24*s,410*s))
	_menu.position = (size-_menu.size)*.5
	var box := _menu.get_child(0)
	box.add_theme_constant_override("separation",roundi(14*s))
	box.get_child(0).add_theme_font_size_override("font_size",roundi(23*s))
	_list.add_theme_constant_override("separation",roundi(7*s))
	for entry in _list.get_children()+[_dismiss]:
		if entry is Button:
			entry.custom_minimum_size.y = 44*s
			UI.button(entry,s,entry==_dismiss)
		else:
			entry.custom_minimum_size.y = 110*s
			entry.add_theme_font_size_override("font_size",roundi(17*s))
	queue_redraw()

func _layout_gear() -> void:
	var area:=_stage.size-Vector2(14,6)*_s
	var cell:=Vector2(minf(area.x,area.y*1.72),minf(area.y,area.x*1.19))*.25
	var unit:=maxf(1,minf(cell.x,cell.y))
	_camera.size=_stage.size.y/unit
	_camera.position=Vector3(0,0,6)
	_camera.rotation=Vector3.ZERO
	_case.layout_gear(cell/unit)
	var start:=_stage.position+_stage.size*.5-2*cell
	for i in _slots.size():
		_slots[i].position=start+Vector2(i%4,floori(i/4.))*cell+Vector2.ONE*2
		_slots[i].size=cell-Vector2.ONE*4

func _draw_gear() -> void:
	var font:=ThemeDB.fallback_font
	for i in wins.size():
		var rect:=_slots[i].get_rect()
		var center:=rect.get_center()
		var rare:=GEAR.rare(i)
		var trophy:=i==GEAR.TROPHY
		var accent:=UI.GOLD if rare else (Color("#f0aaff") if trophy else Color("#5fe9d3"))
		var owned: bool=wins[i]>0
		var fill:=Color("#071f37").lerp(accent,.13 if owned else .035)
		var edge:=accent.darkened(.16 if owned else .44) if rare or trophy or owned else Color("#24516a")
		draw_style_box(UI.box(fill,10,edge,2 if owned else 1),rect)
		var fs:=roundi(clampf(minf(rect.size.y*.164,rect.size.x*.119),9,15*_s))
		var title: String=GEAR.TITLES[i]
		var ink:=accent if rare or trophy else (Color.WHITE if owned else Color("#9ebfcf"))
		var baseline:=rect.end.y-maxf(4,rect.size.y*.055)
		draw_string(font,Vector2(rect.position.x,baseline),title,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,fs,ink)
		if not owned:
			var mid:=center-Vector2(0,rect.size.y*.095)
			var radius:=rect.size.y*.173
			draw_circle(mid,radius,Color("#071c31"))
			draw_arc(mid,radius,0,TAU,32,edge,1.4,true)
			draw_string(font,Vector2(rect.position.x,mid.y+radius*.4),"?",HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,roundi(radius*1.2),edge.lightened(.28))
		if rare or trophy:
			var p:=rect.position+Vector2.ONE*minf(rect.size.y*.18,13*_s)
			var r:=minf(7*_s,rect.size.y*.082)
			draw_colored_polygon(PackedVector2Array([p-Vector2(0,r),p+Vector2(r*.78,0),p+Vector2(0,r),p-Vector2(r*.78,0)]),accent)

func _draw() -> void:
	draw_texture_rect(_glow,Rect2(Vector2.ZERO,size),false)
	if _page==Shelf.GEAR and _selected<0 and not _menu.visible: _draw_gear()
	for i in 17:
		var x := (.028+fmod(.429*i,.14)) if i%2 else (.97-fmod(.57*i,.14))
		var p := Vector2(x*size.x,fmod(i*.39+.04,1)*size.y)
		draw_arc(p,(5+i%5*3)*_s,0,TAU,32,Color("#81e4e423"),1.5*_s,true)
