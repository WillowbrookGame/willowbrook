extends "res://game/map.gd"
const River := preload("res://game/rapids/river.gd")
const Fleet := preload("res://game/rapids/fleet.gd")
const Reserve := preload("res://game/rapids/reserve.gd")
const MOVES := {KEY_LEFT:1,KEY_A:1,KEY_RIGHT:2,KEY_D:2,KEY_W:4,KEY_UP:4,KEY_SPACE:8,KEY_DOWN:16,KEY_S:16,KEY_E:32}
const PAD := {JOY_BUTTON_DPAD_LEFT:1,JOY_BUTTON_DPAD_RIGHT:2,JOY_BUTTON_A:4,JOY_BUTTON_X:8,JOY_BUTTON_B:16,JOY_BUTTON_Y:32}
var reserve := Reserve.new()
var water := preload("res://game/rapids/waterway.gd").new()
var display := preload("res://game/rapids/hud.gd").new()
var book := preload("res://game/rapids/logbook.gd").new()
var fx := preload("res://game/airfield/effects.gd").new()
var waves := AudioStreamPlayer.new()
var preview: Fleet
var session: Node
var game: River
var _sky: Environment
var _old_scale := 1.
var _active := false
var _clock := 0.
var _last := -1
var _packet_at := 0
var _cmd := []
var _taps := 0
var _held := {}
var _steer := 0
var _notice := 0.
var _requested := false

func current_zone_id() -> String:
	return "rapids"

func _build_town(env: Environment,sun: DirectionalLight3D) -> void:
	playground = null
	_sky = env
	sun.shadow_enabled = false
	add_child(reserve)
	reserve.build()
	add_child(water)
	add_child(fx)
	add_child(waves)
	waves.stream = preload("res://game/beach_audio/gentle_waves_stereo.wav")
	waves.volume_db = -18
	waves.finished.connect(waves.play)
	waves.play()

func _setup_zone_player() -> void:
	player.world_bounds = Reserve.BOUNDS
	player.position = Vector3(0,.09,7)
	look_pitch = -.14
	look_yaw = 0
	player.rotation.y = 0

func _setup_zone(_hud: CanvasLayer) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	layer.add_child(display)
	display.touch = camera_thumbstick.visible
	display.pad = _gamepad.device>=0
	session = get_node("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")
	water.setup(_sky,camera)
	water.hide()

func _ready() -> void:
	display.book = book
	super._ready()
	book.load_profile(profile,session)
	_old_scale = get_viewport().scaling_3d_scale
	if display.touch or OS.has_feature("web"):
		get_viewport().size_changed.connect(_fit_water)
		_fit_water()
	reserve.populate(book)
	_mode("menu")

func _fit_water() -> void:
	# Keep the HUD at the full screen resolution on high-DPI devices.
	var pixels := maxf(1,get_window().size.x*get_window().size.y)
	var budget := 1240000. if DisplayServer.is_touchscreen_available() else 1900000.
	get_viewport().scaling_3d_scale = minf(_old_scale,clampf(sqrt(budget/pixels),.5,1))

func _exit_tree() -> void:
	if _active and is_instance_valid(session):session.river_send("leave")
	if get_viewport().size_changed.is_connected(_fit_water):
		get_viewport().size_changed.disconnect(_fit_water)
	get_viewport().scaling_3d_scale = _old_scale
	super._exit_tree()

func _zone_blocks_world() -> bool:
	return display.mode!="walk"

func can_open_network_menu() -> bool:
	return not _zone_blocks_world() and super.can_open_network_menu()

func _interaction_text() -> String:
	if changing or zone_modal or _zone_blocks_world():return ""
	if _near_at(Reserve.GATE,4.1):return "River runs"
	if _near_at(Reserve.SHOP,4.):return "Raft shop"
	if _near_at(Reserve.GUIDE,4.):return "Field guide"
	if _near_at(Reserve.EXIT,3.3):return "Firefly Woods"
	var i := reserve.nearest(player.position)
	if i>=0:return "Say hello" if reserve.hosts[i] else "Rescue mission"
	return ""

func _interact() -> void:
	match _interaction_text():
		"River runs":_mode("menu")
		"Raft shop":_mode("shop")
		"Field guide":_mode("guide")
		"Firefly Woods":_command("exit")
		"Say hello","Rescue mission":
			var i := reserve.nearest(player.position)
			_visit(i)
			fx.chime(i)
			if reserve.hosts[i]:fx.confetti(reserve.hosts[i].global_position+Vector3.UP)

func _local() -> Dictionary:
	return {"kit":book.kit,"alias":"You","character":arena_avatar.get_meta("avatar_id"),"style":arena_avatar.get_meta("style","-----"),"friend":book.next_friend()}

