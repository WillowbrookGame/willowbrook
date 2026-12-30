extends Node
## Local seat and controls for the shared coast. The server still simulates
## every hull, owns the berth lease and picks the approved landing point.
const XZ := Vector3(1,0,1)
const BOARD_TIME := .72
var shore
var state := {}
var seat := 0
var sent := -1
var reported := -1
var follow := 0.
var height := 6.7
var elapsed := 0.
var from := Vector3.ZERO
var to := Vector3.ZERO
var origin_view := Transform3D.IDENTITY
var brake: Button
var action: Button
var tow: Button
var hold := 0
var ready_input := false
var pointer := {}
var request_until := 0
var home_confirmed := false
var confirmed_port := ""
var confirmed_foot := Vector3.ZERO
var stalled_tick := -1

func setup(host) -> void:
	shore=host
	brake=shore._button("Brake",0.)
	action=shore._button("",-78.)
	tow=shore._button("Hold to tow",78.)
	for button in [brake,action,tow]:
		button.offset_left=-196.
		button.hide()
	action.pressed.connect(secondary)
	tow.button_down.connect(func(): hold=Time.get_ticks_msec())
	tow.button_up.connect(func(): hold=0)

func _exit_tree() -> void:
	for b in [brake,action,tow]:
		if is_instance_valid(b): b.queue_free()

func send(op: String, data: Dictionary={}) -> void:
	data.boat=state.craft
	shore._send(op,data)

# Only compare feet in the same pier's local coordinates. Server snapshots
# already include our own rider, so a lost walk needs no extra round trip.
func track_foot(s: Dictionary) -> void:
	var previous := confirmed_port
	confirmed_port=""
	if not s.aboard and s.port in ["reef","lantern","snow"]:
		for rider in s.riders:
			if rider.id!=s.player or rider.port!=s.port or rider.has("rest") or not rider.has("foot"): continue
			confirmed_port=s.port
			var foot := Vector3(rider.foot.x,rider.foot.y,rider.foot.z)
			if (foot-confirmed_foot)*XZ!=Vector3.ZERO: stalled_tick=-1
			confirmed_foot=foot
			break
	if previous!=confirmed_port: stalled_tick=-1

func in_reach(port: String, target: Vector3, radius: float) -> bool:
	return confirmed_port==port and ((confirmed_foot-target)*XZ).length()<=radius

# Keep the last valid step inside Fleet's 4 m pier / 10 m snow limits.
# Continue sending that step at the normal cadence while the host catches up.
func reconcile_walk(port: String, before: Vector3, step: Vector3) -> Vector3:
	if confirmed_port!=port: return before
	var gap := ((step-confirmed_foot)*XZ).length()
	var limit := 5. if port=="snow" else 2.5
	if gap<.05:
		stalled_tick=-1
	else:
		var tick := int(state.tick)
		if stalled_tick<0 or tick<stalled_tick: stalled_tick=tick
		# Only count fresh simulation ticks, never time spent offline.
		if tick-stalled_tick>=60 or ((before-confirmed_foot)*XZ).length()>limit:
			stalled_tick=-1
			return confirmed_foot
	if gap>limit: return before
	return step

func at_berth() -> bool:
	if shore.phase=="snow": return shore.snow and shore.snow.foot.distance_to(shore.snow.PIER)<3.5
	if shore.phase not in ["deck","key"]: return false
	var dock=shore.dock_walk()
	if not dock: return false
	var spawn: Array=dock.port.spawn
	return (dock.foot*XZ).distance_to(Vector3(spawn[0],0,spawn[1]))<3.5

func landing_ready() -> bool:
	if state.dockPort=="snow": return shore.snow and shore.snow.detail_ready
	if state.dockPort=="lantern": return shore.lantern and shore.lantern.detail_ready
	return state.dockPort=="home" or (state.dockPort=="reef" and shore.platform and shore.platform.detail_ready)

func prompt() -> String:
	if at_berth():
		if not in_reach(state.port,shore.dock_walk().foot,.7): return ""
		if request_until>Time.get_ticks_msec(): return ""
		if state.invite: return "Join charter"
		if not state.busy: return "Take the helm"
	if shore.phase!="helm" or elapsed<BOARD_TIME: return ""
	if not state.helm: return "Take the helm" if state.adrift else ""
	if state.pending: return "Cancel docking"
	if state.ready and landing_ready(): return "Dock"
	return ""

