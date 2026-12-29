extends "res://voyage_islands.gd"
## The signed-in Web session owns transport, recovery and progress.
var controller
var latest := {}
var left_terminal := false
var exiting := false
var locker: Control
var deck_locker: Control
var locker_ready := false
const LANDING_FRAMES := 12
var locker_wait := LANDING_FRAMES
var deck_mode := ""
var gear_up
var dive_prep
var _deck_files
var _prefetched:=false
var entry_requested := false
var entry_checked := false
var swimmer := Vector3.ZERO
var paddle_yaw := 0.
const Stick := preload("res://game/movement_thumbstick.gd")
var move_stick := Stick.new()
var look_stick := Stick.new()
var _move_id := -1
var _look_id := -1
var _touch_move := Vector2.ZERO
var _touch_look := Vector2.ZERO
var _view_yaw := 0.
var _view_pitch := -.17
var _controls_mode := ""
var _drag_view := false
var _sky_light
var _sea_weights := Vector3.INF
var _sea_haze := Color("cae7fa")
var _snow_haze := Color("d9edff")

func _read_routes() -> Dictionary:
	return read("connected_routes")

func _ready() -> void:
	super._ready()
	look_stick.camera_control = true
	for stick in [move_stick,look_stick]:
		layer.add_child(stick)
		stick.size = Vector2(156,156)
		stick.position = Vector2(1100 if stick==look_stick else 24,540)
		stick.hide()
	if account and "world_light" in account and account.world_light.active:
		_sky_light = account.world_light
		var sky := ShaderMaterial.new()
		sky.shader = preload("res://game/town_assets/jubilee/festival_sky.gdshader")
		daylight.sky.sky_material = sky
		daylight.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		_apply_sea_light()

func sea_haze(snow_mix: float) -> Color:
	return _sea_haze.lerp(_snow_haze,snow_mix)

func _apply_sea_light() -> void:
	if not _sky_light or _sky_light.weights == _sea_weights: return
	_sea_weights = _sky_light.weights
	var sky := daylight.sky.sky_material as ShaderMaterial
	sky.set_shader_parameter("horizon",_sky_light.color(Color("d9f2fa"),Color("648cd5"),Color("ff9764"),Color("ffcb9c")))
	sky.set_shader_parameter("zenith",_sky_light.color(Color("3b92d9"),Color("102454"),Color("764898"),Color("727cd7")))
	sky.set_shader_parameter("moonlight",_sea_weights.x)
	daylight.ambient_light_color = _sky_light.color(Color("dbe8ff"),Color("87adff"),Color("dbb9ef"),Color("c5c8ff"))
	sea_sun.light_color = _sky_light.color(Color.WHITE,Color("92bcff"),Color("ffac68"),Color("ffcc9e"))
	sea_sun.light_energy = 1.05*(1.-.54*_sea_weights.x)
	_sea_haze = _sky_light.color(Color("cae7fa"),Color("405d9d"),Color("e59689"),Color("e5b4af"))
	_snow_haze = _sky_light.color(Color("d9edff"),Color("668aca"),Color("f0acad"),Color("edcbd0"))
	daylight.fog_light_color = _sea_haze
	var tint: Color = _sky_light.color(Color.WHITE,Color("284786"),Color("ff9469"),Color("e3a3a9"))
	ocean.material_override.set_shader_parameter("sea_tint",Vector3(tint.r,tint.g,tint.b))

func _mainland() -> void:
	if not staging: super._mainland()

func build_mainland() -> void:
	super._mainland()

func _connect_harbor(_port: int) -> void:
	pass

