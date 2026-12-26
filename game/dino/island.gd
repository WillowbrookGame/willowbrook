extends "res://game/map.gd"
const Field := preload("res://game/dino/field.gd")
const Run := preload("res://game/dino/run.gd")
const Art := preload("res://game/dino/art.gd")
const Camp := preload("res://game/dino/camp.gd")
const MOVES := {KEY_LEFT:1,KEY_A:1,KEY_RIGHT:2,KEY_D:2,KEY_W:4,KEY_UP:4,KEY_SPACE:8,KEY_DOWN:16,KEY_S:16}
const PAD := {JOY_BUTTON_DPAD_LEFT:1,JOY_BUTTON_DPAD_RIGHT:2,JOY_BUTTON_A:4,JOY_BUTTON_X:8,JOY_BUTTON_Y:16}
var park := Camp.new()
var station := preload("res://game/dino/station.gd").new()
var _swipes := {}
var trail := preload("res://game/dino/trail.gd").new()
var display := preload("res://game/dino/hud.gd").new()
var book := preload("res://game/dino/journal.gd").new()
var fx := preload("res://game/dino/sound.gd").new()
var session: Node
var game: Run
var _saving := false
var _pending := false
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
var _slider := 0
var _notice := 0.
var _requested := false

func current_zone_id() -> String:
	return "dino"

func _build_town(env: Environment,sun: DirectionalLight3D) -> void:
	playground = null
	_sky = env
	sun.shadow_enabled = false
	Art.load_kit()
	add_child(park)
	park.build()
	add_child(trail)
	add_child(station)
	add_child(fx)

func _setup_zone_player() -> void:
	player.world_bounds = Vector2(20,18)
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
	display.view = camera
	trail.setup(_sky,camera)
	trail.hide()

func _ready() -> void:
	display.book = book
	super._ready()
	book.load_profile(profile)
	_old_scale = get_viewport().scaling_3d_scale
	if display.touch or OS.has_feature("web"):
		get_viewport().size_changed.connect(_fit_island)
		_fit_island()
	park.populate(book)
	_frontier()
	_mode("menu")

func _fit_island() -> void:
	# Keep the HUD at the full screen resolution on high-DPI devices.
	var pixels := maxf(1,get_window().size.x*get_window().size.y)
	var budget := 1060000. if DisplayServer.is_touchscreen_available() else 1900000.
	get_viewport().scaling_3d_scale = minf(_old_scale,clampf(sqrt(budget/pixels),.5,1))

func _exit_tree() -> void:
	if _active and is_instance_valid(session):session.dino_send("leave")
	if get_viewport().size_changed.is_connected(_fit_island):
		get_viewport().size_changed.disconnect(_fit_island)
	get_viewport().scaling_3d_scale = _old_scale
	super._exit_tree()

func _zone_blocks_world() -> bool:
	return display.mode!="walk"

func can_open_network_menu() -> bool:
	return not _zone_blocks_world() and super.can_open_network_menu()

func _interaction_text() -> String:
	if changing or zone_modal or _zone_blocks_world():return ""
	if _near_at(Camp.HUB,4.1):return "Expeditions"
	if _near_at(Camp.HALL,4.):return "Fossil Hall"
	if _near_at(Camp.NEST,4.):return "Hatchery"
	if _near_at(Camp.EXIT,3.4):return "Airfield"
	return ""

func _interact() -> void:
	match _interaction_text():
		"Expeditions":_command("menu")
		"Fossil Hall":_command("museum")
		"Hatchery":_command("nursery")
		"Airfield":_command("exit")

func _local() -> Dictionary:
	return {"paint":book.data.paint,"alias":"You","character":arena_avatar.get_meta("avatar_id"),"style":arena_avatar.get_meta("style","-----")}

func _frontier(route:=0) -> void:
	display.stage = 0
	display.route = route
	while display.stage<6 and book.data[book.track(route)]&(1<<display.stage):display.stage += 1

