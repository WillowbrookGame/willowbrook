extends Node3D
## The descent lives entirely in Town. The same capsule flies, collides,
## lands, and hands straight back to the regular walking controller.
const Art := preload("res://game/balloon_climb/dive_art.gd")
const Instruments := preload("res://game/balloon_climb/dive_hud.gd")
const Fit := preload("res://game/hud_fit.gd")
const Pad := preload("res://game/gamepad_state.gd")
const Touch := preload("res://game/touch_router.gd")
const Stick := preload("res://game/movement_thumbstick.gd")
const Effects := preload("res://game/balloon_climb/effects.gd")
const START := Vector3(0,900,30)
const Stars := preload("res://game/balloon_climb/stars.gd")
static var FIELD := Vector3(Stars.pad.x,.09,Stars.pad.z)
static var GATES := Stars.gate_positions()
static var FORKS := Stars.forks()
const AUTO_OPEN := 74.0
const EARLY_OPEN := 108.0
const FLARE_TIME := 1.85
var town: Node3D
var player: CharacterBody3D
var camera: Camera3D
var art := Art.new()
var wing: Node3D
var hud := CanvasLayer.new()
var board := Instruments.new()
var briefing := preload("res://game/balloon_climb/briefing.gd").new()
var stick := Stick.new()
var brake := Button.new()
var pull := Button.new()
var leap := Button.new()
var touches := Touch.new()
var fx := Effects.new()
var sound := fx.sound
var original_scale := 1.0
var original_far := 0.0
var original_snap := 0.0
var original_env: Environment
var ranges := {}

var warming := true
var _film
var _prompt := false
var _skip := false
var _deadline := 0
var launched := false
var landed := false
var chute := false
var inflation := 0.0
var elapsed := 0.0
var next := 0
var hits := 0
var marks: Array[Color] = []
var gold := 0
var perfect := 0
var chain := 0
var ring_stars := 0
var landing_stars := 0
var climb_stars := 0
var save_failed := false
var result := ""
var braking := false
var flare := FLARE_TIME
var speed := Vector2.ZERO
var down := 0.0
var blocked_edge := false
var _key := false
var _pad := false
var _pad_device := -1
# Sample both sides of the cloud layer and the approach low over the
# landing flags. WebGL compiles some materials only the first time seen.
const VIEWS := [
	Vector3(0,1,12),Vector3(0,3,12),Vector3(-1,6,13),Vector3(-7,14,21),
	Vector3(12,55,31),Vector3(0,125,20),Vector3(-7,204,22),
	Vector3(-9,207,27),Vector3(0,255,29),Vector3(0,277,30)
]
var _family_chat: JavaScriptObject
var _warm_label: Label3D
var _warm_draws := 0
var _warm_time := .0

func setup(host: Node3D) -> void:
	town = host
	if OS.has_feature("web"):
		# While the pilot owns the player, Town cannot open chat. Keep the
		# inactive browser button off the ring guide until walking resumes.
		_family_chat = JavaScriptBridge.get_interface("WillowbrookFamilyChat")
		if _family_chat!=null: _family_chat.setOccluded(true)
		var cover = JavaScriptBridge.get_interface("WillowbrookTakeoff")
		if cover!=null and cover.active() and cover.diving==true:
			_film = cover
			_film.stage("Checking the parachute…",.39)
		get_node("/root/WillowbrookBrowserSession").balloon_save_failed.connect(func(): save_failed = true)
	climb_stars = get_tree().get_meta("balloon_pins",0)
	if get_tree().has_meta("balloon_pins"): get_tree().remove_meta("balloon_pins")
	player = town.player
	camera = town.camera
	original_far = camera.far
	original_scale = get_viewport().scaling_3d_scale
	original_snap = player.floor_snap_length
	original_env = camera.environment
	town._reset_input_context()
	town.get_node("WorldHUD").hide()
	player.set_physics_process(false)
	player.position = START
	player.floor_snap_length = 0
	player.rotation.y = 0
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	town.arena_avatar.show()
	if is_instance_valid(town.outdoor_pets): town.outdoor_pets.hide()
	add_child(fx)
	add_child(art)
	art.build(GATES,FORKS,FIELD,START)
	art.update_view(START,speed,0,0,0)
	wing = Art.canopy(art)
	wing.hide()
	_controls()
	_controller_changed()
	Input.joy_connection_changed.connect(_controller_changed)
	get_viewport().size_changed.connect(_fit)
	_fit()
	# Render the normal walking materials before reducing the drawing distance.
	# Skipping this wide draw moves shader compilation to the instant of touchdown.
	camera.fov = 135
	camera.position = Vector3(0,3,16)
	camera.look_at(FIELD)
	camera.reset_physics_interpolation()
	if DisplayServer.get_name()=="headless": _warm_draws = 3+VIEWS.size()
	else: RenderingServer.frame_post_draw.connect(_warm)

