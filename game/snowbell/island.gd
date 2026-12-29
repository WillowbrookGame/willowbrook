extends "res://game/map.gd"
const Race := preload("res://game/snowbell/race.gd")
const Art := preload("res://game/snowbell/island_art.gd")
const Kart := preload("res://game/snowbell/kart.gd")
const Display := preload("res://game/snowbell/hud.gd")
const Effects := preload("res://game/snowbell/sound.gd")
const PLANES := [preload("res://game/airfield/courier_0.glb"), preload("res://game/airfield/courier_1.glb"), preload("res://game/airfield/courier_2.glb")]
var club := preload("res://game/snowbell/club.gd").new()
var practice := false
var _old_scale := 1.0
var _roster: Array = []
var _interval := 0
var _focus_slot := 0
var _podium := false
var course: Race.Course
var art: Art
var display := Display.new()
var fx := Effects.new()
var plane: Node3D
var prop: Node3D
var session: Node
var race: Race
var karts: Array[Kart] = []
var reuse_practice_preview := false
var elapsed := 0.0
var _use := false
var _spin := false
var _axis_latched := false
var _track_latched := false
var _live := false
var _pending: Array = []
var _next_frame := 0
var _sent_at := 0
var _packet_at := 0
var _last_cmd := -1
var _last_note := ""
var _last_seed := -1
var music := preload("res://game/snowbell/music.gd").new()
var _gate_ready := true
var _selected := 0

# The connected island already has a built course. Standalone creates its own.
func _init(existing_art: Art = null) -> void:
	art = existing_art if existing_art else Art.new()
	course = existing_art.course if existing_art else Race.Course.new()

func current_zone_id() -> String:
	return "snowbell"

func _exit_tree() -> void:
	if _live and is_instance_valid(session): _leave()
	get_viewport().scaling_3d_scale = _old_scale
	super._exit_tree()

func _build_town(env: Environment,sun: DirectionalLight3D) -> void:
	playground = null
	add_child(art)
	art.build(course,env,sun)
	display.track = course
	add_child(fx)
	add_child(music)
	plane = PLANES[int(get_tree().get_meta("snowbell_paint",0))].instantiate()
	add_child(plane)
	prop = preload("res://game/airfield/propeller.glb").instantiate()
	plane.add_child(prop)
	prop.position = Vector3(0,1.22,1.76)
	plane.rotation.y = PI

func _setup_zone_player() -> void:
	player.world_bounds = Vector2(23,32)
	player.position = Vector3(4,.09,10)
	look_yaw = -PI*.25
	look_pitch = -.13
	player.rotation.y = look_yaw

func _setup_zone(_hud: CanvasLayer) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	layer.add_child(display)
	display.touch = camera_thumbstick.visible
	display.pad = _gamepad.device>=0
	session = get_node("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")

func _ready() -> void:
	display.club = club
	TRAVEL.prepare("plane")
	super._ready()
	club.load_garage(get_tree(),session)
	# Keep the HUD at native resolution on high-density touch screens.
	_old_scale = get_viewport().scaling_3d_scale
	if display.touch or OS.has_feature("web"):
		var pixels := maxf(1,get_window().size.x*get_window().size.y)
		get_viewport().scaling_3d_scale = minf(_old_scale,clampf(sqrt(1930000.0/pixels),.5,1))
	_mode("land")
	_flight()

func _zone_blocks_world() -> bool:
	return display.mode!="walk"

func can_open_network_menu() -> bool:
	return not _zone_blocks_world() and super.can_open_network_menu()

func _interaction_text() -> String:
	if changing or zone_modal or _zone_blocks_world(): return ""
	if _near_at(Art.GATE,4.2): return "Race karts"
	if _near_at(Art.SHOP,4.3): return "Customize kart"
	if _near_at(Art.CUPS,4.3): return "Trophy hall"
	if _near_at(Art.SCHOOL,4.3): return "Practice lap"
	if _near_at(Art.RUN,4.75): return "Fly home"
	return ""

func _interact() -> void:
	match _interaction_text():
		"Race karts": _garage()
		"Customize kart","Trophy hall":
			_garage()
			_mode("workshop" if _near_at(Art.SHOP,4.3) else "hall")
		"Practice lap": _start_practice()
		"Fly home": _mode("depart")