func _showcase() -> void:
	var state := display.mode
	if state in ["run","walk"] or display.wreck():return
	var id := mini(6,display.stage)*2
	if state in ["album","museum","nursery"]:id = display.specimen
	elif game and game.eggs:id = int(game.rows.back().id)
	trail.lighting(mini(6,display.stage) if state in ["menu","results","lobby"] else 0)
	var subject := state
	if state in ["menu","results","vote","lobby"] and display.route>=4:
		subject = "relic" if display.route==4 else "rig"
		id = display.stage
	park.showcase(subject,book,id,display.people if state=="lobby" else [_local()])
	park.frame(camera,0.)

func _mode(next: String) -> void:
	display.mode = next
	display.choice = 0
	display.message = ""
	display.boxes.clear()
	display.options.clear()
	display.paused = false
	_clock = 0.
	fx.enter(game if next=="run" else null)
	_sync_sound()
	_reset_input_context()
	var walk := next=="walk"
	player.movement_locked = not walk
	player.set_physics_process(walk)
	player.velocity = Vector3.ZERO
	arena_avatar.visible = walk
	outdoor_pets.visible = walk
	$WorldHUD.visible = walk
	park.visible = next!="run" and not display.wreck()
	if has_node("OnlineVisitors"):$OnlineVisitors.visible = walk
	camera.h_offset = 0
	camera.v_offset = 0
	if walk:trail.lighting(0)
	if walk:
		arena_animation.advance(0)
		camera.fov = 62
		_update_camera()
		_refresh_prompt()
	else:_showcase()

func _home(next: String) -> void:
	if _active:session.dino_send("leave")
	_active = false
	_saving = false
	_cmd = []
	if station.r:station.clear()
	if trail.run:trail.clear()
	game = null
	book.cargo = 0
	display.run = null
	display.stage = mini(6,display.stage)
	display.people = []
	_mode(next)

func _tell(s: String) -> void:
	display.message = s
	_notice = 3.

func _request(shared: bool) -> void:
	if not book.unlocked(display.stage,display.route) and not shared:return
	book.cargo = 0
	display.depth = 0
	if not shared and not OS.has_feature("web"):
		_begin([_local()],0,randi_range(1,999999),false,4)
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
	var cmd := display.stage+display.route*8
	if not OS.has_feature("web"):cmd += book.data[book.track(display.route)]*64+book.data.paint*8192
	session.dino_send("join" if shared else "solo",cmd)

func _begin(people: Array,seat: int,course: int,shared: bool,hp: int) -> void:
	if display.route>=4:game = Field.new(display.stage,display.route,course,people.size())
	else:game = Run.new(display.stage,display.route,course,people.size())
	game.hp = hp
	display.people = people
	display.seat = seat
	display.shared = shared
	display.run = game
	_last = -1
	_cmd = []
	display.flash = 0.
	_mode("run")
	if game is Field:
		display.cursor = 0
		display.pick = true
		trail.lighting(game.tier)
		station.start(game,camera,people)
	else:trail.start(game,people,book)
	if _gamepad_blurred and not shared:_command("pause")

func dino_packet(p: Dictionary) -> void:
	if p.action=="book":
		book.receive(p)
		_pending = false
		if not p.has("care") and display.mode=="menu":_frontier()
		park.populate(book)
		_showcase()
		if p.has("care"):_cared(int(p.care)/16,int(p.care)%16,book.ok)
		return
	if not _active:return
	_packet_at = Time.get_ticks_msec()
	match p.action:
		"busy","locked":
			_home("menu")
			_tell("Crew full or driving" if p.action=="busy" else "Unlock this region first")
		"lobby","start":
			if display.mode not in ["waiting","lobby","vote"]:return
			display.stage = int(p.level)
			display.route = int(p.mode)
			display.depth = int(p.depth)
			display.people = p.people
			display.seat = int(p.slot)
			_saving = false
			if p.action=="start":_begin(p.people,int(p.slot),int(p.seed),p.shared,int(p.hp))
			else:_mode("lobby")
		"step":
			if display.mode!="run":return
			if not game or int(p.frame)!=game.tick+51 or p.inputs.size()!=game.count:
				_home("menu")
				_tell("Lost the trail signal. Try again.")
				return
			_step(p.inputs)
		"result":
			if game and game.done:
				book.receive(p)
				_finish()
		"bank":
			_saving = false
			if p.ok:
				book.receive(p)
				_banked()
			else:_tell("Save failed. Try banking again.")

