extends Node3D
## The course is shared. Movement, the clock, flags and pins belong to this climber.
const TRAVEL := preload("res://game/travel/transition.gd")
const Course := preload("res://game/balloon_climb/course.gd")
const Stars := preload("res://game/balloon_climb/stars.gd")
const Player := preload("res://game/player.gd")
const Looks := preload("res://game/avatars/catalog.gd")
const Shadow := preload("res://game/skyhill/ground_shadow.gd")
const Pad := preload("res://game/gamepad_state.gd")
const Touch := preload("res://game/touch_router.gd")
const Stick := preload("res://game/movement_thumbstick.gd")
const Fit := preload("res://game/hud_fit.gd")
const PanelHUD := preload("res://game/balloon_climb/hud.gd")
const Effects := preload("res://game/balloon_climb/effects.gd")
const SPEED := 5.7
const ZONE := "balloon_climb"
# Keep the six shared land rigs resident only while this scene is open. Late
# arrivals can instantiate a cached template without loading it mid-jump.
const WALKERS := [
	preload("res://game/avatars/trail/finn.glb"), preload("res://game/avatars/trail/june.glb"),
	preload("res://game/avatars/trail/kai.glb"), preload("res://game/avatars/trail/leo.glb"),
	preload("res://game/avatars/trail/mia.glb"), preload("res://game/avatars/trail/zoe.glb")
]
var player := Player.new()
var course := Course.new()
var camera := Camera3D.new()
var display := PanelHUD.new()
var hud := CanvasLayer.new()
var pad := Pad.new()
var touches := Touch.new()
var fx := Effects.new()
var sound := fx.sound
var stick := Stick.new()
var jump := Button.new()
var retry := Button.new()
var leave := Button.new()
var reset := Button.new()
var race := Button.new()
var look := Button.new()
var resume := Button.new()
var highest := 0
var selected := 0
var lower := Button.new()
var higher := Button.new()
var dive := Button.new()
var rescue := -1
var reward_spent := false
var balloon: Node3D
var resumed := false
var looking_back := false
var racing := false
var waiting := false
var countdown := -1
var winner := ""
var race_size := 0
var race_available := false
var lane := 0.0
var boost := true
var boost_pending := false
var last_grounded := .0
var boost_pop := .0
var session: Node
var avatar: Node3D
var anim: AnimationPlayer
var lite := false
var modal := false
var inactive := false
var exiting := false
var surface := 0
var furthest := 0
var last_height := 0.0
var checkpoint := 0  # Most recent numbered marker, including silver splits.
var anchor := 0      # Last gold save flag.
var spring_vector := Vector3.ZERO
var pins := 0
var falls := 0
var chain := 0
var high_chain := 0
var best := 0.0
var elapsed := 0.0
var started := false
var finished := false
var fireworks := 0
var resting := 0.0
var spring := -1
var spring_pending := false
var lock_time := .0
var facing := .0
var _scale := 1.0
var _floor_y := 0.0
var _cam_x := .0
var _cam_z := .0
var _ghost_timer := 0.0
var _near := {}
var _had_login := false
var _checked_arrival := false
var _space := false
var _held_jump := false
var _session_live := false
var boarding := false
var _flight_prompt := false
var _prepared := false
var _shadow := Shadow.new()

func _ready() -> void:
	TRAVEL.prepare("town")
	session = get_node_or_null("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")
	lite = OS.has_feature("web") and JavaScriptBridge.eval("window.willowbrookLite === true",true)
	_scale = get_viewport().scaling_3d_scale
	if not OS.has_feature("web"): highest = get_tree().get_meta("balloon_highest",0)
	selected = highest
	_world()
	_player()
	_buttons()
	get_viewport().size_changed.connect(_fit)
	get_window().focus_exited.connect(_blur)
	get_window().focus_entered.connect(_focus)
	Input.joy_connection_changed.connect(_connection)
	pad.follow_connected()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if session != null:
		if session.has_signal("balloon_save_failed"):
			session.balloon_save_failed.connect(func(): display.flash("Star could not be saved",Course.WHITE,1.65))
		session.bind_zone(ZONE,self,player,hud)
		_session_live = true
	_fit()
	_reset_at(0)
	if OS.has_feature("web"): course.prime_names()
	lock_time = 0
	_update_avatar()
	_update_lock()