func _mode(value: String) -> void:
	elapsed = 0
	display.mode = value
	display.panel_time = 0.0
	display.quit_prompt = false
	_sync_audio()
	display.choice = 0
	display.message = ""
	display.fingers.clear()
	display.boxes.clear()
	_use = false
	var walk := value=="walk"
	player.movement_locked = not walk
	player.set_physics_process(walk)
	player.velocity = Vector3.ZERO
	arena_avatar.visible = walk
	outdoor_pets.visible = walk
	$WorldHUD.visible = walk
	art.home_label.visible = walk
	if has_node("OnlineVisitors"): $OnlineVisitors.visible = walk
	_reset_input_context()
	if walk:
		arena_animation.advance(0)
		camera.fov = 62
		_update_camera()
		_refresh_prompt()

func _flight() -> void:
	var arrive := display.mode=="land"
	var t := minf(1,elapsed/(5.6 if arrive else 4.2))
	var h := 16*(1-smoothstep(0,.65,t)) if arrive else 18*smoothstep(.41,1,t)
	var z := lerpf(87,12,1-pow(1-t,1.45)) if arrive else lerpf(12,-71,t*t)
	plane.position = Vector3(0,h+.04,z)
	plane.rotation.x = (.14 if arrive else -.23)*sin(PI*t)
	prop.rotation.z += .47
	fx.fly(plane.transform,15*(1-t if arrive else t),false,false,not fx.quiet)
	var reveal := sin(t*PI) if arrive else 0.0
	camera.global_position = plane.position+Vector3(lerpf(0,5,t)-10.0*reveal,5.1+3.8*reveal,10.3)
	camera.look_at(plane.position+Vector3(2.5*reveal,1,-3-2.5*reveal))
	display.fade = (1-smoothstep(0,.12,t)) if arrive else smoothstep(.8,1,t)
	if t>=1:
		fx.stop()
		if arrive:
			fx.chime(4)
			_mode("walk")
		else:
			_change_zone("res://game/airfield/airfield.tscn","snowbell_return")

func _local() -> Dictionary:
	return {"kit":club.kit,"alias":"You","character":arena_avatar.get_meta("avatar_id"),"style":arena_avatar.get_meta("style","-----")}

func _garage() -> void:
	_gate_ready = false
	practice = false
	display.practice = false
	_podium = false
	_clear_grid()
	_mode("menu")
	_set_track(_selected)
	var kart := Kart.new()
	add_child(kart)
	var driver := _local()
	kart.build(0,driver.character,driver.style,true,club.kit)
	if reuse_practice_preview: kart.set_meta("preview_driver",driver)
	kart.transform = course.frame(-9)
	karts.append(kart)
	_showcase()

func _set_track(index: int) -> void:
	if course.id!=index:
		course = Race.Course.new(index)
		art.set_track(course)
		plane.visible = index==Race.Course.SNOW
	display.track = course

func _cycle_track(direction: int) -> void:
	if display.mode not in ["menu","results"] or display.mode=="results" and (club.active or practice): return
	_selected = posmod(course.id+direction,Race.Course.NAMES.size())
	_set_track(_selected)
	var kart := karts[display.me if display.mode in ["results","interval"] else 0]
	kart.transform = course.frame(-9)
	_showcase()
	fx.chime(_selected+1)

func _showcase() -> void:
	if _podium:
		camera.fov = 46
		camera.position = Art.PODIUM+Vector3(sin(elapsed*.55)*1.35,4.7,12.2)
		var target := Art.PODIUM+Vector3(0,2.35,0)
		if display.size.x>display.size.y: target.x -= 3.35
		else: target.y -= 2.1
		camera.look_at(target)
		return
	var kart := karts[display.me if display.mode in ["results","interval"] else 0]
	var focus := kart.global_position + Vector3.UP*.87
	var right := kart.global_basis.x
	var dir := -kart.global_basis.z
	var side := 2.68+.42*sin(elapsed*.59)
	camera.fov = 49
	camera.global_position = focus + dir*3.7 + right*side + Vector3.UP*1.06
	var bias := camera.global_position.direction_to(focus).cross(Vector3.UP)
	if display.mode=="race":
		camera.look_at(focus)
	else:
		camera.look_at(focus-bias*1.14 if display.size.x>display.size.y else focus-Vector3.UP*1.3)