func _step(inputs: Array) -> void:
	_cmd = inputs
	var last := game.tag
	game.step(inputs)
	fx.step_sound(game,last)
	if last!=game.tag and not game is Field:
		trail.effect()
		var row: Dictionary = game.rows[absi(game.tag)]
		display.flash = display.t+.68
		if game.tag>0:
			if row.kind in Run.WORK:
				if row.kind not in ["photo","nest","mud"]:fx.chime(game.combo)
				display.feedback = "%d in a row!"%game.combo
				if row.kind=="photo":display.feedback = Run.SPECIES[row.id]+"   /   "+display.POSES[row.id]
				if row.kind=="cache":display.feedback = "Supplies collected!"
				if game.precise:display.feedback = "Perfect!   +5 amber"
			else:display.feedback = "Boost!" if game.boost else "Nice driving!"
		else:display.feedback = "Ouch!   -1" if game.code==4 else "Missed!"
	if game.done and not OS.has_feature("web"):
		book.settle(game,display.seat,display.depth)
		_finish()

func _finish() -> void:
	if not book.gain and _active:
		if not OS.has_feature("web"):session.dino_send("leave")
		_active = false
	park.populate(book)
	if game is Field and game.mode==Field.TOW and game.wedged:
		station.present(0.)
	elif station.r:station.clear()
	else:trail.clear()
	_mode("results")
	if book.gain:fx.celebrate(Camp.LEDGE+Vector3.UP*2)

func _banked() -> void:
	if display.route!=3:display.stage = mini(6,display.stage+1)
	_home("menu")
	_tell("%d amber banked"%book.data.amber)

func _care(action: int,id: int) -> void:
	if _pending:return
	if OS.has_feature("web"):
		if not session.admitted:return
		_pending = true
		session.dino_send("care",action*16+id)
	else:
		var saved := book.care(action,id)
		park.populate(book)
		_showcase()
		_cared(action,id,saved)

func _cared(action: int,id: int,saved: bool) -> void:
	display.cracks = 0
	if not saved:
		_tell("Could not save. Try again.")
		return
	if action<=2:fx.creature(id,action!=2)
	else:fx.chime(action+2)
	fx.confetti(Camp.LEDGE+Vector3.UP*2.)
	_tell(["Welcome to the island!","Full and happy!","Back with family!","Exhibit updated!","Fresh paint!"][action])

func _physics_process(dt: float) -> void:
	if changing:return
	# The reconnect gate opens as soon as the socket drops. The old room
	# cannot resume, even if the crew is in the lobby or solo is paused.
	if not session.admitted:
		_requested = false
		_pending = false
		if _active:
			_home("menu")
			_tell("Connection lost. Try again.")
	if zone_modal:return
	if OS.has_feature("web") and session.admitted and not _requested and session.zone=="dino":
		_requested = true
		session.dino_send("book")
	if _active and (display.mode=="waiting" or _saving or
			(display.mode=="run" and (not display.paused or display.shared))) and Time.get_ticks_msec()-_packet_at>8000:
		_home("menu")
		_tell("Connection lost. Try again.")
		return
	if _notice>0:
		_notice -= dt
		if _notice<=0:display.message = ""
	if display.mode=="walk":super._physics_process(dt)
	if display.mode!="run":
		if display.mode!="walk" and park.visible:park.frame(camera,dt)
		return
	if not display.shared and display.paused:return
	_clock += dt
	while _clock>=.05 and display.mode=="run":
		_clock -= .05
		var cmd := _taps|_steer
		for key in _held.values():cmd |= int(key)
		for key in display.fingers.values():cmd |= int(display.DRIVE.get(key,0))
		if display.route==5 and _slider:
			cmd = (cmd&24)|(_slider<<5)
			_slider = 0
		_taps = 0
		if display.paused or _gamepad_blurred:cmd = 0
		if display.route==4:
			if not _active:_step([0])
		elif _active:
			if cmd!=_last:
				_last = cmd
				session.dino_send("drive",cmd)
		else:_step([cmd])