func _takeoff() -> void:
	if _prepared: return
	_prepared = true
	var cover = JavaScriptBridge.get_interface("WillowbrookTakeoff")
	if cover==null: return
	boarding = true
	_clear_input()
	_update_lock()
	var departure: bool = cover.active() and cover.cinematic==true
	if not cover.active(): cover.begin()
	cover.stage("Unpacking the platforms…",.34)
	# Exercise the exact instanced landing material, without playing a sound,
	# sending a pickup or changing the state of a real platform.
	fx.burst("step",player.position+Vector3.UP,Course.SUN)
	if departure:
		await _board_course(cover)
	else:
		await RenderingServer.frame_post_draw
	course.prime_leg(2)
	await RenderingServer.frame_post_draw
	course.prime_leg(3)
	cover.stage("Opening the sky…",.91)
	var start := Time.get_ticks_msec()
	var last := start
	var smooth := 0
	# Keep the loading screen while the first sky and GPU variants settle.
	# Never require high FPS to start on a slower tablet.
	while true:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_msec()
		smooth = smooth+1 if now-last<40 else 0
		last = now
		if departure and smooth==2:
			cover.launch()
			sound.takeoff()
		var warm := course.sky.next_sky
		var sky_ready := course.center!=0 or (warm!=null and warm.texture!=null)
		if sky_ready and smooth>=12 and now-start>=530: break
		if now-start>=4200: break
	cover.stage("Ready for takeoff!",1.0)
	if departure and cover.ready():
		# Accept one new press once the button is on screen. Keep the usual
		# input lock through the fade so a held button cannot jump or retry.
		# A stalled browser decoder must not leave the controls locked.
		var limit := Time.get_ticks_msec()+8300
		_flight_prompt = true
		while _flight_prompt and cover.waiting(pad.device>=0) and Time.get_ticks_msec()<limit:
			await get_tree().process_frame
		_flight_prompt = false
	else:
		await get_tree().create_timer(.20,true,false,true).timeout
	cover.finish()
	await get_tree().create_timer(.28,true,false,true).timeout
	_clear_input()
	boarding = false
	if finished: cover.prepare(true)
	_update_lock()

func _board_course(cover) -> void:
	# Only the Town departure needs a staged draw. Ask WebGL for the player's
	# materials first, then the deck and landmarks, then the panorama.
	# These are the actual models. No duplicate scene or temporary colliders.
	var groups := course.chunks.values().filter(func(group): return group.visible)
	for group in groups: group.hide()
	course.sky.hide()
	await RenderingServer.frame_post_draw
	cover.stage("Tying the ropes…",.54)
	for group in groups:
		if is_instance_valid(group): group.show()
	await RenderingServer.frame_post_draw
	cover.stage("Painting the clouds…",.74)
	course.sky.show()
	await RenderingServer.frame_post_draw

func _world() -> void:
	var sky := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#86d9ff")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#fff5ed")
	env.ambient_light_energy = .86
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	sky.environment = env
	add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44,-26,0)
	sun.light_energy = .55
	add_child(sun)
	add_child(course)
	course.build(lite)
	add_child(fx)
	add_child(camera)
	camera.near = .1
	camera.far = 220
	camera.current = true

func _player() -> void:
	player.name = "Player"
	player.world_bounds = Vector2(21,3210)
	player.jump_enabled = true
	player.world_walk_scale = SPEED / Player.WORLD_WALK_SPEED
	player.floor_snap_length = .18
	player.process_physics_priority = -10
	player.flight_step = _vertical
	player.flight_horizontal = _steer
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .31
	capsule.height = 1.55
	shape.shape = capsule
	shape.position.y = .785
	player.add_child(shape)
	add_child(player)
	var gift := Course.Paint.new()
	Course._balloon(gift,Vector3.ZERO,Course.SUN,.145)
	gift.bar(Vector3.ZERO,Vector3(-1.12,-.54,-.38),.022,Course.WHITE)
	balloon = gift.put(player,"RescueBalloon")
	balloon.position = Vector3(1.12,1.56,.38)
	balloon.hide()
	var look: Dictionary = get_tree().get_meta("balloon_arrival",{})
	if get_tree().has_meta("balloon_arrival"): get_tree().remove_meta("balloon_arrival")
	_dress(look.get("character",Looks.DEFAULT),look.get("style","-----"))
	var ankle := Marker3D.new()
	player.add_child(ankle)
	ankle.position.y = .17
	_shadow.subject = ankle
	add_child(_shadow)
	# Skyhill's glider has a much wider footprint than a climber.
	(_shadow.mesh as PlaneMesh).size = Vector2(.92,.92)