func _showcase() -> void:
	if preview:preview.free()
	preview = Fleet.new()
	reserve.add_child(preview)
	var party := display.people if display.mode=="lobby" and display.selected!=2 else [_local()]
	preview.build(party,int(party[0].kit),book.next_friend(),party.size()>1)
	preview.foam.hide()
	if preview.mascot:preview.mascot.rotation.y = PI+.66
	preview.position = Reserve.DOCK
	preview.rotation.y = PI-.81
	_frame_raft()

func _frame_raft() -> void:
	var screen := get_viewport().get_visible_rect().size
	var tall := screen.x<screen.y
	camera.fov = 52 if tall else 42
	camera.position = Reserve.DOCK+Vector3(0,4.24 if tall else 2.59,6.94)
	camera.look_at(Reserve.DOCK+Vector3(0,.82,0))
	camera.h_offset = 0 if tall else -1.68*screen.aspect()/1.6
	camera.v_offset = -1.96 if tall else 0

func _mode(next: String) -> void:
	if display.mode=="visit":display.visit.close()
	display.mode = next
	display.choice = 0
	display.message = ""
	display.boxes.clear()
	display.options.clear()
	display.paused = false
	_clock = 0.
	_reset_input_context()
	var walk := next=="walk"
	_set_walking(walk)
	reserve.visible = next!="run"
	camera.h_offset = 0
	camera.v_offset = 0
	if preview:preview.visible = false
	if next!="run":water.lighting(0)
	if walk:
		arena_animation.advance(0)
		camera.fov = 62
		_update_camera()
		_refresh_prompt()
	elif next not in ["run","visit"]:_showcase()

func _set_walking(walk: bool) -> void:
	player.movement_locked = not walk
	player.set_physics_process(walk)
	player.velocity = Vector3.ZERO
	arena_avatar.visible = walk
	outdoor_pets.visible = walk
	$WorldHUD.visible = walk
	if has_node("OnlineVisitors"):$OnlineVisitors.visible = walk

func _visit(index: int) -> void:
	if index<0 or index>=12:return
	_mode("visit")
	if index in [1,5,8]:water.lighting(4)
	display.visit.open(reserve,book,index)
	display.visit.animate(0.,camera)
	# Focus the first activity (or mission) after the two habitat arrows.
	display.choice = 2

func _cared(cmd: int,ok: bool) -> void:
	if not ok:
		_tell("Could not save. Try again.")
		return
	var id := cmd%12
	var task := int(cmd/12)
	if task==3:book.board()
	reserve.populate(book)
	if display.mode=="visit" and display.visit.id==id:
		display.visit.note("Ready to ride on your raft!" if task==3 else display.visit.PRIZES[task]+"  ✓")
		fx.chime(id+1)
		fx.confetti(reserve.hosts[id].global_position+Vector3.UP*.95)

func _care(key: String) -> void:
	var visit := display.visit
	var id := visit.id
	if key in ["earlier","later"]:
		_visit(posmod(id+(-1 if key=="earlier" else 1),12))
		display.choice = 0 if key=="earlier" else 1
		return
	if key=="mission":
		display.selected = River.EXPEDITION
		_request(false,id)
		return
	if not reserve.hosts[id]:return
	if key=="stop":
		visit.stop()
		display.choice = 2
		return
	if key in ["feed","brush","play"]:
		visit.begin(key)
		display.choice = 2
		return
	if key=="board" and book.count()<4:
		visit.note("Find %d more friends first"%(4-book.count()))
		return
	var task := 3 if key=="board" else visit.act(key)
	if task<0:return
	var cmd := task*12+id
	if OS.has_feature("web"):
		if not session.admitted:
			_tell("Reconnect to save")
			return
		session.river_send("care",cmd)
	else:_cared(cmd,book.care(id,task))

func _home(next: String) -> void:
	if _active:session.river_send("leave")
	_active = false
	_cmd = []
	if water.game:water.clear()
	game = null
	display.run = null
	display.people = []
	waves.volume_db = -18
	_mode(next)

func _tell(s: String) -> void:
	display.message = s
	_notice = 4.

func _request(shared: bool,mission:=-1) -> void:
	if not shared and not OS.has_feature("web"):
		var course := River.mission_course(mission) if mission>=0 else randi_range(1,999999)
		_begin([_local()],0,course,false,book.cave,mission)
		return
	if not session.admitted:
		if not OS.has_feature("web"):
			_home("walk")
			session._toggle_menu(true)
		else:_tell("Waiting for Willowbrook…")
		return
	_mode("waiting")
	_active = true
	_packet_at = Time.get_ticks_msec()
	if mission>=0:
		session.river_send("mission",mission*81+book.kit)
		return
	var code := book.kit*3+display.selected
	if not OS.has_feature("web"):
		if book.cave:code += 243
		code += (book.next_friend()+1)*486
	session.river_send("join" if shared else "solo",code)