func _sync_sound() -> void:
	fx.silence(display.muted or display.paused or _gamepad_blurred or zone_modal or changing)

func _process(dt: float) -> void:
	super._process(dt)
	_sync_sound()
	fx.mix_island(game if display.mode=="run" else null,dt)
	display.visible = not zone_modal
	if display.mode=="walk" and display.touch and enter_button.visible:enter_button.text = _interaction_text()
	if display.mode=="run" and (not display.paused or display.shared):
		if game is Field:
			station.present(dt)
		else:
			trail.present(dt,_cmd)


func _page(delta: int) -> void:
	display.cracks = 0
	display.part = randi_range(0,2)
	if display.mode=="menu":
		if display.route==3:display.route = 0
		display.stage = posmod(display.stage+delta,7)
	else:display.specimen = posmod(display.specimen+delta,7 if display.mode=="museum" else 14)
	_showcase()

func _command(action: String) -> void:
	if _saving or _pending:return
	var id := display.specimen
	if action.begins_with("part"):
		if int(action.right(1))==display.part:_care(3,id)
		else:_tell("Look for "+display.BONES[id].to_lower())
		return
	if action.begins_with("food"):
		if int(action.right(1))==display.DIET[id]:_care(1,id)
		else:_tell("Try another snack")
		return
	match action:
		"menu","walk":_home(action)
		"exit":_change_zone("res://game/airfield/airfield.tscn","dino_return")
		"album","museum","nursery":
			display.specimen = display.stage if action=="museum" else display.stage*2
			var found: int = {"album":book.data.shots,"museum":book.data.bones&~book.data.mount,"nursery":book.data.eggs&~book.data.released}[action]
			for j in 14:
				if found&(1<<j):
					display.specimen = j
					break
			_mode(action)
			_page(0)
		"paint":
			var next := (int(book.data.paint)+1)%4
			if book.data.amber<book.COSTS[next]:
				if book.data.paint==0:
					_tell("Earn 100 amber to unlock Lagoon")
					return
				next = 0
			_care(4,next)
		"hello":
			park.subject.mood = 1.
			fx.creature(id)
		"crack":
			park.wobble = .42
			display.cracks += 1
			fx.cue(fx.PICK,-10.,1.+display.cracks*.11)
			if display.cracks>=3:_care(0,id)
		"release":_care(2,id)
		"pick","brush":display.pick = action=="pick"
		"site","tow":
			_frontier(4 if action=="site" else 5)
			_showcase()
		"first":
			_frontier(display.route if display.route>=4 else 0)
			_showcase()
		"route":
			if display.route>=4:_frontier()
			else:display.route = (display.route+1)%4
			if display.route==3:display.stage = 6
			_showcase()
		"prev","next":_page(1 if action=="next" else -1)
		"solo","join":_request(action=="join")
		"retry":
			_home("menu")
			_request(false)
		"start":session.dino_send("start")
		"bank":
			if OS.has_feature("web"):
				_saving = true
				_packet_at = Time.get_ticks_msec()
				session.dino_send("bank")
			elif book.bank():_banked()
			else:_tell("Save failed. Try again.")
		"push":
			if _active:
				_mode("vote")
				session.dino_send("push")
			else:
				display.stage += 1
				display.depth += 1
				_begin([_local()],0,randi_range(1,999999),false,mini(4,game.hp+1))
		"sound":
			display.muted = not display.muted
			_sync_sound()
		"pause","resume":
			if not game or game.done:return
			display.paused = not display.paused
			_sync_sound()
			display.choice = 0
			display.options.clear()
			display.boxes.clear()
			_reset_zone_inputs()
			if _active and not display.shared:
				session.dino_send("pause",int(display.paused))
				_packet_at = Time.get_ticks_msec()

