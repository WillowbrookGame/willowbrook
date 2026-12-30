extends Control
## One set of pickup controls across the deck and the Reef viewports.
## Render the server's tender. It is never a steerable charter or a save.
var host
var primary := Button.new()
var cancel := Button.new()
var join := Button.new()
var caption := Label.new()
var data := {}
var guest := 0
var confirm := ""
var action := ""
var launches := {}

func setup(link) -> void:
	host=link
	mouse_filter=MOUSE_FILTER_IGNORE
	for b in [primary,cancel,join]:
		add_child(b)
		b.focus_mode=FOCUS_NONE
		b.add_theme_font_size_override("font_size",20)
		b.add_theme_color_override("font_color",Color("102e3e"))
		b.add_theme_color_override("font_hover_color",Color("102e3e"))
		b.add_theme_color_override("font_pressed_color",Color("102e3e"))
		for style in ["normal","hover","pressed"]:
			var panel:=StyleBoxFlat.new()
			panel.set_corner_radius_all(17)
			panel.bg_color=Color("9df2db") if b!=cancel else Color("ffedce")
			if style=="hover": panel.bg_color=panel.bg_color.lightened(.16)
			if style=="pressed": panel.bg_color=panel.bg_color.darkened(.16)
			panel.shadow_size=4
			b.add_theme_stylebox_override(style,panel)
		b.hide()
	add_child(caption)
	caption.mouse_filter=MOUSE_FILTER_IGNORE
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size",19)
	caption.add_theme_color_override("font_outline_color",Color("0b283e"))
	caption.add_theme_constant_override("outline_size",7)
	primary.pressed.connect(_choose)
	cancel.pressed.connect(_cancel)
	join.pressed.connect(_act.bind("join"))
	cancel.text="Cancel"
	join.text="G / L3   Join charter"
	hide()

func handle(event: InputEvent) -> bool:
	if not is_visible_in_tree() or not event.is_pressed() or event.is_echo(): return false
	var key:=0
	if event is InputEventKey: key=event.keycode
	elif event is InputEventJoypadButton:
		if host.town._gamepad.device>=0 and host.town._gamepad.device!=event.device: return false
		match event.button_index:
			JOY_BUTTON_RIGHT_STICK: key=KEY_K
			JOY_BUTTON_LEFT_STICK: key=KEY_G
			JOY_BUTTON_B: key=KEY_ESCAPE
	if key==KEY_K and primary.visible: _choose()
	elif key==KEY_G and join.visible: _act("join")
	elif key==KEY_ESCAPE and cancel.visible: _cancel()
	else: return false
	return true

func _choose() -> void:
	if guest:
		host.voyage._send({"op":"inviteSwimmer","guest":guest})
	elif action in ["call","recover"] and confirm=="":
		confirm=_offer()
	elif action!="":
		_act(action)

func _offer() -> String:
	return "%s/%s/%s"%[data.ticket,data.dock,data.phase]

func _cancel() -> void:
	if confirm!="": confirm=""
	else: _act("cancel")

func _act(what: String) -> void:
	if not data or not visible: return
	confirm=""
	var m:={"op":"pickup","ticket":data.ticket,"action":what,"dock":data.dock}
	if what=="join" and data.has("exit"):
		what="land"
		m.action=what
		m.dock=data.exit.port
	elif what=="join": m.invite=data.get("invite",0)
	if host.underwater and what in ["join","board","recover","land"]: host.voyage.pickup_exit(m)
	else: host.voyage._send(m)

var _retry_at:=0
var _toward:=0.

# A server offer contains a dry point 2.6 m in from the sand rim. Keep
# control until the last step and require deliberate movement onto sand.
func _walk_out(v,wet:bool,dt:float) -> void:
	if not v.chart_field or not v.beach_ready() or confirm!="" or not visible or (not wet and not v._swimming()):
		_toward=0.
		return
	var goal:Array=data.exit.walk
	var dry:Vector3=host.town.ferry_link.to_global(Vector3(goal[0],0,goal[1]))
	var pos:Vector3=v.stops.reef.root.position+v.swimmer
	var input:Vector3=v.shore_input
	var yaw:float=v._view_yaw+PI
	if wet:
		var reef=v.dive_prep.reef
		var frame:Transform3D=reef.art.shelf.frame
		pos=frame*reef.diver.position
		input=reef.shore_input
		yaw=reef._yaw+frame.basis.get_euler().y
		if not reef.wading:
			_toward=0.
			return
	var toward:=(dry-pos)*Vector3(1,0,1)
	var dir:=toward.normalized()
	var field=v.chart_field
	if field.water(pos)!=3 or input.dot(dir)<.22 or (toward.length()>3.45 and field.water(pos+dir*.68)!=0):
		_toward=0.
		return
	_toward+=minf(dt,.05)
	if _toward<.10 or Time.get_ticks_msec()<_retry_at: return
	_retry_at=Time.get_ticks_msec()+700
	_toward=0.
	host.beach_step=true
	host.beach_from=pos
	host.beach_yaw=yaw
	_act("join")

func _process(dt: float) -> void:
	if not host or not host.voyage or host.disconnected or host.desk:
		hide()
		return
	var v=host.voyage
	var wet: bool=host.underwater
	data=v.dive_info if wet else v.state.get("rescue",{})
	guest=0 if wet else int(v.state.get("guest",0))
	var warning: bool=v.dive_departed if wet else v.state.get("departed",false)
	_show_boats(v,wet,dt)
	if (not data and not guest and not warning) or v.waiting_water or (wet and not v.dive_prep.reef.swim_controls_active()):
		hide()
		confirm=""
		return
	_draw_offer(v,wet,warning,dt)