func _process(dt: float) -> void:
	_apply_sea_light()
	super._process(dt)
	var mode := ""
	if _on_key() and not failure and stops[state.port].safe and deck_mode in ["","swim"]:
		mode = "swim" if _swimming() else "walk"
	if mode!=_controls_mode:
		_reset_sticks()
		_controls_mode = mode
		move_stick.visible = mode!=""
		look_stick.visible = mode!=""
	if not state.has("deck") or not state.deck.introduced or failure:
		if deck_locker or dive_prep or _deck_files: drop_locker()
		return
	if dive_prep:
		if not stops.reef.safe or state.aboard:
			cancel_dive()
		elif not locker:
			dive_prep.advance(self,_avatar(state.player))
			if gear_up and (dive_prep.failed or gear_up.advance(self)):
				_end_gear_up()
			if entry_requested and dive_prep.ready:
				request_dive()
	if locker_ready and not dive_prep and deck_mode=="" and stops.reef.safe:
		if not _prefetched:
			_prefetched=true
			_deck_files=load("res://game/scuba/reef_preparation.gd").new()
		elif _deck_files:
			_deck_files.advance(self,"")
	if locker_ready or not stops.reef.safe: return
	# Space the steps out on the deck. Leave docking and other ports alone.
	if locker_wait>0:
		locker_wait-=1
		return
	locker_wait=3
	if not deck_locker:
		deck_locker=load("res://game/scuba/dive_locker.gd").new()
		controller.get_parent().overlay.add_child(deck_locker)
		deck_locker.display(self,null,account,_avatar(state.player),0,true)
	elif deck_locker.prepare_next():
		locker_ready=true
		if deck_mode=="preparing": _open_locker()

func _open_locker() -> void:
	if not locker_ready:
		deck_mode="preparing"
		return
	deck_mode="locker"
	locker=deck_locker
	controller.reset()
	locker.open_deck()

# Only the server-confirmed locker action starts a new job. A saved suit,
# walking past the locker or seeing another diver never counts as intent.
func prepare_dive(animate := true) -> void:
	if not _on_platform(): return
	cancel_dive()
	_prefetched=true
	dive_prep=_deck_files if _deck_files and not _deck_files.failed else load("res://game/scuba/reef_preparation.gd").new()
	_deck_files=null
	dive_prep.prefetch_only=false
	if animate:
		deck_mode = "gear"
		gear_up = load("res://game/scuba/gear_up.gd").new()

func _end_gear_up() -> void:
	if gear_up: gear_up.finish()
	gear_up = null
	if deck_mode=="gear": deck_mode=""

func _on_platform() -> bool:
	return account.admitted and state.has("deck") and state.deck.introduced and not state.aboard and stops.reef.safe and failure.is_empty()

func cancel_dive() -> void:
	_end_gear_up()
	if dive_prep: dive_prep.close()
	dive_prep=null
	entry_requested=false
	entry_checked=false

# S4 verifies readiness only. S5 will use the same guard for the handoff.
func request_dive() -> bool:
	if not dive_prep or not _on_platform() or deck_mode!="" or dive_prep.failed: return false
	entry_requested=true
	if not dive_prep.ready: return false
	for row in state.riders:
		if row.id==state.player and row.get("suit","")==account.dive_style.look and not row.has("rest"):
			entry_checked=dive_prep.check_entry()
			entry_requested=false
			return entry_checked
	return false

func drop_locker() -> void:
	cancel_dive()
	if _deck_files: _deck_files.close()
	_deck_files=null
	_prefetched=false
	if deck_locker: deck_locker.queue_free()
	locker=null
	deck_locker=null
	locker_ready=false
	locker_wait=LANDING_FRAMES
	if deck_mode in ["locker","preparing"]: deck_mode=""

func _prepared_suit(row: Dictionary) -> ArrayMesh:
	if deck_locker and row.id==state.player:
		return deck_locker.prepared_mesh(_avatar(row.id))
	return null

func _receive() -> void:
	if latest.is_empty(): return
	var old_port := visiting
	state = latest
	latest = {}
	super._receive()
	if visiting!=old_port or failure:
		_reset_sticks()
		_view_yaw = 0.
		_view_pitch = -.17
	if not state.has("deck"):
		deck_mode = ""
	elif failure.is_empty():
		for row in state.riders:
			if row.id!=state.player: continue
			if row.has("rest"):
				if row.rest.kind=="swim" and deck_mode!="swim":
					swimmer = Vector3(row.rest.x,0,row.rest.z)
					paddle_yaw = row.rest.yaw
				deck_mode = row.rest.kind
			elif deck_mode in ["swim","sit"]: deck_mode = ""
			break
	if state.port!="home" or state.aboard or _flying():
		left_terminal = true
	elif left_terminal and not exiting:
		exit_terminal()

func _send(m: Dictionary) -> void:
	if not account.admitted or m.op in ["idle","transfer","garage","cast"]: return
	if not state.is_empty():
		m.flight = state.air.flight
		if not m.has("boat"): m.boat = state.craft
	m.type = "islandTravel"
	account._send_packet(m)