func _begin(people: Array,seat: int,course: int,shared: bool,cave: bool,mission:=-1) -> void:
	game = River.new(display.selected,course,people.size(),cave)
	game.mission = mission
	display.people = people
	display.seat = seat
	display.shared = shared
	display.run = game
	_last = -1
	_cmd = []
	_mode("run")
	water.start(game,people,seat,book.next_friend())
	display.me = water.focus
	water.present(0,_cmd)
	waves.volume_db = -11
	if _gamepad_blurred and not shared:_command("pause")

func river_packet(p: Dictionary) -> void:
	if p.action=="card":
		book.receive(p)
		if p.has("care"):_cared(int(p.care),p.ok)
		else:reserve.populate(book)
		if display.mode in ["menu","shop","guide"]:_showcase()
		return
	if not _active:return
	_packet_at = Time.get_ticks_msec()
	match p.action:
		"busy":
			_home("menu")
			_tell("Crew is on the river. Try solo!")
		"lobby","start":
			if display.mode not in ["waiting","lobby"]:return
			display.selected = int(p.mode)
			display.people = p.people
			display.seat = int(p.slot)
			if p.action=="start":_begin(p.people,int(p.slot),int(p.seed),p.shared,p.cave,int(p.get("mission",-1)))
			else:_mode("lobby")
		"step":
			# Frames already in transit when leaving belong to the old boat.
			if display.mode!="run":return
			if game==null or int(p.frame)!=game.tick+61 or p.inputs.size()!=game.crew:
				_home("menu")
				_tell("Lost the river signal. Try again.")
				return
			_step(p.inputs)
		"result":
			if game and game.done:
				book.receive(p)
				_finish()

func _step(inputs: Array) -> void:
	water.queue_strokes(inputs)
	_cmd = inputs
	var boat := game.boats[display.me]
	var before := boat.saved
	game.step(inputs)
	if boat.saved>before:fx.chime(boat.saved+2)
	elif boat.flash==23 and boat.jet:fx.chime(1)
	if game.done and not OS.has_feature("web"):
		book.complete(game,display.seat)
		_finish()

func _finish() -> void:
	_active = false
	reserve.populate(book)
	water.clear()
	_mode("results")
	waves.volume_db = -18
	fx.celebrate(Reserve.DOCK+Vector3.UP)

func _physics_process(dt: float) -> void:
	if changing:return
	# The reconnect gate opens as soon as the socket drops. The old room
	# cannot resume, even if the crew is in the lobby or solo is paused.
	if not session.admitted:
		_requested = false
		if _active:
			_home("menu")
			_tell("Connection lost. Try again.")
	if zone_modal:return
	if OS.has_feature("web") and session.admitted and not _requested and session.zone=="rapids":
		_requested = true
		session.river_send("card")
	if _active and (display.mode=="waiting" or
			(display.mode=="run" and (not display.paused or display.shared))) and Time.get_ticks_msec()-_packet_at>8000:
		_home("menu")
		_tell("Connection lost. Try again.")
		return
	if _notice>0:
		_notice -= dt
		if _notice<=0:display.message = ""
	if display.mode=="walk":super._physics_process(dt)
	if display.mode!="run":
		reserve.animate(dt)
		if display.mode=="visit":display.visit.animate(dt,camera)
		if preview and preview.visible:
			preview.rotation.y = PI-.81+.24*sin(display.t*.57)
			preview.position.y = -.21+.042*sin(display.t*2.)
			preview.hull.rotation.z = .034*sin(display.t*3.4)
			preview.crew_pose(display.t,[],0.)
			_frame_raft()
		return
	if not display.shared and display.paused:return
	_clock += dt
	while _clock>=.05 and display.mode=="run":
		_clock -= .05
		var cmd := _taps|_steer
		for key in _held.values():cmd |= int(key)
		for key in display.fingers.values():cmd |= int(display.DRIVE.get(key,0))
		_taps = 0
		if display.paused or _gamepad_blurred:cmd = 0
		if _active:
			if cmd!=_last:
				_last = cmd
				session.river_send("drive",cmd)
		else:_step([cmd])

func _process(dt: float) -> void:
	super._process(dt)
	display.visible = not zone_modal
	if display.mode=="walk" and display.touch and enter_button.visible:enter_button.text = _interaction_text()
	if display.mode=="run" and (not display.paused or display.shared):water.present(dt,_cmd)