func _clear_grid() -> void:
	_podium = false
	for trophy in art.trophies: trophy.show()
	for kart in karts:
		kart.hide()
		kart.queue_free()
	karts.clear()
	art.courier.hide()
	for item in art.pickups: item.hide()
	fx.stop_kart()

func _start(people: Array, race_seed: int, slot: int, shared: bool) -> void:
	# Only a fresh winter showroom kart can go straight to the practice grid.
	# A retry, different driver/kit, other track or multiplayer always rebuilds.
	var preview: Kart
	if reuse_practice_preview and practice and not shared and slot==0 and course.id==Race.Course.SNOW \
			and display.mode=="menu" and karts.size()==1 and people.size()==1 \
			and karts[0].get_meta("preview_driver",{})==people[0]:
		preview = karts.pop_back()
		preview.remove_meta("preview_driver")
	_clear_grid()
	_mode("race")
	if club.round_id==0:
		_pending.clear()
		_next_frame = 0
		_roster = people.duplicate(true)
	_focus_slot = slot
	display.watching = ""
	display.practice = practice
	_last_cmd = -1
	_live = shared
	_last_seed = race_seed
	_last_note = ""
	music.previous = -1
	music.track = course.id
	race = Race.new(course,race_seed,people)
	race.level = display.lobby_level if shared else club.level
	if practice:
		race.grid.resize(1)
		race.order = race.grid.duplicate()
		race.grid[0].rank = 1
	race.present_taken.connect(_on_present_taken)
	race.trick_landed.connect(_on_trick_landed)
	race.power_used.connect(_on_power_used)
	race.rail_hit.connect(_on_rail_hit)
	display.race = race
	display.me = slot
	art.atmosphere(race.sky)
	for d in race.grid:
		var kart := preview if d.slot==0 else null
		if not kart:
			kart = Kart.new()
			add_child(kart)
			kart.build(d.slot,d.character,d.style,course.id==Race.Course.SNOW,d.kit)
		if not d.bot and d.slot!=slot:
			var label := Label3D.new()
			label.text = d.name.left(16)
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.font_size = 43
			label.pixel_size = .012
			label.outline_size = 13
			label.position.y = 2.26
			label.visibility_range_end = 32
			kart.body.add_child(label)
		karts.append(kart)
	fx.start_kart()
	fx.chime(0)
	_present(0)

func _start_practice() -> void:
	_gate_ready = false
	club.active = false
	practice = true
	_set_track(_selected)
	_solo()

func _solo() -> void:
	club.begin()
	display.queue.clear()
	var new_seed := randi_range(1,2147483645)
	if new_seed%3==posmod(_last_seed,3): new_seed += 1
	_start([_local()],new_seed,0,false)

func _join() -> void:
	if display.mode=="results": _garage()
	if not session.admitted:
		_back()
		session._toggle_menu(true)
		return
	_mode("lobby")
	display.lobby_level = club.level
	display.queue.clear()
	display.can_start = false
	_live = true
	_packet_at = Time.get_ticks_msec()
	session.rally_send("join",1024+(club.kit<<5)+(club.level<<3)+(4 if club.active else 0)+course.id)

func _leave() -> void:
	if _live: session.rally_send("leave")
	_live = false
	_interval = 0
	_pending.clear()

func _back() -> void:
	_leave()
	_clear_grid()
	_set_track(Race.Course.SNOW)
	art.atmosphere(0)
	look_yaw = 3*PI*.25
	player.rotation.y = look_yaw
	look_pitch = -.13
	display.walk_home = true
	_mode("walk")

