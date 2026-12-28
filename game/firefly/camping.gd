extends RefCounted
## Camp UI, actions and personal feedback. The wheel continues to own E/X at its original markers.
const VIEW := preload("res://game/firefly/camp_view.gd")
const SOLO := preload("res://game/firefly/camp_solo.gd")
const HEAT := ["","Snow white","Golden","Toasty","Charcoal!"]
const NOTES := [4,9,14]
const CREAM := Color("fff1cd")
const INK := Color("15233c")
const SUN := Color("ffd16b")
const MINT := Color("7bf1d2")
var host: Node
var net: Node
var native: SOLO
var view := VIEW.new()
var wild := preload("res://game/firefly/wildlight.gd").new()
var tracks := preload("res://game/firefly/wild_tracks.gd").new()
var echo := preload("res://game/firefly/chorus_echo.gd").new()
var concert := preload("res://game/firefly/chorus_show.gd").new()
var _pending_show := false
var _personal := false
var state := {}
var rows := {}
var me := 1
var _woods_menu := false
var _menu_name := "Camp"
var _camp := Button.new()
var _lamp := Button.new()
var _status := Label.new()
var _compass := Node2D.new()
var _layer := ColorRect.new()
var _panel := PanelContainer.new()
var _choices := GridContainer.new()
var _title := Label.new()
var _description := Label.new()
var _focus := 0
var _scale := 1.
var _width := 1000.
var _last_cue := -1
var _wild_round := 0
var _wild_team := 0
var _last_round := 0
var _last_order := 0
var _last_mask := 0
var _hint := -1
var _help := 0
var _last_pose := ""
var _waking := false
var _song_time := 0.
var _arrived := false
var _enabled := false