func _note(what: String) -> void:
	if what=="festival_constructed": rally.session = account
	super._note(what)

func exit_terminal() -> void:
	if exiting or state.is_empty() or state.port!="home" or state.aboard or _flying(): return
	exiting = true
	_send({"op":"exit"})

func _visitor_buttons() -> void:
	# Move and Look are the same analog controls as in Town.
	pass

func _reset_sticks() -> void:
	_move_id = -1
	_look_id = -1
	_touch_move = Vector2.ZERO
	_touch_look = Vector2.ZERO
	_drag_view = false
	move_stick.recenter()
	look_stick.recenter()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT: _reset_sticks()

func _orbit(delta: Vector2) -> void:
	_view_yaw = wrapf(_view_yaw-delta.x,-PI,PI)
	_view_pitch = clampf(_view_pitch-delta.y,-1.05,.65)

func _input(event: InputEvent) -> void:
	if _controls_mode=="" or not _on_key() or deck_mode not in ["","swim"]:
		super._input(event)
		return
	if event.device==InputEvent.DEVICE_ID_EMULATION: return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		_drag_view = event.pressed
		return
	if event is InputEventMouseMotion and _drag_view:
		_orbit(event.screen_relative*.003)
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		var id: int = event.index
		if event is InputEventScreenTouch:
			if id==_move_id:
				move_stick.recenter()
				_move_id=-1
				_touch_move=Vector2.ZERO
			if id==_look_id:
				look_stick.recenter()
				_look_id=-1
				_touch_look=Vector2.ZERO
			if event.pressed and not event.canceled:
				if _move_id<0 and move_stick.contains_point(event.position): _move_id=id
				elif _look_id<0 and look_stick.contains_point(event.position): _look_id=id
		if id==_move_id:
			_touch_move=move_stick.aim_at(event.position)
			return
		if id==_look_id:
			_touch_look=look_stick.aim_at(event.position)
			return
	super._input(event)

func _unhandled_key_input(event: InputEvent) -> void:
	if staging: return
	if event.is_pressed() and not event.is_echo() and event.keycode==KEY_R and buttons.has("checkDive"):
		_action("checkDive")
		return
	if event.is_pressed() and not event.is_echo() and event.keycode==KEY_E and buttons.has("use") and state.has("deck"):
		_action("use")
		return
	if event.is_pressed() and event.keycode==KEY_ESCAPE:
		if deck_mode!="":
			close_modal()
			return
		if dive_prep:
			cancel_dive()
			return
		if not in_activity: exit_terminal()
		return
	super._unhandled_key_input(event)

func _action(key: String) -> void:
	if staging or locker: return
	if key=="cancelDive":
		cancel_dive()
		return
	if key=="checkDive":
		if dive_prep and dive_prep.failed: prepare_dive(false)
		else: request_dive()
		return
	if key=="use" and state.has("deck"):
		touched.clear()
		if gear_up: _end_gear_up()
		elif deck_mode!="": close_modal()
		else: _visit(_station())
		return
	if key=="exit": exit_terminal()
	elif key not in ["cast","transfer"] and not exiting: super._action(key)

func _down(key: String) -> bool:
	if deck_mode!="": return false
	return _held(key)

func _held(key: String) -> bool:
	return super._down(key) or (not in_activity and controller.pressed(key))

func _rudder() -> float:
	var left := super._down("port")
	var right := super._down("starboard")
	if left or right: return int(left)-int(right)
	if in_activity or controller.context!="helm": return 0.
	# Both axes already have a dead zone. Keep fine corrections near centre
	# without sacrificing the D-pad or full-lock turning rate.
	var x: float = controller.stick.x
	if absf(controller.turn)>absf(x): x = controller.turn
	return -x*(.55+.45*absf(x))

func _walk_input(dt: float) -> void:
	super._walk_input(dt)
	if controller.stick!=Vector2.ZERO or controller.turn!=0.:
		rally.look -= controller.turn*dt*2.5
		rally.travel = -controller.stick

func _button(key: String,title: String,x: int,y: int,w: int,h: int,tint := INK) -> void:
	if controller.show_pad: title = controller.caption(key,title,_flying(),walking or _on_key())
	super._button(key,title,x,y,w,h,tint)