func _limit_details() -> void:
	# Use the actual roofs, roads and green. Limit the distant decorations,
	# text, shop fittings and plants, with no changes to collision or gameplay.
	for node: GeometryInstance3D in town.find_children("*","GeometryInstance3D",true,false):
		if player.is_ancestor_of(node) or is_ancestor_of(node): continue
		var path := str(town.get_path_to(node))
		var d := 20.0
		if node is MeshInstance3D:
			var bounds: AABB = node.global_transform * node.get_aabb()
			if bounds.size.length()>80 or path.contains("/Roads/") or path.contains("/Hills/") or path.contains("/Waterfront/"): continue
			if bounds.size.y>3.2:
				if path.contains("StarterHomes/"): d=16.0
				elif path.contains("/Trees/") or path.contains("MoonwaterMuseum"): d=40.0
				elif (path.contains("ShopsAndLots/") and bounds.size.length()>10) or path.begins_with("MakerBarn/") or path.begins_with("BalloonFestival/"): continue
				else: d = 34.0
		if node.visibility_range_end>0 and node.visibility_range_end<=d: continue
		ranges[node] = node.visibility_range_end
		node.visibility_range_end = d

func _warm() -> void:
	_warm_draws+=1
	if _warm_draws==1:
		# The full-size screen and the scaled flight buffer use different
		# WebGL programs. Draw the pilot, nameplate, HUD and touchdown
		# particles at walking resolution while the briefing is still up.
		# Keep the actual player and all network samples on the launch deck.
		# The pack shares its shader with friends' canopies, which can
		# remain in view for a few snapshots after the local pilot lands.
		art.rig.position = FIELD+Art.PACK
		art.rig.reset_physics_interpolation()
		town.arena_avatar.position = FIELD-START
		town.arena_avatar.reset_physics_interpolation()
		_warm_label = Label3D.new()
		_warm_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_warm_label.text = "Pilot"
		_warm_label.position = FIELD+Vector3.UP*2.12
		add_child(_warm_label)
		town.get_node("WorldHUD").show()
		fx.burst("arrival",FIELD+Vector3.UP*1.25,Art.GOLD)
		camera.fov = 62
		camera.position = Vector3(town.look_shoulder*.70,3.45,15.4)
		camera.rotation = Vector3(-.46,0,0)
		camera.reset_physics_interpolation()
	if _warm_draws==2:
		town.get_node("WorldHUD").hide()
		art.rig.position = START+Art.PACK
		art.rig.reset_physics_interpolation()
		town.arena_avatar.position = Vector3.ZERO
		town.arena_avatar.reset_physics_interpolation()
		_warm_label.queue_free()
		_limit_details()
		_fit()
	if _warm_draws>=2 and _warm_draws<2+VIEWS.size():
		var p: Vector3 = VIEWS[_warm_draws-2]
		_frame_view(p,1.0,1.0 if p.y<AUTO_OPEN else 0.0)
		camera.reset_physics_interpolation()
	if _warm_draws==2+VIEWS.size():
		_camera()
		camera.reset_physics_interpolation()
		if _film!=null: _film.stage("Opening the jump bay…",.9)
	if _warm_draws>=3+VIEWS.size(): RenderingServer.frame_post_draw.disconnect(_warm)

func _controls() -> void:
	hud.layer = 2
	add_child(hud)
	board.flight = self
	hud.add_child(board)
	sound.controls(hud,board,town.get_node("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession"))
	sound.button.hide()
	hud.add_child(briefing)
	hud.add_child(stick)
	stick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	stick.hide()
	for b: Button in [leap,pull,brake]:
		hud.add_child(b)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_stylebox_override("normal",board.skin(true,false))
		b.add_theme_stylebox_override("hover",board.skin(true,true))
		b.add_theme_stylebox_override("pressed",board.skin(true,true))
		for state in ["font_color","font_hover_color","font_pressed_color"]:
			b.add_theme_color_override(state,board.INK)
		b.hide()
	leap.pressed.connect(launch)
	pull.pressed.connect(deploy)
	touches.configure(hud,player,brake,func(): pass,stick)