func _command(action: String) -> void:
	if action.begins_with("home"):
		_visit(int(action.substr(4)))
		return
	if display.mode=="visit" and action not in ["walk","menu","guide","exit"]:
		_care(action)
		return
	match action:
		"menu","walk","shop","guide":_home(action)
		"exit":
			if preload("res://game/firefly/crossing.gd").full_enabled():
				_change_zone(TOWN,"valley_return")
			else:
				_change_zone("res://game/firefly/woods.tscn","river_return")
		"prev","next":
			if display.mode=="menu":display.selected = posmod(display.selected+(1 if action=="next" else -1),3)
		"solo","join":_request(action=="join")
		"retry":_request(false,game.mission)
		"start":session.river_send("start")
		"0","1","2","3":
			book.cycle(int(action))
			_showcase()
		"pause":
			if not game or game.done:return
			display.paused = not display.paused
			display.choice = 0
			display.options.clear()
			_reset_zone_inputs()
			if _active and not display.shared:
				session.river_send("pause",int(display.paused))
				_packet_at = Time.get_ticks_msec()

func _reset_zone_inputs() -> void:
	_held.clear()
	display.fingers.clear()
	_steer = 0
	_taps = 0

func _on_window_blur() -> void:
	super._on_window_blur()
	if display.mode!="run" or display.paused or game.done:return
	if display.shared:
		# Browsers may suspend the tab before the next physics tick.
		# Don't keep steering the family's raft while away.
		if _active:
			_last = 0
			session.river_send("drive",0)
	else:
		_command("pause")

func _pointer(p: Vector2,id: int,pressed: bool,drag:=false) -> void:
	if not pressed:
		display.fingers.erase(id)
		return
	var key := display.hit(p)
	if display.mode=="visit" and key=="polish":
		# A burst of drag events can hit the same spot before the next draw.
		display.boxes.erase(key)
		_command(key)
		return
	if display.DRIVE.has(key):
		if key!=display.fingers.get(id):_taps |= display.DRIVE[key]
		display.fingers[id] = key
	elif not drag:_command(key)
	else:display.fingers.erase(id)

func _input(event: InputEvent) -> void:
	if not _zone_blocks_world() or zone_modal:
		super._input(event)
		return
	if changing or _gamepad_blurred:return
	get_viewport().set_input_as_handled()
	if event is InputEventScreenTouch:
		display.touch = true
		display.pad = false
		_pointer(event.position,event.index,event.pressed and not event.canceled)
	elif event is InputEventScreenDrag:_pointer(event.position,event.index,true,true)
	elif event is InputEventMouseButton and event.device!=-1 and event.button_index==MOUSE_BUTTON_LEFT:
		_pointer(event.position,-1,event.pressed)
	elif event is InputEventMouseMotion and (display.fingers.has(-1) or (display.mode=="visit" and event.button_mask&MOUSE_BUTTON_MASK_LEFT)):_pointer(event.position,-1,true,true)
	elif event is InputEventJoypadMotion or event is InputEventJoypadButton or event is InputEventKey:
		var pad := not event is InputEventKey
		if pad:
			if _gamepad.device<0:_gamepad.attach(event.device)
			if event.device!=_gamepad.device:return
			_gamepad.update(event,true)
		if event is InputEventJoypadMotion:
			if event.axis==JOY_AXIS_LEFT_X:
				_steer = 1 if event.axis_value< -.3 else (2 if event.axis_value>.3 else 0)
			return
		if not pad and event.echo:return
		display.pad = pad
		display.touch = false
		var k: int = event.button_index if pad else event.physical_keycode
		var action := int((PAD if pad else MOVES).get(k,0))
		if not event.pressed:
			_held.erase(k)
			return
		if display.mode=="run" and not display.paused and action:
			_taps |= action
			_held[k] = action
		elif (pad and k in [JOY_BUTTON_B,JOY_BUTTON_START]) or (not pad and k==KEY_ESCAPE):
			if display.mode=="visit":_command("stop" if display.visit.task!="" else "walk")
			else:_command("pause" if display.mode=="run" else ("walk" if display.mode=="menu" else "menu"))
		elif not display.options.is_empty():
			if action in [1,2] and display.mode=="menu":_command("prev" if action==1 else "next")
			elif (pad and k==JOY_BUTTON_A) or (not pad and k in [KEY_E,KEY_SPACE,KEY_ENTER]):
				_command(display.options[display.choice%display.options.size()])
			else:
				var up := k in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP] if pad else k in [KEY_W,KEY_UP,KEY_LEFT,KEY_A]
				var down := k in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN] if pad else k in [KEY_S,KEY_DOWN,KEY_RIGHT,KEY_D]
				display.choice = posmod(display.choice+int(down)-int(up),display.options.size())