func _reset_zone_inputs() -> void:
	_held.clear()
	_swipes.clear()
	display.fingers.clear()
	_steer = 0
	_slider = 0
	_taps = 0

func _on_window_blur() -> void:
	super._on_window_blur()
	fx.silence(true)
	if display.mode!="run" or display.paused or game.done:return
	if display.shared:
		# Browsers may suspend the tab before the next physics tick.
		# Don't keep steering the family's jeep while away.
		if _active:
			_last = 0
			session.dino_send("drive",0)
	else:
		_command("pause")

func _excavate(cell: int) -> void:
	if not game is Field or game.done or display.paused or not game.soil[cell]:return
	display.cursor = cell
	var cmd := cell+1+(32 if display.pick else 0)
	if _active:session.dino_send("pick",cmd)
	else:_step([cmd])

func _pointer(p: Vector2,id: int,pressed: bool,drag:=false) -> void:
	if not pressed:
		display.fingers.erase(id)
		_swipes.erase(id)
		return
	var key := display.hit(p)
	if display.mode=="run" and display.route==5 and not display.paused:
		# The same finger owns the carriage until lift, even if it drifts
		# off the rail. A second thumb can reel or brake without steering.
		if display.fingers.get(id)=="carriage" or (not drag and key=="carriage"):
			var bounds: Rect2 = display.boxes.get("carriage",Rect2())
			if bounds.size.x>0:
				_slider = 1+clampi(roundi((p.x-bounds.position.x)*200./bounds.size.x),0,200)
				display.fingers[id] = "carriage"
			return
		if drag and not display.fingers.has(id):return
	if key.begins_with("tile"):
		var tile := int(key.substr(4))
		if not drag:_swipes[id] = []
		if _swipes.has(id) and (not drag or not display.pick) and not tile in _swipes[id]:
			_swipes[id].append(tile)
			_excavate(tile)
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
	elif event is InputEventMouseMotion and (display.fingers.has(-1) or _swipes.has(-1)):_pointer(event.position,-1,true,true)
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
		if display.mode=="run" and display.route==4 and not display.paused:
			var side: int = game.side
			var delta := 0
			if action==1:delta = -1
			if action==2:delta = 1
			if k==JOY_BUTTON_DPAD_UP if pad else k in [KEY_W,KEY_UP]:delta = -side
			if k==JOY_BUTTON_DPAD_DOWN if pad else k in [KEY_S,KEY_DOWN]:delta = side
			if delta:
				display.cursor = posmod(display.cursor+delta,game.goal)
				return
			if k==JOY_BUTTON_Y if pad else k==KEY_TAB:
				display.pick = not display.pick
				return
			if k in [JOY_BUTTON_A,JOY_BUTTON_X] if pad else k in [KEY_E,KEY_ENTER,KEY_SPACE]:
				_excavate(display.cursor)
				return
		if display.mode=="run" and not display.paused and action:
			_taps |= action
			_held[k] = action
		elif (pad and k in [JOY_BUTTON_B,JOY_BUTTON_START]) or (not pad and k==KEY_ESCAPE):
			if display.mode in ["results","vote"] and book.gain:_command("bank")
			else:_command("pause" if display.mode=="run" else ("walk" if display.mode=="menu" else "menu"))
		elif not display.options.is_empty():
			if action in [1,2] and display.mode in ["menu","museum","album","nursery"]:_command("prev" if action==1 else "next")
			elif (pad and k==JOY_BUTTON_A) or (not pad and k in [KEY_E,KEY_SPACE,KEY_ENTER]):
				_command(display.options[display.choice%display.options.size()])
			else:
				var up := k in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP] if pad else k in [KEY_W,KEY_UP,KEY_LEFT,KEY_A]
				var down := k in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN] if pad else k in [KEY_S,KEY_DOWN,KEY_RIGHT,KEY_D]
				display.choice = posmod(display.choice+int(down)-int(up),display.options.size())