func _controller_changed(_id := -1, _connected := false) -> void:
	if landed: return
	# Town owns the active controller. Never transfer a held brake to a
	# replacement controller, and update the prompt even on touch devices.
	if _pad_device!=town._gamepad.device: _pad = false
	_pad_device = town._gamepad.device
	leap.text = "LEAP    A" if _pad_device>=0 else ("LEAP" if Fit.touch_available() else "LEAP    Space")
	pull.text = "PULL   X" if _pad_device>=0 else "PULL"

func _fit() -> void:
	if landed: return
	var view := get_viewport().get_visible_rect().size
	var s := Fit.touch_scale(get_viewport())
	var w := get_window().size
	var pixels := 690000 if town.lite_graphics else 860000
	if _warm_draws>=2: get_viewport().scaling_3d_scale = minf(original_scale,maxf(.45,sqrt(float(pixels)/maxf(1,w.x*w.y))))
	board.factor = s
	var panel := maxf(s,minf(view.x/1120,view.y/680))
	stick.fit_hud(view.x,s)
	var corner := Vector2(14,140)*panel
	if corner.y+48*s>view.y+stick.offset_top:
		corner.x = stick.offset_right+8*s
	sound.fit(corner,s,94)
	for b: Button in [leap,pull,brake]: b.add_theme_font_size_override("font_size",roundi(19*s))
	leap.size = Vector2(198,56)*s
	leap.position = Vector2((view.x-leap.size.x)/2,view.y-90*s)
	Fit.right_button(brake,Vector2(114,70),18,s)
	Fit.right_button(pull,Vector2(114,58),99,s)

func reset_controls() -> void:
	# Chrome can suspend the next physics frame immediately on tab blur.
	if town.zone_modal or town._gamepad_blurred: sound.suspend(true)
	touches.reset()
	_key = false
	_pad = false
	brake.set_pressed_no_signal(false)

func handle(event: InputEvent) -> bool:
	if _prompt and Pad.accepts(event) and not (town.zone_modal or town._gamepad_blurred):
		if town._gamepad.update(event,false) in ["jump","interact"]: _skip = true
		return true
	if town.zone_modal or town._gamepad_blurred or warming:
		# X may still be down when Town takes over from the summit. Track its
		# release under the briefing so the first pull below 108 m works.
		if Pad.accepts(event): town._gamepad.update(event,true)
		return false
	if touches.route(event,false): return true
	if event is InputEventJoypadButton and event.device==town._gamepad.device and event.pressed and event.button_index==JOY_BUTTON_RIGHT_STICK:
		sound.toggle()
		return true
	if Pad.accepts(event):
		var action: String = town._gamepad.update(event,false)
		if action=="jump":
			if launched: _pad = true
			else: launch()
		if not town._gamepad.jump_held(): _pad = false
		if action=="interact": deploy()
		return true
	if event is InputEventKey and not event.echo:
		match event.physical_keycode:
			KEY_U:
				if event.pressed:sound.toggle()
				return true
			KEY_SPACE:
				if launched: _key = event.pressed
				elif event.pressed: launch()
				return true
			KEY_E:
				if event.pressed: deploy()
				return true
	return false

func launch() -> void:
	if launched or warming or town.zone_modal: return
	launched = true
	leap.hide()
	stick.visible = Fit.touch_available()
	brake.visible = stick.visible
	town.arena_animation.play("fall",.18)
	fx.burst("spring",START,Art.MINT)
	sound.cue("air",-7,.66)
	sound.cue("click",-12,.65)

func deploy() -> void:
	if not launched or chute or player.position.y>EARLY_OPEN: return
	chute = true
	wing.show()
	pull.hide()
	fx.burst("spring",player.position,Art.RED)
	sound.cue("canopy",-5)
	sound.cue("click",-9,.92)
	board.flash("Canopy open   •   Fly to the green",Art.WHITE,1.35)

func sample() -> Dictionary:
	return {"position":player.position,"yaw":0.0,"grounded":false,"moving":true,"dive":"chute" if chute else "fall"}

func _input_vector() -> Vector2:
	var axis: Vector2 = player.touch_motion + town._gamepad.walking_motion()
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): axis.x-=1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): axis.x+=1
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): axis.y-=1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): axis.y+=1
	return axis.limit_length()