func rally_packet(packet: Dictionary) -> void:
	if not _live or changing: return
	_packet_at = Time.get_ticks_msec()
	match packet.action:
		"busy":
			_online_error("Race in progress. Try again soon.")
		"lobby":
			if display.mode=="lobby":
				_set_track(int(packet.get("track",0)))
				karts[0].transform = course.frame(-9)
				club.active = packet.get("cup",false)
				display.lobby_level = int(packet.get("level",1))
				display.queue = packet.people
				display.can_start = packet.slot==0
		"start":
			if display.mode=="lobby":
				_set_track(int(packet.get("track",0)))
				_selected = course.id
				club.active = packet.get("cup",false)
				display.lobby_level = int(packet.get("level",1))
				club.begin()
				display.queue = packet.people
				_start(packet.people,int(packet.seed),int(packet.slot),true)
		"step":
			if display.mode not in ["race","interval"]: return
			if int(packet.frame)!=_next_frame or _pending.size()>360:
				_online_error("Lost the race connection. Try again.")
				return
			_next_frame += 1
			for i in 3: _pending.append(packet.inputs)

func _online_error(msg: String) -> void:
	_leave()
	_garage()
	display.message = msg

func _sync_audio() -> void:
	var blocked := _gamepad_blurred or zone_modal or changing or display.quit_prompt
	fx.silence(blocked or club.fx_off)
	music.set_audio(blocked or club.music_off,fx.quiet)

func _on_window_blur() -> void:
	super._on_window_blur()
	_sync_audio()

func _physics_process(delta: float) -> void:
	_sync_audio()
	fx.ambience(course.id,display.mode,delta)
	if changing or zone_modal: return
	if _live and (not session.admitted or Time.get_ticks_msec()-_packet_at>5000):
		_online_error("Connection lost. Try again.")
		return
	if _gamepad_blurred and not _live: return
	elapsed += delta
	art.animate(delta)
	match display.mode:
		"land","depart": _flight()
		"walk":
			super._physics_process(delta)
			# The player moves in its own physics tick. Use the last completed step.
			var step := player.get_position_delta()
			fx.walk(Vector2(step.x,step.z).length() if player.active and player.is_on_floor() else 0.)
			if not _near_at(Art.GATE,3.4): _gate_ready = true
			if _gate_ready and _near_at(Art.GATE,1.75): _garage()
		"race": _play(delta)
		"interval":
			_advance_frames()
			if display.mode=="interval": _showcase()
		_: _showcase()

func _process(delta: float) -> void:
	super._process(delta)
	display.online = session.admitted
	display.visible = not zone_modal
	if display.mode=="walk" and display.touch and enter_button.visible:
		enter_button.text = _interaction_text()

func _drive_input() -> int:
	if _gamepad_blurred or display.quit_prompt: return 10
	var device := _gamepad.device
	var tips := display.fingers.values()
	var axis := float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT) or "right" in tips)
	axis -= float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT) or "left" in tips)
	var drift := Input.is_physical_key_pressed(KEY_SPACE) or "drift" in tips or _spin
	var gas := Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP) or "gas" in tips
	if club.auto_gas and race.tick>=0:
		gas = "coast" not in tips
	var brake := Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)
	if device>=0:
		var stick := Input.get_joy_axis(device,JOY_AXIS_LEFT_X)
		if absf(stick)>.16: axis += stick
		axis += float(Input.is_joy_button_pressed(device,JOY_BUTTON_DPAD_RIGHT))-float(Input.is_joy_button_pressed(device,JOY_BUTTON_DPAD_LEFT))
		drift = drift or Input.is_joy_button_pressed(device,JOY_BUTTON_A)
		gas = gas or Input.get_joy_axis(device,JOY_AXIS_TRIGGER_RIGHT)>.28 or Input.get_joy_axis(device,JOY_AXIS_LEFT_Y)<-.4
		brake = brake or Input.get_joy_axis(device,JOY_AXIS_TRIGGER_LEFT)>.3 or Input.get_joy_axis(device,JOY_AXIS_LEFT_Y)>.4
	return roundi(clampf(axis,-1,1)*10)+10+(Race.DRIFT if drift else 0)+(Race.GAS if gas else 0)+(Race.BRAKE if brake else 0)+(Race.USE if _use else 0)

func _play(delta: float) -> void:
	var cmd := _drive_input()
	if race.grid[display.me].finish>0:
		cmd = 10 | (Race.USE if _use else 0)
	if _live:
		var now := Time.get_ticks_msec()
		if now-_sent_at>=45 or (_use and now-_sent_at>=20):
			_spin = false
			if cmd!=_last_cmd or now-_sent_at>350:
				session.rally_send("drive",cmd)
				_last_cmd = cmd
				_sent_at = now
				_use = false
		_advance_frames()
	else:
		if display.quit_prompt: return
		race.step([cmd])
		_use = false
		_spin = false
		_resolve()
	if display.mode=="race": _present(delta)