func _panel() -> void:
	if deck_mode!="" and not failure and deck_mode!="swim":
		buttons.clear()
		if locker: return
		if gear_up:
			_button("use","E    Skip",1030,622,214,70)
			_button("cancelDive","Cancel dive",28,622,214,70)
			return
		if deck_mode=="preparing":
			_card(Rect2(430,285,420,96),INK)
			_text(484,343,"Getting your gear ready…",23,MINT)
			_button("use","E    Cancel",459,598,362,76,MINT)
			return
		if deck_mode=="locked":
			_card(Rect2(295,236,690,164),INK)
			_text(340,282,"Dive locker",25,MINT)
			_text(340,325,"Talk to the Dive Master in the Dive Shop to unlock gear.",21)
			_text(340,364,"You can still swim by the ladder or call a charter at the pier.",20)
		_button("use","E    "+{"sit":"Stand up","window":"Back to deck","locked":"Keep exploring"}[deck_mode],459,598,362,76,MINT)
		return
	super._panel()
	if state.has("deck") and not failure and stops.reef.safe:
		if dive_prep:
			var message := "Preparing Reef…"
			if dive_prep.failed: message="Reef unavailable"
			elif entry_checked: message="Dive check passed"
			elif dive_prep.ready: message="Reef ready"
			elif entry_requested: message="Waiting for Reef…"
			_card(Rect2(434,20,412,65),INK)
			_text(434,60,message,21,MINT,412)
			if dive_prep.failed or (not entry_checked and not entry_requested):
				_button("checkDive","R    Retry" if dive_prep.failed else "R    Check dive",434,94,200,58,MINT)
			_button("cancelDive","Cancel dive",646,94,200,58)
		var label := _station()
		if label: _button("use","E    "+label,459,598,362,76,MINT)
	if not state.is_empty() and not failure and state.port=="home" and not state.aboard and not _flying():
		_button("exit","Walk away",835,24,192,62)

func _swimming() -> bool:
	return deck_mode=="swim"

func _seat() -> int:
	var seats: Array = stops.reef.d.deck.benches
	for i in seats.size():
		if ((local_pos-at(seats[i]))*XZ).length()>2.1: continue
		var taken := false
		for row in state.riders:
			if row.get("rest",{}).get("seat",-1)==i: taken = true
		if not taken: return i
	return -1

func _station() -> String:
	var deck: Dictionary = stops.reef.d.deck
	if deck_mode=="swim": return "Climb ladder"
	if ((local_pos-at(deck.ladder))*XZ).length()<2.2: return "Surface swim"
	if ((local_pos-at(deck.locker))*XZ).length()<2.45: return "Dive locker"
	if _seat()>=0: return "Sit in the shade"
	if absf(local_pos.x-.9)<2.22 and absf(local_pos.z-21)<2.45: return "Look through glass"
	return ""

func _visit(label: String) -> void:
	match label:
		"Look through glass": deck_mode = "window"
		"Sit in the shade": _send({"op":"sit","seat":_seat()})
		"Surface swim": _send({"op":"swim"})
		"Dive locker":
			if not state.deck.introduced:
				deck_mode = "locked"
				return
			_open_locker()

func close_modal() -> void:
	if gear_up:
		cancel_dive()
		return
	touched.clear()
	if deck_mode in ["sit","swim"]:
		_send({"op":"stand"})
		return
	if locker:
		if not locker._pending.is_empty(): return
		locker.dismiss()
		locker = null
		controller.reset()
	deck_mode = ""

func _controls() -> void:
	if deck_mode=="swim":
		if state.tick-walking_tick>=3:
			walking_tick = state.tick
			_send({"op":"paddle","x":swimmer.x,"z":swimmer.z,"yaw":wrapf(paddle_yaw,-PI,PI)})
	elif deck_mode!="sit": super._controls()