func advance(dt: float) -> void:
	if landed:return
	sound.suspend(town.zone_modal or town._gamepad_blurred)
	sound.button.disabled = sound.suspended
	if sound.suspended:return
	if warming:
		if _warm_draws<3+VIEWS.size(): return
		if _warm_time==0 and _film!=null: _film.launch()
		_warm_time+=dt
		if _warm_time<.08: return
		if _film!=null:
			if not _prompt:
				_prompt = _film.ready()
				# Allow a slow decoder a moment to present its first frame.
				if not _prompt and _warm_time<.52: return
				_deadline = Time.get_ticks_msec()+11000
			if _prompt and not _skip and Time.get_ticks_msec()<_deadline and _film.waiting(town._gamepad.device>=0):
				return
			_prompt = false
			_film.finish()
			_film = null
		warming = false
		briefing.queue_free()
		leap.show()
		sound.button.show()
		_camera()
		camera.reset_physics_interpolation()
	if not launched:
		sound.standby(dt)
		town.arena_animation.advance(dt)
		return
	elapsed += dt
	var p := player.position
	if p.y<=AUTO_OPEN: deploy()
	pull.visible = stick.visible and not chute and p.y<=EARLY_OPEN
	var hold: bool = _key or (_pad and town._gamepad.jump_held()) or touches.jump_held or brake.button_pressed
	braking = hold and (not chute or flare>0)
	if chute:
		inflation = minf(1,inflation+dt*1.65)
		flare = maxf(0,flare-dt) if braking else minf(FLARE_TIME,flare+dt*.45) if not hold else flare
	brake.text = "FLARE" if chute else "BRAKE"
	# Steering stays live during deployment. Bleed off vertical speed first,
	# then swing into the canopy over the next half second.
	var sink := (1.65 if braking else 5.1) if chute else (18.0 if braking else 30.0)
	down = move_toward(down,sink,dt*(57 if chute else 22))
	var rate := (4.4 if braking else 8.8) if chute else (8.5 if braking else 12.7)
	var want := _input_vector()*rate
	speed = speed.lerp(want,1-exp(-dt*(10 if braking else (5.6 if chute else 7.5))))
	var future := Vector2(p.x,p.z)+speed*dt
	var limit := future.clamp(Vector2(-36,5.8),Vector2(36,43))
	blocked_edge = not future.is_equal_approx(limit)
	if blocked_edge: speed = (limit-Vector2(p.x,p.z))/dt
	sound.dive(down,speed.length(),inflation,chute and braking,dt)
	player.velocity = Vector3(speed.x,-down,speed.y)
	player.move_and_slide()
	if next<GATES.size() and player.position.y<=GATES[next].y:
		# Intersect the swept segment with the gate, independent of frame rate.
		var t := inverse_lerp(p.y,player.position.y,GATES[next].y)
		_cross(p.lerp(player.position,t))
	if player.is_on_floor():
		_land()
		return
	_present(dt)
	_camera()

func _cross(p: Vector3) -> void:
	var g: Vector4 = GATES[next]
	var offset := Vector2(p.x-g.x,p.z-g.z)
	var sun := FORKS.has(next) and (offset-Vector2(FORKS.get(next,0),0)).length()<=float(Stars.RULES.data.goldRadius)
	var clean := (offset-Vector2(FORKS.get(next,0),0)).length()<=1.0 if sun else offset.length()<=g.w*.39
	next+=1
	if not sun and offset.length()>g.w:
		marks.append(Art.RED)
		chain = 0
		board.flash("Missed   •   Next ring!",Art.WHITE,.55)
		return
	marks.append(Art.GOLD if sun else Art.MINT)
	hits+=1
	chain+=1
	if sun: gold+=1
	if clean: perfect+=1
	var earned := Stars.ring(next-1,sun)
	ring_stars+=earned
	if not Stars.award(self,"ring",next-1,p,earned): save_failed = true
	var text := "Sun ring" if sun else ("Perfect" if clean else "Through")
	board.flash("%s   +%d Stars"%[text,earned],Art.GOLD if sun or clean else Art.MINT,.72)
	fx.burst("pin",player.position+Vector3.UP*.7,Art.GOLD if sun else Art.MINT)
	sound.ring(sun,clean,chain)