func _advance_frames() -> void:
	# Round transitions consume the same ordered steps on every client.
	# Keep any remaining steps, including the tail of a three-step packet.
	for i in mini(_pending.size(),maxi(1,_pending.size()-4)):
		var inputs: Array = _pending.pop_front()
		if _interval>0:
			_interval -= 1
			display.countdown = ceili(_interval*Race.DT)
			if not _interval: _next_race()
		else:
			race.step(inputs)
			_resolve()
			if not _live: break

func _next_race() -> void:
	_set_track((race.course.id+1)%4)
	_start(_roster,(_last_seed+7919)%2147483645+1,display.me,_live)

func _resolve() -> void:
	var mine := race.grid[display.me]
	if practice and mine.lap>0:
		mine.finish = mine.last_split
		race.done = true
	if race.first_finish: race.settle()
	if not race.done: return
	fx.stop_kart()
	if display.watching.is_empty():fx.fans()
	art.courier.hide()
	for item in art.pickups: item.hide()
	for kart in karts:
		kart.park()
		kart.visible = kart==karts[display.me]
	karts[display.me].transform = course.frame(-9)
	if not practice: club.score(race,display.me)
	if club.active and club.round_id<4 and _live:
		_interval = 7*Race.HZ
		display.countdown = 7
		_mode("interval")
	else:
		_leave()
		_mode("results")
	if club.active and club.round_id==4:
		_set_track(Race.Course.SNOW)
		_podium = true
		for trophy in art.trophies: trophy.hide()
		for n in 3:
			var kart := karts[club.standings[n]]
			kart.visible = true
			kart.transform = Transform3D(Basis(Vector3.UP,PI),Art.PODIUM+Art.STEPS[n])
		for n in range(3,5): karts[club.standings[n]].hide()
	_showcase()
	fx.celebrate((Art.PODIUM if _podium else karts[display.me].position)+Vector3.UP*1.8)

func _watch_next() -> void:
	for offset in race.grid.size():
		_focus_slot = (_focus_slot+1)%race.grid.size()
		var d := race.grid[_focus_slot]
		if not d.bot and not d.finish: break

func _on_present_taken(g: Dictionary) -> void:
	var distance: float = g.m-race.grid[display.me].meters
	if race.grid[display.me].finish: return
	if g.claimed_by==display.me:
		fx.chime(2)
		fx.chime(5)
	elif distance>=0 and distance<80:
		fx.confetti(course.fork_frame(g.m,g.x>0)*Vector3(g.x,2.9,0))

func _on_power_used(slot: int,item: int) -> void:
	if slot==display.me:fx.power(item)

func _on_rail_hit(slot: int) -> void:
	if slot==display.me:fx.cue(fx.BUMP,-13.,1.12,420)

func _on_trick_landed(sender: int,target: int,trick: int) -> void:
	if race.grid[display.me].finish or fx.quiet: return
	if target==display.me and sender!=target and trick in [Race.DISCO,Race.MAGNET,Race.MINI]:
		fx.power(trick)
	if display.me==sender or display.me==target:
		match trick:
			Race.DUCKS,Race.GUM: music.play_trick(trick==Race.DUCKS)
			Race.DISCO: fx.chime(4)
			Race.MINI: fx.chime(0)
			Race.MAGNET: fx.chime(5)