func _visitor_pose(row: Dictionary) -> Variant:
	if row.port!="reef" or not row.has("rest") or not stops.reef.safe: return super._visitor_pose(row)
	var p: Vector3
	var angle := PI*.5
	if row.rest.kind=="sit":
		# The land sit clip drops the hip almost to the rig origin.
		p = at(stops.reef.d.deck.benches[int(row.rest.seat)],.92)+Vector3.RIGHT*.18
	else:
		p = swimmer if row.id==state.player else Vector3(row.rest.x,0,row.rest.z)
		angle = paddle_yaw if row.id==state.player else row.rest.yaw
		# The crawl rotates the torso forward, lowering the head by .46 m.
		# Follow the clip blend, including for spectators.
		var stroke := _visitor_moving(row)
		var level := -.57 if stroke else -1.03
		if figures.has(row.id):
			var actor: Node3D = figures[row.id]
			level = move_toward(actor.get_meta("waterline",level),level,get_process_delta_time()*2.6)
			actor.set_meta("waterline",level)
		p.y = level+.04*sin(state.tick*.06)
	return Transform3D(Basis(Vector3.UP,angle),stops.reef.root.position+p)

# Walk and paddle relative to the view. The dock opens toward +Z,
# so screen-right points toward -X before the first camera turn.
func _advance_visitor(dt: float) -> bool:
	_local_stride = 0.
	if not focused or deck_mode not in ["","swim"]: return false
	var move := _touch_move
	var look := _touch_look
	if controller.context=="visitor":
		move += controller.stick
		look += controller.look
	move.x += int(super._down("starboard"))-int(super._down("port"))
	move.y += int(super._down("reverse"))-int(super._down("ahead"))
	move = move.limit_length()
	_orbit(look.limit_length()*Vector2(2.15,1.38)*dt)
	var dir := Vector3(-move.x,0,-move.y).rotated(Vector3.UP,_view_yaw)
	if _swimming():
		var previous := swimmer
		swimmer += dir*dt*2.6
		var pool: Array = stops.reef.d.deck.pool
		swimmer.x = clampf(swimmer.x,pool[0]-pool[2],pool[0]+pool[2])
		swimmer.z = clampf(swimmer.z,pool[1]-pool[3],pool[1]+pool[3])
		if swimmer.is_equal_approx(previous): return false
		var delta := swimmer-previous
		paddle_yaw = rotate_toward(paddle_yaw,atan2(delta.x,delta.z),dt*12.)
		return true
	var before := local_pos
	_step_on_key(dir*dt*6.)
	if before.is_equal_approx(local_pos): return false
	heading = rotate_toward(heading,atan2(dir.x,dir.z),dt*18.)
	_local_stride = move.length()*6.
	return true

func _visitor_camera(origin: Vector3) -> void:
	if deck_mode=="window":
		if figures.has(state.player): figures[state.player].hide()
		var pane := origin+Vector3(.9,0,21)
		camera.look_at_from_position(pane+Vector3(0,3.85,-.48),pane)
	elif deck_mode=="sit":
		camera.look_at_from_position(origin+Vector3(.1,2.35,19.94),origin+Vector3(-4,1.29,21))
	else:
		var pivot := origin+(swimmer+Vector3.UP*.55 if _swimming() else local_pos+Vector3.UP*1.48)
		var yaw := Basis(Vector3.UP,_view_yaw+PI)
		var boom := yaw*Basis(Vector3.RIGHT,clampf(_view_pitch,-.48,.14))
		var eye := pivot+boom*Vector3(.7,.3,3.85)
		eye.y = maxf(eye.y,origin.y+.45)
		camera.global_transform = Transform3D(yaw*Basis(Vector3.RIGHT,_view_pitch),eye)
		if gear_up:
			var focus := origin+local_pos+Vector3.UP*.83
			var shot := Transform3D(yaw,focus+yaw*Vector3(0,.32,2.68)).looking_at(focus)
			camera.global_transform = camera.global_transform.interpolate_with(shot,gear_up.framing)

# The ferry strip belongs to the paused walking world. Only borrow its art.
var shore_view
func stream_beach(ferry_link) -> void:
	var distance := Vector2(boat.position.x+5.,boat.position.z-122.).length()
	if distance>225.:
		if shore_view:
			shore_view.queue_free()
			shore_view = null
			offshore.show()
		return
	if not shore_view and distance<175.:
		shore_view = load("res://connected_coast.gd").new()
		add_child(shore_view)
		shore_view.begin(ferry_link)
	if shore_view and not shore_view.finished:
		shore_view.advance()
		if shore_view.finished:
			offshore.hide()
			shore_view.show()

func _travel_scenery(enabled: bool) -> void:
	super._travel_scenery(enabled)
	if shore_view: shore_view.visible = enabled and shore_view.finished

func beach_ready() -> bool:
	return shore_view!=null and shore_view.finished