func _dress(id: String, style: String) -> void:
	if is_instance_valid(avatar):
		if avatar.get_meta("avatar_id") == id and avatar.get_meta("style","-----")==style: return
		player.remove_child(avatar)
		avatar.queue_free()
	avatar = Looks.instantiate_player(id,Looks.Activity.LAND,style)
	avatar.name = "ArenaAvatar"
	player.add_child(avatar)
	avatar.scale = Vector3.ONE*2.5
	avatar.rotation.y = PI
	anim = Looks.animator(avatar)
	anim.play("idle")

func _update_avatar() -> void:
	if OS.has_feature("web") and is_instance_valid(session) and session.admitted:
		if not _had_login:
			sound.load_preference(session)
			_dress(session.player_avatar_id(),str(session.wardrobe.get("style","-----")))
			if not _checked_arrival and not started and surface==0 and not racing:
				# Restore before takeoff hides the starting platform groups.
				lane = -.86 if session.skate_profile_id()%2 else .86
				player.position.x = lane
				_follow(1)
				_load_flag()
				if surface==0: session.space_room_arrival()
			_checked_arrival = true
		_had_login = true
		if not _prepared: _takeoff()
	else:
		_had_login = false

func _load_flag() -> void:
	highest = Course.safe_leg(int(session.activities.value("climb",0)))
	selected = highest
	var start: int = session.activities.climb_start()
	# Older accounts only have a highest unlocked flag.
	if start<0 or start>highest or Course.stage_start(start)!=start:
		start = Course.stage_start(highest)
	if start>0: _resume_at_flag(start)

func _save_flag(id: int) -> bool:
	var n := Course.leg(id)
	if session!=null and "activities" in session:
		if not session.activities.submit(session,"climb",maxi(highest,n),false,Course.stage_start(n)):
			display.flash("Checkpoint not saved. Reconnect.",Course.WHITE,2.0)
			return false
	elif n>highest:
		get_tree().set_meta("balloon_highest",n)
	if n>highest:
		highest = n
		selected = n
	return true

func _continue() -> void:
	if _blocked() or racing or highest<=0 or surface!=0: return
	_resume_at_flag(Course.safe_leg(clampi(selected,0,highest)))
	_save_flag(checkpoint)

func _select(step: int) -> void:
	if _blocked() or not resume.visible: return
	selected = clampi(selected+step,1,highest)
	while Course.safe_leg(selected)!=selected:
		selected += signi(step)
	_resume_buttons()

func _resume_buttons() -> void:
	resume.visible = highest>0 and not racing and surface==0 and player.is_on_floor()
	lower.visible = resume.visible and selected>1
	higher.visible = resume.visible and selected<highest
	if resume.visible:
		resume.text = "Flag %d   •   %s"%[selected+1,Course.altitude(Course.at(Course.FLAGS[selected]).y)]

func _resume_at_flag(n: int) -> void:
	checkpoint = Course.FLAGS[n]
	anchor = Course.FLAGS[Course.safe_leg(n)]
	reward_spent = false
	_reset_at(checkpoint)
	furthest = roundi(last_height)
	elapsed = 0
	started = false
	resumed = true
	display.flash(Course.NAMES[Course.stage(checkpoint)]+"   •   Flag %d / 51"%(n+1),Course.SUN,1.6)

func _buttons() -> void:
	hud.name = "ClimbHUD"
	add_child(hud)
	hud.add_child(display)
	display.climb = self
	sound.controls(hud,display,session)
	hud.add_child(stick)
	stick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	stick.visible = Fit.touch_available()
	for btn: Button in [leave,retry,reset,jump,race,look,resume,lower,higher,dive]:
		hud.add_child(btn)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_stylebox_override("normal",display.skin(btn in [jump,dive],false))
		btn.add_theme_stylebox_override("hover",display.skin(btn in [jump,dive],true))
		btn.add_theme_stylebox_override("pressed",display.skin(btn in [jump,dive],true))
		for state in ["font_color","font_hover_color","font_pressed_color"]:
			btn.add_theme_color_override(state,display.INK if btn in [jump,dive] else display.WHITE)
	dive.hide()
	dive.pressed.connect(_dive)
	jump.text = "JUMP"
	jump.visible = stick.visible
	jump.button_down.connect(_press_jump)
	retry.pressed.connect(_retry)
	reset.pressed.connect(_restart)
	leave.pressed.connect(_return)
	look.pressed.connect(_toggle_view)
	race.pressed.connect(_toggle_race)
	race.hide()
	look.text = "Look back"
	resume.pressed.connect(_continue)
	lower.text = "<"
	higher.text = ">"
	lower.pressed.connect(_select.bind(-1))
	higher.pressed.connect(_select.bind(1))
	resume.hide()
	lower.hide()
	higher.hide()
	touches.configure(hud,player,jump,_press_jump,stick)