func interact() -> void:
	if prompt().is_empty(): return
	if at_berth():
		shore._send_foot()
		if state.invite: shore._send("ride",{"boat":state.invite})
		else: shore._send("board")
		request_until=Time.get_ticks_msec()+1200
	elif not state.helm: send("take")
	elif state.pending: send("cancel")
	else: send("dock")

func secondary() -> void:
	if not action.visible: return
	if not state.helm: send("stay")
	elif state.canInvite: send("invite")
	elif state.passenger: send("swap")

func handle(event: InputEvent) -> bool:
	if shore.phase!="helm" or shore.town._world_input_blocked(): return false
	if event is InputEventScreenTouch:
		if pointer.has(event.index):
			if not event.pressed or event.canceled:
				if pointer[event.index]==tow: hold=0
				pointer.erase(event.index)
			return true
		if event.pressed:
			for b in [brake,action,tow,shore.use_platform]:
				if not b.is_visible_in_tree() or not b.get_global_rect().has_point(event.position): continue
				pointer[event.index]=b
				if b==action: secondary()
				elif b==tow: hold=Time.get_ticks_msec()
				elif b==shore.use_platform: interact()
				return true
	if event is InputEventScreenDrag and pointer.has(event.index):
		var b: Button=pointer[event.index]
		if not b.get_global_rect().has_point(event.position):
			if b==tow: hold=0
			pointer.erase(event.index)
		return true
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_RIGHT,JOY_AXIS_TRIGGER_LEFT]:
		return true
	if event is InputEventJoypadButton and event.device==shore.town._gamepad.device:
		match event.button_index:
			JOY_BUTTON_X:
				if event.pressed: interact()
				return true
			JOY_BUTTON_Y:
				if event.pressed: secondary()
				return true
			JOY_BUTTON_B:
				hold=Time.get_ticks_msec() if event.pressed else 0
				return true
	if event is InputEventKey and not event.echo:
		match event.physical_keycode:
			KEY_T:
				hold=Time.get_ticks_msec() if event.pressed else 0
				return true
			KEY_I:
				if event.pressed: secondary()
				return true
	return false

func reset_controls() -> void:
	hold=0
	pointer.clear()
	ready_input=false
	brake.hide()
	action.hide()
	tow.hide()
	shore.fingers.clear()
	shore.status.text=""

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(brake): reset_controls()

func _controls(motion: Vector2) -> void:
	if shore.town._world_input_blocked() or shore.town._gamepad_blurred:
		hold=0
		pointer.clear()
	if hold and Time.get_ticks_msec()-hold>=1000:
		hold=0
		send("tow")
		return
	if state.pending and state.tick-reported>=10:
		if landing_ready(): send("ready",{"port":state.pending})
		reported=state.tick
	if not state.helm or state.pending or state.tick-sent<3: return
	var pad=shore.town._gamepad
	var gas := -motion.y
	var x := motion.x
	var stop := brake.button_pressed or pointer.values().has(brake) or Input.is_physical_key_pressed(KEY_SPACE)
	if pad.device>=0 and pad.device in Input.get_connected_joypads():
		var trigger := Input.get_joy_axis(pad.device,JOY_AXIS_TRIGGER_RIGHT)-Input.get_joy_axis(pad.device,JOY_AXIS_TRIGGER_LEFT)
		if absf(trigger)>.28: gas=trigger
		var turn: float=pad.look().x
		if absf(turn)>absf(x): x=turn
		stop=stop or pad.jump_held()
	if shore.town._world_input_blocked() or shore.town._gamepad_blurred:
		ready_input=false
	elif elapsed>=BOARD_TIME and absf(gas)<.2 and absf(x)<.2 and not stop:
		ready_input=true
	var command := {"throttle":int(gas>.28)-int(gas<-.28),"steer":-x*(.55+.45*absf(x)),"brake":stop}
	if not ready_input: command={"throttle":0,"steer":0.,"brake":true}
	send("input",command)
	sent=state.tick

func refresh() -> void:
	if shore.phase in ["deck","key","snow"]:
		shore.status.text="Pier in use" if at_berth() and state.busy and not state.invite else ""
		return
	if shore.phase!="helm": return
	var live := elapsed>=BOARD_TIME
	brake.visible=live and state.helm and not state.pending
	tow.visible=live
	var other := ""
	if state.helm:
		if state.canInvite: other="Close invite" if state.open else "Invite rider"
		elif state.passenger and not state.pending: other="Swap seats"
	elif state.get("platform",false): other="Step ashore" if state.get("stay",false) else "Keep boat"
	action.visible=live and not other.is_empty()
	action.text=other
	var hint: String=state.notice
	if state.pending: hint="Dockingâ€¦"
	elif hold: hint="Hold to return to port"
	elif not state.helm: hint="Captain disconnected" if state.adrift else "Passenger"
	elif not ready_input and live: hint="Center controls to start"
	elif state.warning: hint="Shallow water"
	elif hint.is_empty(): hint="%d m/s" % roundi(absf(state.boat.speed))
	shore.status.text=hint