func _present(dt: float) -> void:
	art.update_view(player.position,speed,next,elapsed,inflation)
	var a: Node3D = town.arena_avatar
	var lean := smoothstep(0,.65,elapsed)*(1-inflation)
	var pitch := -lean*(1.17-speed.y*.016)
	a.basis = (Basis(Vector3.FORWARD,speed.x*.023)*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.UP,PI)).scaled(Vector3.ONE*2.5)
	a.position = Vector3(0,.67*lean,.65*lean)
	var frame := Basis(Vector3.FORWARD,speed.x*.023)*Basis(Vector3.RIGHT,pitch)
	art.rig.basis = frame.scaled(Vector3.ONE*Art.PACK_SCALE)
	art.rig.position = player.position+a.position+frame*Art.PACK
	town.arena_animation.advance(dt)
	if chute:
		# Open around the two pack clips. Bank with the pilot, pivoting the
		# canopy in pitch about the line between them instead of the feet.
		var opening := .05+.95*smoothstep(0,1,inflation)
		wing.basis = (Basis(Vector3.FORWARD,speed.x*.023)*Basis(Vector3.RIGHT,.05+speed.y*.01)).scaled(Vector3.ONE*opening)
		wing.position = player.position+a.position+frame*Art.CLIPS-wing.basis*Art.CLIPS

func _camera() -> void:
	_frame_view(player.position,smoothstep(0,1.8,elapsed),smoothstep(0,1,inflation))

func _frame_view(p: Vector3, travel: float, wing_view: float) -> void:
	# Keep Town's environment bound. The planet and nebula ignore fog.
	# Expand the frustum under the cloud cover before revealing the valley.
	camera.far = 333 if p.y>395 else lerpf(196,280,smoothstep(0,24,231-p.y))
	camera.fov = 66+travel*8-wing_view*9
	var arm := Vector3(0,2.26,7.01).lerp(Vector3(0,8.4,1.85),travel)
	var aim := Vector3(0,.97,-5.5).lerp(Vector3(0,.36,-.43),travel)
	arm = arm.lerp(Vector3(0,9.6,8.6),wing_view)
	aim = aim.lerp(Vector3(0,1,-1),wing_view)
	var close := 1-smoothstep(0,8,p.y)
	if close>0:
		camera.fov = lerpf(camera.fov,62,close)
		var walk := Basis(Vector3.RIGHT,-.46)
		var walking_arm := Vector3.UP*1.48+walk*Vector3(town.look_shoulder*.70,.30,3.85)
		arm = arm.lerp(walking_arm,close)
		aim = aim.lerp(walking_arm-walk.z*3.85,close)
		var hit: float = town._camera_clear_distance(p+Vector3.UP*1.45,arm-Vector3.UP*1.45) if not warming else 20.0
		arm = Vector3.UP*1.45+(arm-Vector3.UP*1.45).limit_length(maxf(.4,hit))
	camera.position = p+arm
	camera.look_at(p+aim)

func _land() -> void:
	landed = true
	var miss := Vector2(player.position.x-FIELD.x,player.position.z-FIELD.z).length()
	var soft := down<2.35 and speed.length()<3.2
	landing_stars = Stars.landing(miss)
	if landing_stars>0 and not Stars.award(self,"land",0,player.position,landing_stars): save_failed = true
	var quality := "Bullseye!" if miss<=Stars.pad.bullseye else ("On target!" if landing_stars>0 else "Welcome home!")
	result = "%s   %.1f m   •   %s+%d Stars"%[quality,miss,"Soft landing   •   " if soft else "",landing_stars]
	fx.burst("arrival",player.position+Vector3.UP*1.25,Art.GOLD)
	sound.touchdown(soft,miss<=Stars.pad.bullseye)
	art.hide()
	hud.hide()
	reset_controls()
	player.velocity = Vector3.ZERO
	player.floor_snap_length = original_snap
	town.arena_avatar.rotation = Vector3(0,PI,0)
	town.arena_avatar.position = Vector3.ZERO
	town.arena_animation.play("idle",.12)
	if is_instance_valid(town.outdoor_pets): town.outdoor_pets.show()
	camera.fov = 62
	camera.far = original_far
	camera.environment = original_env
	for node in ranges:
		if is_instance_valid(node): node.visibility_range_end = ranges[node]
	ranges.clear()
	town.skydive = null
	town._reset_input_context()
	town.look_pitch = -.46
	town.restore_walking_camera(0)
	player.set_physics_process(true)
	_restore_chat()
	town.get_node("WorldHUD").show()
	get_viewport().scaling_3d_scale = original_scale
	for b: Control in [stick,leap,pull,brake]: b.hide()
	hud.show()
	board.queue_redraw()
	var fade := create_tween()
	fade.tween_interval(5.2)
	fade.tween_property(board,"modulate:a",0.0,.6)
	fade.tween_callback(queue_free)

func _restore_chat() -> void:
	if _family_chat!=null:
		_family_chat.setOccluded(false)
		_family_chat = null

func _exit_tree() -> void:
	_restore_chat()
	if _film!=null: _film.cancel()
	if not landed: get_viewport().scaling_3d_scale = original_scale