func _fit() -> void:
	var win := get_window().size
	var size := get_viewport().get_visible_rect().size
	if size.x < 1 or size.y < 1: return
	var s := Fit.touch_scale(get_viewport())
	var limit := sqrt((1200000.0 if lite else 2000000.0)/maxf(1,win.x*win.y))
	get_viewport().scaling_3d_scale = minf(_scale,maxf(.5,limit))
	camera.fov = 61 if size.x>size.y else 75
	display.factor = s
	# Keep the upper right clear for the browser's Stars and Family chat.
	retry.text = "Retry" if stick.visible or size.x/s<600 else "Retry   R"
	reset.text = "Restart"
	leave.text = "Town"
	var row := minf(size.x/s-16,400.)
	var y := size.y-57*s
	if stick.visible:
		stick.fit_hud(size.x,s)
		Fit.right_button(jump,Vector2(102,74),24,s)
		var room := (size.x-2*maxf(stick.offset_right,-jump.offset_left))/s-16
		# Four 66 px buttons plus three gaps fit between the touch targets
		# even on short landscape phones. Keep Look back clear above them.
		if room>=4*66+3*8:
			row = minf(row,room)
		else:
			y = size.y - (maxf(-stick.offset_top/s,115)+55)*s
	var width := (row-24)/4
	var start := (size.x-row*s)/2
	sound.fit(Vector2(start+3*(width+8)*s,y),s,width)
	for i in 3:
		var b: Button = [leave,reset,retry][i]
		b.add_theme_font_size_override("font_size",roundi(15*s))
		b.position = Vector2(start+i*(width+8)*s,y)
		b.size = Vector2(width,42)*s
	jump.add_theme_font_size_override("font_size",roundi(20*s))
	dive.add_theme_font_size_override("font_size",roundi(19*s))
	dive.size = Vector2(224,54)*s
	dive.position = Vector2((size.x-dive.size.x)*.5,y-66*s)
	for b: Button in [look,race]:
		b.add_theme_font_size_override("font_size",roundi(14*s))
		b.position = Vector2(14,172 if b==look else 218)*s
		b.size = Vector2(125,40)*s
	if size.y/s<505:
		look.position = Vector2(14,142)*s
		race.position = Vector2(147,142)*s

	var origin := Vector2(14,264) if size.y/s>=570 else Vector2(14,190)
	if size.y/s<570 and size.y/s>=505 and size.x/s>=410: origin = Vector2(146,172)
	if size.x/s>=540 and size.y/s<505: origin = Vector2(280,142)
	for i in 3:
		var b: Button = [lower,resume,higher][i]
		b.add_theme_font_size_override("font_size",roundi((14 if i==1 else 18)*s))
		b.position = (origin+Vector2([0,45,210][i],0))*s
		b.size = Vector2(160 if i==1 else 40,40)*s

func _connection(id: int, connected: bool) -> void:
	if not connected: pad.detach_device(id)
	pad.follow_connected()
	_clear_input()

func _clear_input() -> void:
	_space = false
	_held_jump = false
	touches.reset()
	pad.suspend()
	player.held.clear()
	player.gamepad_motion = Vector2.ZERO
	player.jump_buffer = 0

func _blur() -> void:
	inactive = true
	_clear_input()
	_update_lock()

func _focus() -> void:
	inactive = false
	_update_lock()

func set_zone_modal(value: bool) -> void:
	modal = value
	_clear_input()
	_update_lock()

func can_open_network_menu() -> bool:
	return not _blocked()

func _blocked() -> bool:
	return boarding or exiting or inactive or modal

func _update_lock() -> void:
	sound.suspend(exiting or inactive or modal)
	sound.button.disabled = _blocked()
	player.set_physics_process(not _blocked())
	player.movement_locked = waiting or lock_time>0 or _blocked()
	for b: Button in [leave,retry,reset,jump,race,look,resume,lower,higher,dive]:
		b.disabled = _blocked()
	retry.disabled = waiting or _blocked()
	jump.disabled = waiting or _blocked()