# The shared coast supplies its own walk-out and camera driver.
func _draw_offer(v,wet: bool,warning: bool,dt: float) -> void:
	if not data or confirm!=_offer(): confirm=""
	show()
	var rect:=get_viewport_rect().size
	var factor:=minf(rect.x/1280.,rect.y/720.)
	scale=Vector2.ONE*factor
	position=Vector2(rect.x*.5,(rect.y-720.*factor)*.5+(97. if wet or guest else 22.)*factor)
	var title:=""
	var note:=""
	action=""
	var phase:String=data.get("phase","")
	if not wet and v.state.get("ladder",false): return
	if guest:
		title="Invite swimmer"
	elif data:
		note="Platform ladder  ·  %d m"%data.get("ladder",0)
		if data.has("shore"):
			note="%s  ·  %d m"%[data.name,data.shore]
			if data.get("edge",false): note="Ocean edge • Turn back    "+note
		match phase:
			"idle":
				action="call"
				title="Call rescue"
			"coming","waiting":
				note="Rescue  ·  %d m      %s"%[data.distance,note]
				if data.get("ready",false):
					action="board"
					title="Board rescue"
				elif phase=="waiting": note="Swim closer   ·   "+note
			"blocked","missed":
				note=("Route blocked" if phase=="blocked" else "Pickup missed")+"   ·   "+note
				title="Return to dock"
				action="recover"
			"riding": note="Rescue boat to "+data.name
		if confirm!="": title="Confirm to "+data.name
	if warning and phase!="riding": note="Your charter has left.   "+note
	primary.visible=title!=""
	primary.text="K / R3   "+title
	cancel.visible=confirm!="" or phase in ["coming","waiting","blocked","missed"]
	var sand:bool=data.has("exit") and data.exit.has("walk")
	if sand and v: _walk_out(v,wet,dt)
	else: _toward=0.
	join.visible=not sand and confirm=="" and (data.has("invite") or (v!=null and data.has("exit")))
	join.text="G / L3   "+(data.exit.label if v and data.has("exit") else "Join charter")
	var width:float=0.
	var row:=[primary,cancel,join]
	for b in row:
		if b.visible:
			b.size=Vector2(b.get_combined_minimum_size().x+36.,58.)
			width+=b.size.x+10.
	var x:=-width*.5+5.
	for b in row:
		if b.visible:
			b.position=Vector2(x,0)
			x+=b.size.x+10.
	caption.text=note
	caption.size=Vector2(800,32)
	caption.position=Vector2(-400,62 if width>0 else 0)

func _show_boats(v,wet: bool,dt: float) -> void:
	var live:={}
	if data.has("boat"):
		live[v.state.player]=data.boat
	if not wet and v.stops.has("reef") and v.stops.reef.safe:
		var origin:Vector3=v.stops.reef.root.position
		for row in v.state.get("riders",[]):
			if row.id==v.state.player or not row.get("rest",{}).get("ride",false): continue
			live[row.id]={"x":origin.x+row.rest.x,"z":origin.z+row.rest.z,"yaw":row.rest.yaw}
	var parent:Node3D=v.dive_prep.reef if wet else v
	for id in launches.keys():
		var old=launches[id]
		if not is_instance_valid(old) or not live.has(id) or old.get_parent()!=parent:
			if is_instance_valid(old): old.queue_free()
			launches.erase(id)
	for id in live:
		var pose=live[id]
		var goal:=Vector3(pose.x,0. if wet else v.SEA,pose.z)
		if not launches.has(id):
			var boat:=_skiff(v)
			parent.add_child(boat)
			boat.position=goal
			boat.rotation.y=pose.yaw
			launches[id]=boat
		var hull:Node3D=launches[id]
		hull.position=goal if data.get("phase")=="riding" else hull.position.lerp(goal,minf(1.,dt*17.))
		hull.rotation.y=lerp_angle(hull.rotation.y,pose.yaw,minf(1.,dt*11.))

func _skiff(v) -> Node3D:
	var body:=Node3D.new()
	var cream:=Color("fff4d4")
	var navy:=Color("18394c")
	var orange:=Color("ff6624")
	v.box(body,Vector3(0,.07,0),Vector3(1.78,.48,3.43),navy)
	v.box(body,Vector3(0,.345,0),Vector3(1.75,.19,3.4),cream)
	for side in [-1.,1.]:
		var tube=v.cone(body,Vector3(side*.9,.38,0),.28,.28,3.4,orange)
		tube.position.y=.38
		tube.rotation=Vector3(PI*.5,0,0)
		for z in [-1.05,1.05]:
			v.cone(body,Vector3(side*.9,.29,z),.294,.294,.18,cream).rotation=Vector3(PI*.5,0,0)
		var bow=v.cone(body,Vector3(side*.47,.39,1.87),.28,.28,1.13,orange)
		bow.position.y=.39
		bow.rotation=Vector3(PI*.5,-side*1.08,0)
	v.box(body,Vector3(0,.29,-1.83),Vector3(.58,.88,.51),navy)
	v.box(body,Vector3(0,.72,1.1),Vector3(1.26,.57,.54),orange)
	v.box(body,Vector3(0,1.11,1.17),Vector3(1.19,.27,.13),navy)
	v.box(body,Vector3(-.68,1.23,-1.28),Vector3(.07,1.68,.07),cream)
	v.cone(body,Vector3(-.68,2.04,-1.28),.15,.13,.23,Color("ffbe36"))
	return body