func _present(delta: float) -> void:
	var mine := race.grid[display.me]
	if mine.finish:
		if display.watching.is_empty():
			fx.stop_kart()
			fx.fans()
			fx.celebrate(karts[display.me].position+Vector3.UP)
		if race.grid[_focus_slot].finish or race.grid[_focus_slot].bot: _watch_next()
		display.watching = race.grid[_focus_slot].name
		display.quit_prompt = false
	var d := race.grid[_focus_slot]
	fx.drive(race,display.me,delta)
	music.play_tick(race.tick)
	for other in race.grid:
		var kart := karts[other.slot]
		kart.pose(other,course.fork_frame(other.meters,other.express),race.tick*Race.DT,delta)
		kart.visible = other==d or (other.finish==0 and other.meters>d.meters-2.1 and other.meters-d.meters<145)
	var height := d.height()
	var back := course.fork_frame(d.meters-6.18,d.express)
	var front := course.fork_frame(d.meters+6.2,d.express)
	camera.global_position = back*Vector3(d.lane*.91,3.16+height*.69,0)
	camera.look_at(front*Vector3(d.lane*.76,.68+height*.62,0))
	camera.rotate_object_local(Vector3.BACK,back.basis.x.y*.44-d.side*.004)
	camera.fov = lerpf(camera.fov,60+d.speed*.32+(5 if d.boost>0 else 0),1-exp(-6*delta))
	art.weather(d.meters)
	art.show_gates(race,d)
	if mine.finish: return
	var note := str(ceili(-race.tick*Race.DT)) if race.tick<=0 else (d.note if d.flash>0 else "")
	if note!="" and note!=_last_note and not d.item: fx.chime(5 if note=="0" else (1 if race.tick<0 else 3))
	_last_note = note

func _command(action: String) -> void:
	if display.mode=="race" and display.watching!="" and action=="exit":
		_back()
		return
	if display.quit_prompt and action not in ["resume","leave","exit"]: return
	if action in ["garage","hall","solo","cup","gas_mode","level","friends","practice","back","menu"]:
		fx.cue(fx.CLICK,-12.,1.12)
	match action:
		"prev": _cycle_track(-1)
		"next": _cycle_track(1)
		"solo": _solo()
		"cup": club.active = not club.active
		"level":
			club.level = (club.level+1)%3
			club.save()
		"gas_mode":
			club.auto_gas = not club.auto_gas
			club.save()
		"practice": _start_practice()
		"garage": _mode("workshop")
		"hall": _mode("hall")
		"body","wheels","wing","trail":
			club.cycle(["body","wheels","wing","trail"].find(action))
			_garage()
			_mode("workshop")
			display.choice = ["body","wheels","wing","trail"].find(action)
			karts[0].wing.visible = action=="wing"
			karts[0].exhaust.visible = action=="trail"
			fx.cue(fx.RATCHET,-9.,.9+display.choice*.074)
		"watch": _watch_next()
		"cheer": _use = true
		"menu": _garage()
		"friends": _join()
		"start":
			if display.can_start: session.rally_send("start")
		"item": _use = true
		"music","effects":
			if action=="music":club.music_off = not club.music_off
			else:club.fx_off = not club.fx_off
			_sync_audio()
			club.save()
			fx.cue(fx.CLICK,-11.)
		"exit","resume":
			display.quit_prompt = not display.quit_prompt
			_sync_audio()
			display.choice = 0
			display.fingers.clear()
			_spin = false
		"again":
			if club.active and club.round_id<4: _next_race()
			elif display.queue.is_empty():
				if club.active: _set_track(_selected)
				_solo()
			else: _join()
		"leave","back":
			if display.mode in ["workshop","hall"]: _garage()
			elif display.mode=="lobby":
				_leave()
				_garage()
			else: _back()

func _confirm() -> void:
	var pick := display.choice
	match display.mode:
		"menu": _command(["solo","friends","cup","level","garage","practice","hall","gas_mode","music","effects"][pick])
		"workshop": _command(["body","wheels","wing","trail","back"][pick])
		"hall": _command("back")
		"lobby": _command("start")
		"results": _command(["again","back","menu"][pick])
		"race":
			if display.quit_prompt: _command(["resume","leave"][pick])
			else: _use = true

func _move_choice(direction: int) -> void:
	var count := 2
	if display.mode=="menu": count = 10
	elif display.mode=="results": count = 3
	elif display.mode=="workshop": count = 5
	display.choice = posmod(display.choice+direction,count)