func _input(event: InputEvent) -> void:
	if not _session_live and not is_node_ready(): return
	if touches.route(event,_blocked()):
		if is_inside_tree(): get_viewport().set_input_as_handled()
		return
	if Pad.accepts(event):
		var confirm := _flight_prompt and not (inactive or modal or exiting)
		var action := pad.update(event,_blocked() and not confirm)
		if confirm:
			if action in ["jump","interact"]:
				_flight_prompt = false
				get_viewport().set_input_as_handled()
			return
		if action == "jump":
			_held_jump = true
			_press_jump()
		if not pad.jump_held(): _held_jump = false
		if action == "interact":
			if finished: _dive()
			else: _retry()
	if _blocked(): return
	if event is InputEventJoypadButton and event.pressed and event.device==pad.device:
		if event.button_index == JOY_BUTTON_DPAD_LEFT: _select(-1)
		if event.button_index == JOY_BUTTON_DPAD_RIGHT: _select(1)
		if event.button_index == JOY_BUTTON_DPAD_UP: _continue()
		if event.button_index == JOY_BUTTON_Y: _restart()
		if event.button_index == JOY_BUTTON_B:
			_return()
			return
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER: _toggle_view()
		if event.button_index == JOY_BUTTON_RIGHT_SHOULDER: _toggle_race()
		if event.button_index == JOY_BUTTON_RIGHT_STICK: sound.toggle()
	if event is InputEventKey and not event.echo:
		match event.physical_keycode:
			KEY_U:
				if event.pressed: sound.toggle()
			KEY_SPACE:
				_space = event.pressed
				if _space: _press_jump()
			KEY_BRACKETLEFT:
				if event.pressed: _select(-1)
			KEY_BRACKETRIGHT:
				if event.pressed: _select(1)
			KEY_E:
				if event.pressed: _dive()
			KEY_C:
				if event.pressed: _continue()
			KEY_R:
				if event.pressed: _retry()
			KEY_T:
				if event.pressed: _restart()
			KEY_Q:
				if event.pressed: _toggle_view()
			KEY_F:
				if event.pressed: _toggle_race()
			KEY_ESCAPE:
				if event.pressed:
					get_viewport().set_input_as_handled()
					_return()

func _toggle_view() -> void:
	if _blocked() or not player.is_on_floor(): return
	looking_back = not looking_back
	display.ttl = 0
	look.text = "Face course" if looking_back else "Look back"
	_follow(1)

func _toggle_race() -> void:
	if not race.visible or _blocked() or not is_instance_valid(session): return
	if not session.climb_ready(not racing):
		display.flash("Waiting for connection",Course.WHITE,1.0)

func sync_race(state: Dictionary) -> void:
	race_available = true
	var joined: bool = state.joined
	var was_waiting := waiting
	var running: bool = joined and state.ms==0
	race_size = int(state.count)
	if joined and not racing and not running:
		_new_run()
	racing = joined
	waiting = joined and not running
	countdown = ceili(float(state.ms)*.001) if state.ms>0 else int(state.ms)
	if was_waiting!=waiting:
		_clear_input()
		_update_lock()
		display.ttl = 0
		if running:
			started = true
			sound.cue("burner",-13,1.24)
			display.flash("GO!",Course.SUN,.65)
	if state.winner!="" and winner!=state.winner:
		display.flash(str(state.winner)+" reached the jump bay first!",Course.SUN,2.5)
	winner = state.winner
	race.text = "Cancel race" if waiting else ("Join race" if race_size else "Race friends")

func can_boost() -> bool:
	# Leave the coyote and landing-buffer windows for ordinary jumps.
	return boost and last_grounded>.12 and not player.is_on_floor() and player.velocity.y > -6.5 and spring<0 and not finished

func _press_jump() -> void:
	if _blocked() or waiting or lock_time>0: return
	if can_boost():
		boost = false
		boost_pending = true
		boost_pop = .4
		fx.play("spring",player.position,Course.SUN)
		sound.cue("air",-12,1.32)
	else:
		_jump()

func _jump() -> void:
	if not _blocked() and lock_time<=0 and spring < 0:
		player.request_jump()

func _vertical(dt: float,y: float) -> float:
	if boost_pending:
		boost_pending = false
		player.jump_buffer = 0
		return 8.1
	if spring_pending:
		spring_pending = false
		player.jump_buffer = 0
		var power := 18.0 if Course.kind(spring)=="rocket" else 14.4
		var g := Course.gravity(spring)
		var v := power*sqrt(g)
		var goal := Course.at(Course.next(spring))
		var duration := (v+sqrt(v*v-2*Player.GRAVITY*g*(goal.y-player.position.y)))/(Player.GRAVITY*g)+dt
		spring_vector = (goal-player.position)*Vector3(1,0,1)/duration
		return v
	# Player has already applied standard gravity. Keep the takeoff impulse and
	# coyote window intact. A region change takes effect on the next landing.
	if not player.is_on_floor() and y!=Player.JUMP_SPEED:
		return y + Player.GRAVITY*(1.0-Course.pull(surface))*dt
	return y