static func _box(color: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color=color
	style.border_color=border
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	return style


static func _button(b: Button, accent := false) -> void:
	b.add_theme_font_size_override("font_size",16)
	b.add_theme_stylebox_override("normal",_box(SUN if accent else Color("233956"),Color("f4b84a") if accent else Color("486885"),14))
	b.add_theme_stylebox_override("hover",_box(MINT,MINT,14))
	b.add_theme_stylebox_override("pressed",_box(Color("56cab9"),MINT,14))
	b.add_theme_stylebox_override("focus",_box(Color.TRANSPARENT,Color.WHITE,14))
	b.add_theme_color_override("font_color",INK if accent else CREAM)
	b.add_theme_color_override("font_focus_color",INK if accent else CREAM)
	b.add_theme_color_override("font_hover_color",INK)
	b.add_theme_color_override("font_pressed_color",INK)
	b.custom_minimum_size=Vector2(178,48)


func build(hud: CanvasLayer, woods_menu := false) -> void:
	_woods_menu=woods_menu
	_menu_name="Woods" if woods_menu else "Camp"
	_camp.text=_menu_name
	for button in [_camp,_lamp]:
		_button(button,button==_camp)
		button.focus_mode=Control.FOCUS_NONE
		hud.add_child(button)
		button.hide()
	_camp.pressed.connect(toggle)
	_lamp.pressed.connect(primary)
	_status.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_status.add_theme_color_override("font_color",CREAM)
	_status.add_theme_color_override("font_outline_color",INK)
	_status.add_theme_constant_override("outline_size",6)
	_status.add_theme_font_size_override("font_size",16)
	_status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(_status)
	_status.add_child(_compass)
	_compass.hide()
	_compass.draw.connect(_draw_compass)
	_layer.color=Color("10173399")
	_layer.hide()
	hud.add_child(_layer)
	_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_panel)
	var style := _box(Color("13233afc"),Color("69aeaf"),23)
	style.content_margin_left=20
	style.content_margin_right=20
	style.content_margin_top=15
	style.content_margin_bottom=15
	_panel.add_theme_stylebox_override("panel",style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	_panel.add_child(column)
	for label in [_title,_description]:
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
	_title.add_theme_font_size_override("font_size",25)
	_title.add_theme_color_override("font_color",SUN)
	_description.add_theme_color_override("font_color",CREAM)
	_description.add_theme_font_size_override("font_size",16)
	_description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_choices.columns=2
	_choices.add_theme_constant_override("h_separation",9)
	_choices.add_theme_constant_override("v_separation",8)
	column.add_child(_choices)
	hud.add_child(wild)
	wild.dismissed.connect(_close_wild)
	wild.found.connect(func(slot): act("seek_find",slot))
	wild.again.connect(_play_again)
	hud.add_child(echo)
	hud.add_child(concert)
	echo.dismissed.connect(_close_echo)
	echo.answered.connect(_answer)
	concert.hidden.connect(_end_show)


# Diagonal arrow glyphs are missing from some browser fonts.
func _draw_compass() -> void:
	_compass.draw_circle(Vector2.ZERO,19,INK,true,-1,true)
	_compass.draw_arc(Vector2.ZERO,17,0,TAU,32,MINT,2,true)
	_compass.draw_colored_polygon(PackedVector2Array([
		Vector2(0,-13),Vector2(9,9),Vector2(0,5),Vector2(-9,9)]),SUN)


func setup(world: Node) -> void:
	host=world
	host.add_child(view)
	host.add_child(tracks)
	view.setup(host)
	if not OS.has_feature("web"):
		native=SOLO.new()
		sync(native.view,1)


func fit(width: float, scale: float) -> void:
	_width=width
	_scale=scale
	for b in [_camp,_lamp]:
		b.scale=Vector2.ONE*scale
		b.custom_minimum_size=Vector2(108,46)
		b.size=b.custom_minimum_size
	_camp.position=Vector2(13,80)*scale
	_lamp.position=(Vector2(13,134) if _woods_menu else Vector2(129,80))*scale
	_status.scale=Vector2.ONE*scale
	_status.position=Vector2(0,13 if width>775 else 129)*scale
	_status.size=Vector2(width,51)
	_compass.position=Vector2(width*.5-134,26)
	if _layer.visible: _center.call_deferred()


func _center() -> void:
	if not _layer.visible: return
	_panel.reset_size()
	var dims := _layer.size
	var s := minf(_scale,minf((dims.x-14)/_panel.size.x,(dims.y-14)/_panel.size.y))
	_panel.scale=Vector2.ONE*s
	_panel.position=(dims-_panel.size*s)*.5


func mine() -> Array:
	return rows.get(me,[me,"",-1,-1,false,0,0])


func pose() -> String:
	return mine()[1]


func nearby() -> bool:
	return host.local_walker().distance_to(VIEW.FIRE)<8.6


func _choose(label: String, action: String, index := -1, accent := false) -> void:
	var b := Button.new()
	b.text=label
	_button(b,accent)
	b.pressed.connect(_use.bind(action,index))
	_choices.add_child(b)


func _menu() -> void:
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	var local := nearby()
	var row := mine()
	var playing: bool = state.round>0
	_title.text="Ember Camp" if local else "Firefly Woods"
	if _woods_menu:
		_choose("Backpack","pack")
		_choose("Lantern off" if row[4] else "Lantern on","lamp")
	_description.text="Sit quietly and Maple may join you." if local else "Follow the west path to the orange tent."
	if pose()=="sit":
		if row[5]>0:
			_description.text=HEAT[int(row[5])]+" marshmallow  •  Turn to cool it"
			_choose("Turn stick","turn",-1,true)
			_choose("Eat it","eat")
			if rows.size()>1: _choose("Share a treat","share")
		else: _choose("Roast a treat","roast",-1,true)
	if pose()!="":
		_choose("Wake up" if pose()=="sleep" else "Stand up","stand")
	elif local:
		_choose("Sit by fire","sit",-1,true)
		_choose("Sleeping bag","sleep")
	if local:
		_choose("Choose colors","colors")
		_choose("Campfire song","song")
	if state.open and state.current!=state.round: _choose("Join chorus","join",-1,true)
	elif local and not state.open: _choose("New chorus" if state.current else "Firefly Chorus","start",-1,true)
	if state.has("seek") and pose()=="":
		var s: Dictionary=state.seek
		if s.open and s.current!=s.round: _choose("Join tracking","seek_join",-1,true)
		elif not s.open: _choose("Track animals","seek_start",-1,true)
		if s.round:
			_description.text="All three found!" if s.mask==7 else "Follow the tracks. Slow down for a peek!"
			if s.mask==7: _choose("Wildlight dance","dance")
			else: _choose("Change trail","next_trail")
			_choose("Stop tracking","seek_leave")
		if s.album: _choose("Guide  %d / 12"%wild.total(int(s.album)),"book")
	if playing:
		_description.text="Copy each tune to light up the sky!"
		if state.order.size()==3:
			_choose("Replay sky show","show",-1,true)
			if int(state.mask)==7 and state.ownOrder!=state.order: _choose("My encore","encore")
		if int(state.mask)!=7: _choose(["Next clue","Show direction","Another swarm"][_help],"hint")
		if local and not state.order.is_empty(): _choose("Send a reply","reply")
		_choose("Leave chorus","leave")
	if not _woods_menu:
		_choose("Lantern off" if row[4] else "Lantern on","lamp")
		_choose("Backpack","pack")
	_choose("Back","close")
	_select(2 if _woods_menu and local else 0)
	_center.call_deferred()


func _select(i: int) -> void:
	_focus=posmod(i,_choices.get_child_count())
	_choices.get_child(_focus).grab_focus()


func toggle() -> void:
	if _layer.visible:
		_layer.hide()
		host.set_zone_modal(false)
		return
	if not _enabled or host._world_input_blocked(): return
	host.set_zone_modal(true)
	_layer.show()
	_menu()


func _use(action: String, index: int) -> void:
	if action=="colors":
		for child in _choices.get_children():
			_choices.remove_child(child)
			child.queue_free()
		_title.text="Your camp colors"
		_description.text="Pick a pennant and matching sleeping bag."
		for i in (5 if host.woods_hunt_complete() else 4):
			_choose(["Sunset","Creek","Lilac","Honey","Ranger gold"][i],"color",i)
			var b := _choices.get_child(i) as Button
			b.add_theme_stylebox_override("normal",_box(VIEW.COLORS[i],CREAM,14))
			b.add_theme_color_override("font_color",INK)
			b.add_theme_color_override("font_focus_color",INK)
		_choose("Back","close")
		_select(0)
		_center.call_deferred()
		return
	toggle()
	if action=="close": return
	if action=="pack":
		host.bugs.pack.open()
		return
	if action in ["show","encore"]:
		_queue_show(action=="encore")
		return
	if action=="book" or action=="dance":
		host.set_zone_modal(true)
		if action=="book": wild.book(int(state.seek.album),host.sound)
		else: wild.party(state.seek.animals,host.sound)
		return
	if action=="next_trail":
		tracks.cycle(state.seek)
		return
	if action=="hint":
		if _help==2:
			for step in range(1,4):
				var next := (_hint+step)%3
				if not (int(state.mask)&(1<<next)):
					_hint=next
					break
			_help=0
		else: _help+=1
		_clue()
		return
	act(action,index)


func seek_index() -> int:
	if not _enabled or pose()!="": return -1
	return tracks.close(host.player,state.get("seek",{}))


func _look() -> void:
	var i := seek_index()
	if i<0 or host._world_input_blocked() or not host.player.is_on_floor(): return
	act("seek_look",i)
	host.set_zone_modal(true)
	wild.begin(i,state.seek,host.sound)


func _close_wild() -> void:
	if not wild.visible: return
	wild.hide()
	host.set_zone_modal(false)


func _play_again() -> void:
	_close_wild()
	act("seek_join" if state.seek.open else "seek_start")


func _sync_wild(data: Dictionary) -> void:
	var id := int(data.get("round",0))
	if id>0:
		if id!=_wild_round and int(data.mask)!=7: host.badge.say("Follow the glowing tracks. Slow down for a peek!",3.)
		var together := int(data.team)
		if id==_wild_round and (together&~_wild_team&~int(data.mask)) and not wild.visible:
			host.sound.play([7,14,19],.12)
			host.badge.say("All three spotted together! Keep looking for yours." if together==7 else "A friend spotted one! Their bush shines brighter.",3.)
		_wild_team=together
	_wild_round=id
	if wild.visible and wild.stage not in [wild.Stage.BOOK,wild.Stage.PARTY]:
		if not data.get("round",0):
			_close_wild()
		elif wild.stage==wild.Stage.WAIT and int(data.mask)&(1<<wild.index):
			wild.confirm(int(data.mask))


func _open_echo(i: int) -> void:
	if i<0 or host._world_input_blocked(): return
	host.set_zone_modal(true)
	echo.begin(i,state.calls[i],host.sound)


func _close_echo() -> void:
	if not echo.visible: return
	echo.hide()
	host.set_zone_modal(false)


func _answer(i: int, notes: Array) -> void:
	if i!=answer_index():
		_close_echo()
		return
	act("answer",i,notes)


func _queue_show(personal: bool) -> void:
	_pending_show=true
	_personal=personal


func _end_show() -> void:
	if is_instance_valid(host) and host.is_inside_tree(): host.set_zone_modal(false)


func input(event: InputEvent) -> bool:
	if wild.visible:
		wild.handle(event)
		return true
	if echo.visible:
		echo.handle(event)
		return true
	if concert.visible:
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton or event is InputEventScreenTouch:
			if event.pressed and concert._clock>.42: concert.hide()
		return true
	var key: int = event.physical_keycode if event is InputEventKey and event.pressed and not event.echo else KEY_NONE
	var joy: int = event.button_index if event is InputEventJoypadButton and event.pressed else JOY_BUTTON_INVALID
	if not _layer.visible and (not _enabled or host._world_input_blocked()): return false
	if key==KEY_F or joy==JOY_BUTTON_Y:
		toggle()
		return true
	if _layer.visible:
		if key==KEY_ESCAPE or joy==JOY_BUTTON_B: toggle()
		elif joy==JOY_BUTTON_DPAD_UP: _select(_focus-2)
		elif joy==JOY_BUTTON_DPAD_DOWN: _select(_focus+2)
		elif joy==JOY_BUTTON_DPAD_LEFT: _select(_focus-1)
		elif joy==JOY_BUTTON_DPAD_RIGHT: _select(_focus+1)
		elif joy in [JOY_BUTTON_A,JOY_BUTTON_X]: _choices.get_child(_focus).pressed.emit()
		else: return false
		return true
	if key==KEY_R or joy==JOY_BUTTON_B:
		if pose()!="": act("stand")
		elif tracks.guiding and state.get("seek",{}).get("round",0): tracks.cycle(state.seek)
		elif mine()[4]: act("lamp")
		else: return false
		return true
	return false


func _clue() -> void:
	if _hint<0 or state.round==0: return
	var s: Dictionary=view.sites.spots[int(state.spots[_hint])]
	var detail: String=s.area if _help==0 else s.hint
	host.badge.say(VIEW.NAMES[_hint]+"  •  "+detail,4.)


func act(action: String, index := -1, notes: Array = []) -> void:
	if not _enabled: return
	if action=="song":
		if _song_time>0: return
		_song_time=4.
	if native:
		native.act(action,index,host.local_walker(),notes)
		sync(native.view,1)
	else:
		var activity: Dictionary=state.seek if action.begins_with("seek_") else state
		net.camp_action(action,index,int(activity.current if action in ["start","seek_start","seek_join"] else activity.round),notes)


func primary() -> bool:
	if not _enabled or host._world_input_blocked(): return false
	if pose()=="sleep": act("stand")
	elif pose()=="sit": act("turn" if mine()[5]>0 else "roast")
	elif seek_index()>=0: _look()
	elif tracks.guiding and state.get("seek",{}).get("round",0): tracks.cycle(state.seek)
	elif answer_index()>=0: _open_echo(answer_index())
	else: act("lamp")
	return true


func answer_index() -> int:
	if not _enabled or state.round==0: return -1
	for i in 3:
		var s: Dictionary=view.sites.spots[int(state.spots[i])]
		if not (int(state.mask)&(1<<i)) and host._close(Vector3(s.x,0,s.z),2.45): return i
	return -1


func prompt() -> String:
	if not _enabled: return ""
	if pose()=="sleep": return "Wake up"
	if pose()=="sit": return "Eat treat" if mine()[5]>0 else "Roast a treat"
	if seek_index()>=0: return "Look inside"
	if answer_index()>=0: return "Answer "+VIEW.NAMES[answer_index()]
	for i in 2:
		if host._close(view.point(view.sites.beds[i])+Vector3.BACK*1.5,2.1): return "Make camp"
	return ""


func interact(label: String) -> bool:
	match label:
		"Look inside": _look()
		"Make camp": toggle()
		"Wake up": act("stand")
		"Eat treat": act("eat")
		"Roast a treat": act("roast")
		"Answer Leaf","Answer Drop","Answer Star": _open_echo(answer_index())
		_: return false
	return true


func _event(cue: Array) -> void:
	match cue[1]:
		"pet":
			host.sound.play([14,19])
			host._lanterns(view.maple.position,3)
		"song":
			if nearby():
				host.sound.play([0,4,7,9,7,4,2,-3,0,4,7,12,9,7],.24)
				host._lanterns(VIEW.FIRE+Vector3.UP*.5,7)
		"reply":
			if state.round: host.sound.play([NOTES[int(cue[3])],19])
		"eat","share":
			if me==int(cue[2]):
				host.badge.say(("A friend shared a treat!  " if cue[1]=="share" else "")+["","Fluffy!","Perfectly golden!","Crunchy!","Poof! Toasted to a crisp!"][int(cue[3])])
				host.sound.play([7,12,19] if cue[3]!=4 else [9,5,0,-5])


func sync(data: Dictionary, id: int) -> void:
	var restore := not _enabled
	var new_notes: int=int(data.mask)&~_last_mask
	if restore or _last_round!=data.round:
		_pending_show=false
		_close_echo()
	elif echo.visible and new_notes&(1<<echo.index):
		echo.confirm()
	var refresh: bool = _layer.visible and _title.text!="Your camp colors" and state.get("open")!=data.open
	_enabled=true
	me=id
	if _layer.visible and _title.text!="Your camp colors" and state.get("seek",{}).get("open")!=data.get("seek",{}).get("open"): refresh=true
	state=data
	_sync_wild(data.get("seek",{}))
	rows.clear()
	for r: Array in data.rows: rows[int(r[0])]=r
	if data.cue!=null and int(data.cue[0])!=_last_cue:
		_last_cue=int(data.cue[0])
		if not restore: _event(data.cue)
	if _last_pose!=pose():
		_last_pose=pose()
		_waking=false
		if pose()=="sit": host.badge.say("Roast a treat or sit quietly for Maple.")
		elif pose()=="sleep": host.badge.say("Sweet dreams…  Move to wake up.")
	if _last_round!=data.round or _last_mask!=data.mask or restore:
		_help=0
		_hint=-1
		if data.round>0:
			for i in 3:
				if (int(data.mask)&(1<<i))==0:
					_hint=i
					break
			if not restore:
				if _last_round==data.round and new_notes and data.order.size()<3: host.sound.play([12,16,19],.14)
				if _last_round!=data.round: host.badge.say("Find a swarm and play its song. Camp has clues.")
				if _hint<0: host.badge.say("You found all three!  Try a new chorus at camp.")
	if not restore and _last_round==data.round and data.round>0:
		if _last_order<3 and data.order.size()==3:
			_queue_show(false)
		elif data.mask==7 and new_notes:
			_queue_show(true)
		elif _last_order!=data.order.size() and not echo.visible and not data.order.is_empty():
			var swarm := int(data.order.back())
			if not new_notes: host.sound.play([NOTES[swarm],12])
			host.badge.say(VIEW.NAMES[swarm]+" sings!  "+echo.FIGURES[int(data.calls[swarm].back())]+" joins the sky show.")
		if new_notes: host._lanterns(host.local_walker(),5)
	_last_round=int(data.round)
	_last_mask=int(data.mask)
	_last_order=data.order.size()
	if refresh: _menu()


func tick(delta: float) -> void:
	_song_time-=delta
	if native: native.tick(delta,host.player,host.local_walker())
	elif not net.admitted:
		if _layer.visible: toggle()
		_close_echo()
		_close_wild()
		concert.hide()
		_pending_show=false
		_enabled=false
		state={}
		rows.clear()
	if not _arrived and _enabled and nearby() and not _wild_round:
		_arrived=true
		host.badge.say("Ember Camp  •  Open %s to sit, roast or play!"%_menu_name,5)
	if pose()!="" and host.player.active and not _waking:
		_waking=true
		act("stand")
	if _pending_show and _enabled and not host._world_input_blocked():
		_pending_show=false
		concert.begin(state,host.sound,_personal)
		if concert.visible: host.set_zone_modal(true)
	tracks.tick(delta,view,host.player,state.get("seek",{}))
	view.tick(delta,state,rows,me,net._ghosts)
	var available: bool=_enabled and not host._world_input_blocked()
	_camp.visible=available
	_status.visible=available
	if not available:
		_lamp.hide()
		return
	if not _woods_menu:
		_camp.text="Y  Camp" if not Input.get_connected_joypads().is_empty() else ("Camp" if host.camera_thumbstick.visible else "F  Camp")
	var row := mine()
	var action := "" if _woods_menu else ("Light off" if row[4] else "Light on")
	_status.text=""
	_compass.hide()
	if pose()=="sit":
		action="Turn stick" if row[5]>0 else "Roast"
		_status.text=HEAT[int(row[5])]+"  •  Move to stand" if row[5] else "Sitting  •  Move to stand"
	elif pose()=="sleep":
		action=""
		_status.text="Sleeping  •  Move to wake up"
	elif state.get("seek",{}).get("round",0):
		if tracks.guiding: action="Look" if seek_index()>=0 else "Next trail"
		_status.text=tracks.status(view,state.seek,_menu_name)
		_compass.visible=tracks.guiding and seek_index()<0
		_compass.rotation=tracks.heading
	elif state.round>0:
		if answer_index()>=0: action="Answer"
		if _hint>=0:
			var s: Dictionary=view.sites.spots[int(state.spots[_hint])]
			var dir: Vector3=(Vector3(s.x,0,s.z)-host.local_walker()).rotated(Vector3.UP,-host.look_yaw)
			_compass.visible=_help>=2
			_compass.rotation=atan2(dir.x,-dir.z)
			var guide := "   %d m"%roundi(dir.length()) if _help>=2 else ""
			_status.text="Chorus  %d / 3   •   "%state.order.size()+VIEW.NAMES[_hint]+guide+"\n"+str(s.hint if _help else s.area)
		else: _status.text="All three found  •  Replay in "+_menu_name
	elif state.get("seek",{}).get("open",false): _status.text="Animal tracks  •  Join in "+_menu_name
	elif state.open: _status.text="Firefly Chorus  •  Join in "+_menu_name
	_lamp.text=action
	_lamp.visible=not action.is_empty() and (_woods_menu or _width>=500.)