func _reset_zone_inputs() -> void:
	display.fingers.clear()
	_use = false
	_spin = false
	_axis_latched = false
	_track_latched = false

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		display.touch = true
		display.pad = false
	if not _zone_blocks_world() or zone_modal:
		super._input(event)
		return
	if changing or _gamepad_blurred: return
	get_viewport().set_input_as_handled()
	if display.mode in ["land","depart"]: return
	if display.mode=="interval":
		if event is InputEventMouseButton and event.device!=-1 and event.button_index==MOUSE_BUTTON_LEFT:
			_pointer(event.position,-1,event.pressed)
		elif event is InputEventJoypadButton and event.button_index==JOY_BUTTON_B and event.pressed: _back()
		elif event is InputEventKey and event.pressed and event.physical_keycode==KEY_ESCAPE: _back()
		elif event is InputEventScreenTouch:
			if event.canceled: display.fingers.erase(event.index)
			else: _pointer(event.position,event.index,event.pressed)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		display.pad = false
		display.touch = false
		match event.physical_keycode:
			KEY_E,KEY_ENTER: _confirm()
			KEY_M:
				if display.mode in ["menu","race"]: _command("music")
			KEY_F:
				if display.mode in ["menu","race"]: _command("effects")
			KEY_ESCAPE: _command("exit" if display.mode=="race" else "back")
			KEY_SPACE:
				if display.mode!="race": _confirm()
			KEY_LEFT,KEY_A:
				if display.mode=="race" and display.watching!="": _watch_next()
				elif display.quit_prompt: display.choice = 0
				else: _cycle_track(-1)
			KEY_RIGHT,KEY_D:
				if display.quit_prompt: display.choice = 1
				else: _cycle_track(1)
			KEY_UP,KEY_W: _move_choice(-1)
			KEY_DOWN,KEY_S: _move_choice(1)
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if _gamepad.device<0: _gamepad.attach(event.device)
		if event.device!=_gamepad.device: return
		_gamepad.update(event,true)
		display.pad = true
		display.touch = false
		if event is InputEventJoypadMotion:
			if event.axis==JOY_AXIS_LEFT_X and display.mode in ["menu","results"]:
				if absf(event.axis_value)<.28: _track_latched = false
				if absf(event.axis_value)>.63 and not _track_latched:
					_cycle_track(1 if event.axis_value>0 else -1)
					_track_latched = true
			elif event.axis==JOY_AXIS_LEFT_Y or (display.quit_prompt and event.axis==JOY_AXIS_LEFT_X):
				if absf(event.axis_value)<.28: _axis_latched = false
				if absf(event.axis_value)>.63 and not _axis_latched:
					_move_choice(1 if event.axis_value>0 else -1)
					_axis_latched = true
		elif event.pressed:
			match event.button_index:
				JOY_BUTTON_A:
					if display.mode!="race" or display.quit_prompt: _confirm()
				JOY_BUTTON_X: _confirm()
				JOY_BUTTON_B: _command("exit" if display.mode=="race" else "back")
				JOY_BUTTON_DPAD_LEFT:
					if display.quit_prompt: display.choice = 0
					else: _cycle_track(-1)
				JOY_BUTTON_DPAD_RIGHT:
					if display.mode=="race" and display.watching!="": _watch_next()
					elif display.quit_prompt: display.choice = 1
					else: _cycle_track(1)
				JOY_BUTTON_DPAD_UP: _move_choice(-1)
				JOY_BUTTON_DPAD_DOWN: _move_choice(1)
	elif event is InputEventScreenTouch:
		if event.canceled: display.fingers.erase(event.index)
		else: _pointer(event.position,event.index,event.pressed)
	elif event is InputEventScreenDrag and display.mode=="race" and display.fingers.get(event.index) in ["left","right",""]:
		var direction := display.hit(event.position)
		display.fingers[event.index] = direction if direction in ["left","right"] else ""
	elif event is InputEventMouseButton and event.device!=-1 and event.button_index==MOUSE_BUTTON_LEFT:
		_pointer(event.position,-1,event.pressed)

func _pointer(p: Vector2,index: int,down: bool) -> void:
	var id := display.hit(p)
	if down:
		display.fingers[index] = id
		if id=="item": _command(id)
		# A spin tap may start and end between two 20 Hz network samples.
		if id=="drift" and race.grid[display.me].jump>.32: _spin = true
	else:
		if id!="" and id!="item" and display.fingers.get(index,"")==id: _command(id)
		display.fingers.erase(index)