func _steer(_motion: Vector2, velocity: Vector3) -> Vector3:
	if spring>=0:
		return spring_vector + velocity*(.065 if spring>33 else .15)
	if player.is_on_floor():
		if course.carry.has(surface): return velocity + Vector3.RIGHT*course.carry[surface]
		if Course.kind(surface)=="belt": return velocity+Vector3.RIGHT*Course.drift(surface)*1.35
	elif Course.kind(surface)=="wind":
		return velocity+Vector3.RIGHT*Course.drift(surface)
	return velocity

func _physics_process(delta: float) -> void:
	if _blocked(): return
	_update_avatar()
	sound.climb(surface,player.velocity,delta)
	last_grounded = .0 if player.is_on_floor() else last_grounded+delta
	boost_pop = maxf(0,boost_pop-delta)
	if jump.visible: jump.text = "BOOST" if can_boost() else "JUMP"
	if race_available and not session.admitted:
		race_available = false
		waiting = false
		racing = false
		countdown = -1
		_update_lock()
	if resume.visible != (highest>0 and not racing and surface==0 and player.is_on_floor()): _resume_buttons()
	if rescue>=0: balloon.position.y = 1.56+.075*sin(course.phase*4)
	race.visible = race_available and (waiting or (not racing and surface==0 and player.is_on_floor() and countdown!=0 and not session.rows.is_empty()))
	if looking_back and (player.active or not player.is_on_floor()):
		looking_back = false
		look.text = "Look back"
	if lock_time>0:
		lock_time = maxf(0,lock_time-delta)
		if lock_time==0: _update_lock()
	player.gamepad_motion = pad.walking_motion()
	if not finished and started: elapsed += delta
	if not started and (player.active or player.velocity.y>0):
		started = true
	resting += delta
	if player.is_on_floor():
		var id := course.landing(player.position)
		if id>=0 and (id!=surface or spring>=0):
			_land(id)
		if not finished and (_space or _held_jump or touches.jump_held) and spring<0:
			_jump()
	if finished:
		dive.visible = resting>.45
		dive.text = "Skydive home   X" if pad.device>=0 else ("Skydive home" if stick.visible else "Skydive home   E")
		# A held stick should never send a winner off the far side of the station.
		var dock := Course.at(Course.TOP)
		player.position.x = clampf(player.position.x,dock.x-3.95,dock.x+3.95)
		player.position.z = clampf(player.position.z,dock.z-2.8,dock.z+2.8)
		if fireworks<4 and resting>1.2+fireworks*.95:
			var offset := Vector3(-5 if fireworks%2 else 5,2,-4)
			fx.burst("arrival",dock+offset,[Course.PAD,Course.SUN,Course.WHITE,Color("#58ffda")][fireworks])
			sound.cue("firework",-13.,[.83,1.21,1.05,.74][fireworks])
			fireworks+=1
	if course.hit(player.position):
		_miss(true)
		return
	if player.global_position.y < last_height - 4.6 or player.global_position.z>7 or absf(player.position.x)>16:
		_miss(false)
		return
	var travel := player.get_real_velocity()
	if Vector2(travel.x,travel.z).length_squared()>.05:
		facing = lerp_angle(facing,atan2(-travel.x,-travel.z),minf(1,delta*17))
	avatar.rotation.y = PI+facing
	var clip := "walk" if player.active else "idle"
	if not player.is_on_floor(): clip = "jump" if player.velocity.y>0 else "fall"
	clip = Looks.GROUND_MOTION.prepare(avatar,anim,clip,travel,delta,false)
	if anim.current_animation!=clip and anim.has_animation(clip): anim.play(clip,.075)
	_follow(delta)