func _start_step() -> void:
	elapsed=0.
	from=shore.body.global_position
	origin_view=shore.town.camera.global_transform
	reset_controls()

func receive(s: Dictionary) -> void:
	var was_helm: bool=state.get("helm",false)
	state=s
	track_foot(s)
	if not s.aboard:
		if shore.phase in ["helm","tender"]:
			_start_step()
			shore.phase="disembark"
			shore.up.hide()
			shore.down.hide()
			shore.wading=true
			shore.stroke=false
			if s.port=="home":
				# A swim can lead to a first boarding at the platform.
				to=shore.town.ferry_link.to_global(Vector3(37.5,.67,-8.5))
				if shore._send("exit"): shore._wait("disembark")
			else:
				to=shore.offshore+Vector3.BACK*8.
		return
	if shore.phase!="helm":
		_start_step()
		home_confirmed=false
		shore.phase="helm"
		shore.up.hide()
		shore.down.hide()
		shore.use_platform.hide()
		shore.town.camera.environment=shore.before_fog
		shore.fog_blend=0.
		shore.wading=true
		shore.stroke=false
		shore.point=Vector3(s.boat.x,shore.SEA,s.boat.z)
		follow=s.boat.yaw
		shore.timeout=0
		request_until=0
	if was_helm!=s.helm: reset_controls()
	seat=1 if s.helm else 2
	shore._surface_traffic(s)

func _step_body(target: Vector3, t: float) -> void:
	var p := from.lerp(target,t)
	p.y+=sin(PI*t)*.42
	shore.body.global_position=p
	shore.body.active=false
	shore.body.velocity=Vector3.ZERO
	var anim: AnimationPlayer=shore.town.arena_animation
	if anim.current_animation!="idle": anim.play("idle",.12)
	anim.speed_scale=1.
	shore.town.arena_avatar.show()

func advance(dt: float, motion: Vector2) -> void:
	elapsed+=dt
	var blend := smoothstep(0.,BOARD_TIME,elapsed)
	var town=shore.town
	var camera: Camera3D=town.camera
	if shore.phase=="disembark":
		if state.port in ["reef","lantern","snow"]:
			var dock=shore.snow if state.port=="snow" else (shore.lantern if state.port=="lantern" else shore.platform)
			if not dock or not dock.detail_ready:
				elapsed=0.
				return
			for row in state.riders:
				if row.id==state.player and row.has("foot"):
					dock.foot=Vector3(row.foot.x,row.foot.y,row.foot.z)
					dock.heading=row.foot.yaw
					to=dock.to_global(dock.foot)
					break
		elif not home_confirmed: return
		_step_body(to,blend)
		town.look_yaw=0. if state.port=="home" else PI
		if state.port=="snow": town.look_yaw+=shore.snow.rotation.y
		town.look_pitch=-.23
		shore.tween_height=1.48
		shore._present(dt,false)
		camera.global_transform=origin_view.interpolate_with(camera.global_transform,blend)
		if blend>=1.:
			if state.port=="home":
				shore._restore()
				shore.net._send_pose()
			else:
				shore.phase="snow" if state.port=="snow" else ("key" if state.port=="lantern" else "deck")
				shore.next_packet=0
		return
	var hull=shore.charters.get(int(state.craft))
	if not hull or not hull.visible: return
	_controls(motion)
	var yaw: float=hull.global_rotation.y
	var p: Vector3=hull.global_position
	shore.point=Vector3(p.x,shore.SEA,p.z)
	_step_body(p+Vector3(-.73 if seat==1 else .73,1.03,-1.76).rotated(Vector3.UP,yaw),blend)
	town.arena_avatar.rotation.y=yaw-shore.body.rotation.y
	follow=lerp_angle(follow,yaw,1.-exp(-dt*7.))
	var dir := Vector3(sin(follow),0,cos(follow))
	height=lerpf(height,10. if state.boat.speed<0 or state.near else 6.7,1.-exp(-dt*5.))
	var eye := p-dir*15.+Vector3.UP*height
	var shot := Transform3D(Basis.IDENTITY,eye).looking_at(p+dir*6.+Vector3.UP*1.3)
	camera.global_transform=origin_view.interpolate_with(shot,blend)