func _land(id: int) -> void:
	surface = id
	spring = -1
	course.focus(id)
	var p := course.deck_position(id)
	if Course.kind(id)=="boost": boost = true
	if course.fragile.has(id) and not course.breaking.has(id): course.breaking[id] = course.phase
	var fresh := p.y>last_height+.1
	last_height = p.y
	if id in Course.FLAGS and id>checkpoint and id!=Course.TOP:
		checkpoint = id
		boost = true
		if Course.saved_flag(id):
			_clear_rescue()
			anchor = id
			reward_spent = false
			if _save_flag(id):
				display.flash("Flag %d   •   %s   •   %.2f g"%[Course.leg(id)+1,Course.NAMES[Course.stage(id)],Course.gravity(id)],Course.SUN,1.6)
		else:
			display.flash("Silver %d   •   Next save at %d"%[Course.leg(id)+1,mini(52,Course.leg(anchor)+(5 if Course.leg(anchor)>=31 else 3))],Course.WHITE,1.4)
	if fresh and not finished:
		chain = chain+1 if resting<1.75/sqrt(Course.gravity(id)) else 1
		high_chain = maxi(high_chain,chain)
		furthest = maxi(furthest,roundi(p.y))
		resting = 0
	if fresh: sound.deck(Course.kind(id))
	var pin := course.pins.has(id) and bool(course.pins[id].visible)
	if pin:
		course.pins[id].hide()
		course.taken[id] = true
		pins+=1
		if Stars.award(self,"pin",id,player.position,1):
			display.flash("+1 Star",Course.SUN,.73)
		else:
			display.flash("Star could not be saved",Course.WHITE,1.65)
		boost = true
		# A single balloon per saved stretch. In space it takes four stars.
		if anchor>=27 and id>anchor and not reward_spent:
			var count := 0
			var target := 4 if Course.leg(anchor)>=31 else 2
			var latest := anchor
			for key in range(anchor+1,id+1):
				if course.taken.has(key):
					count+=1
					latest = key
			if count==target:
				reward_spent = true
				rescue = latest
				balloon.show()
				sound.cue("wicker",-12,.84)
				display.flash("Rescue balloon ready!",Course.SUN,1.05)
	if id==Course.TOP and not finished:
		finished = true
		fireworks = 0
		_clear_rescue()
		if not resumed: best = elapsed if best<=0 else minf(best,elapsed)
		fx.play("arrival",p+Vector3.UP*1.2,Course.SUN)
		sound.cue("gear",-13,.59)
		course.airlock.unlocked = true
		if OS.has_feature("web") and _prepared and not boarding:
			var film = JavaScriptBridge.get_interface("WillowbrookTakeoff")
			if film!=null: film.prepare(true)
		display.flash("HALO bay ready!   •   400 km",Course.SUN,1.6)
	elif Course.is_spring(id):
		spring = id
		spring_pending = true
		fx.play("spring",player.position,Course.PAD)
	elif pin:
		fx.play("pin",player.position,Course.SUN)
	elif fresh:
		fx.play("step",player.position,Course.STAGES[Course.stage(id)])

func _clear_rescue() -> void:
	rescue = -1
	balloon.hide()

func _miss(beam: bool) -> void:
	if rescue>=0 and not finished:
		checkpoint = Course.FLAGS[Course.leg(rescue)]
		falls += 1
		_reset_at(rescue)
		fx.play("reset",player.position,Course.SUN)
		sound.cue("burner",-14,1.26)
		display.flash("Balloon catch!",Course.SUN,1.15)
	else:
		_retry()
		if beam: sound.cue("bump",-12.)
		if beam: display.flash("Hit!   •   "+display.flash_text,Course.SUN,1.45)

func _reset_at(id: int) -> void:
	_clear_rescue()
	surface = id
	course.focus(id)
	course.restore()
	last_height = Course.at(id).y
	spring = -1
	spring_pending = false
	chain = 0
	boost = true
	boost_pending = false
	last_grounded = 0
	boost_pop = 0
	resting = 0
	facing = 0
	_clear_input()
	player.position = Course.at(id)+Vector3.UP*.07+Vector3.RIGHT*lane
	looking_back = false
	look.text = "Look back"
	player.velocity = Vector3.ZERO
	lock_time = .15
	_update_lock()
	player.reset_physics_interpolation()
	_follow(1)
	_ghost_timer = 0

func _retry() -> void:
	if _blocked() or waiting: return
	if finished:
		_reset_at(Course.TOP)
		return
	falls += 1
	var lost := maxi(0,surface-anchor) if anchor>=45 else 0
	checkpoint = anchor
	_reset_at(anchor)
	var message := "Back to flag %d"%(Course.leg(anchor)+1)
	if lost>=2: message+="   •   −%d jumps"%lost
	display.flash(message,Course.WHITE,1.35)
	fx.play("reset",player.position,Course.WHITE)

func _restart() -> void:
	if _blocked(): return
	if racing:
		session.climb_ready(false)
	_new_run()
	if highest>0: _save_flag(0)

func _new_run() -> void:
	resumed = false
	selected = highest
	Stars.award(self,"restart",0,player.position,0)
	course.taken.clear()
	started = false
	finished = false
	dive.hide()
	elapsed = 0
	furthest = 0
	falls = 0
	pins = 0
	high_chain = 0
	checkpoint = 0
	anchor = 0
	reward_spent = false
	for item: Node3D in course.pins.values(): item.show()
	_reset_at(0)
	display.flash("New climb",Course.WHITE,.68)

func _follow(delta: float) -> void:
	var p := player.position
	if delta>=1:
		_floor_y = p.y
		_cam_x = p.x
		_cam_z = p.z
	course.sky.position = Vector3(p.x*.75,_floor_y,_cam_z)
	_floor_y = lerpf(_floor_y,p.y,1-exp(-6.2*delta))
	_cam_x = lerpf(_cam_x,p.x,1-exp(-10.0*delta))
	_cam_z = lerpf(_cam_z,p.z,1-exp(-14.0*delta))
	var ahead := Course.at(Course.next(surface))
	var side := clampf((ahead.x-p.x)*.26,-1.25,1.25)
	var depth := 8.0 if camera.fov<70 else 9.5
	if looking_back:
		camera.position = Vector3(_cam_x,_floor_y+7.0,_cam_z-depth)
		camera.look_at(Vector3(_cam_x,_floor_y-.9,_cam_z+4))
		return
	camera.position = Vector3(_cam_x,_floor_y+5.25,_cam_z+depth)
	camera.look_at(Vector3(_cam_x+side,_floor_y+1.0,_cam_z-3.6))

func network_climb_pose() -> Dictionary:
	return {"position":player.global_position,"yaw":facing,"moving":not _blocked() and player.active,"grounded":player.is_on_floor()}

func nearby_climbers(rows: Dictionary) -> Dictionary:
	var now := Time.get_ticks_msec()
	if now < _ghost_timer and _near.size() <= rows.size():
		var same := true
		for id: int in _near:
			if not rows.has(id):
				same=false
				break
			_near[id] = rows[id]
		if same: return _near
	_ghost_timer = now+220
	var candidates := []
	for id: int in rows:
		var distance := player.global_position.distance_to(rows[id].position)
		if distance<32: candidates.append([distance-(2.5 if _near.has(id) else 0),id])
	candidates.sort_custom(func(a,b): return a[0]<b[0])
	_near.clear()
	for i in mini(candidates.size(),3 if lite else 5):
		var id: int = candidates[i][1]
		_near[id]=rows[id]
	return _near

func _dive() -> void:
	if not finished or _blocked() or not dive.visible: return
	exiting = true
	_clear_input()
	_update_lock()
	# Cover the only scene load while still docked. Town keeps this cover
	# through its first render and then reveals the launch platform.
	var film = JavaScriptBridge.get_interface("WillowbrookTakeoff") if OS.has_feature("web") else null
	if film!=null: film.begin(true,true)
	var cover := preload("res://game/balloon_climb/briefing.gd").new()
	hud.add_child(cover)
	var tree := get_tree()
	await tree.process_frame
	await tree.process_frame
	if film!=null: await tree.create_timer(.19,true,false,true).timeout
	if not is_inside_tree(): return
	tree.set_meta("balloon_pins",pins)
	tree.set_meta("balloon_dive",avatar.get_meta("avatar_id"))
	if tree.change_scene_to_file("res://game/town.tscn")!=OK:
		tree.remove_meta("balloon_pins")
		tree.remove_meta("balloon_dive")
		cover.queue_free()
		if film!=null: film.cancel()
		exiting = false
		_update_lock()

func _return() -> void:
	if _blocked(): return
	exiting = true
	_clear_input()
	var tree := get_tree()
	tree.set_meta("balloon_return",true)
	if await TRAVEL.change(tree,"res://game/town.tscn")!=OK:
		tree.remove_meta("balloon_return")
		exiting = false
		_update_lock()

func _exit_tree() -> void:
	if boarding and OS.has_feature("web"):
		var cover = JavaScriptBridge.get_interface("WillowbrookTakeoff")
		if cover!=null: cover.cancel()
	get_viewport().scaling_3d_scale = _scale
	if is_instance_valid(session) and _session_live: session.suspend_zone_for(self)
