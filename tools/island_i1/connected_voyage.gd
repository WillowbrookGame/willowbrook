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
var chart_field
var ocean_crossing := false
# Immutable assets only, released when leaving the platform.
var _swim_files := {}
var _deck_files
var _prefetched:=false
var entry_requested := false
var crossing_time := 0.
var wash_audio: AudioStreamPlayer
var waiting_water := 0
var overhead: CharterView
var traffic_enabled := true
var charter_effects := true
var animated_swimmer := true
var watching_swimmer := false
var below: SwimmerView
var shallows: RefCounted
var splash_request := {}
var slip_retry := 0
var boarding_own := false
var own_hull := false
var dive_info := {}
var dive_departed := false
var pickup_order := {}
var exit_op := ""
var entry_choice := 0
const ENTRIES := ["Ladder","Step in","Jump"]

var from_foot := Vector3.ZERO
var landing := Vector3.ZERO
var swimmer := Vector3.ZERO
var paddle_yaw := 0.
var shore_input:=Vector3.ZERO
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

var reef_water := false

func water_material(clear_patch:=false) -> ShaderMaterial:
	if reef_water: return preload("res://connected_shallows.gd").surface(chart.reef,clear_patch)
	return super.water_material(clear_patch)

func _ready() -> void:
	reef_water = account and account.open_ocean and preload("res://connected_shallows.gd").enabled()
	super._ready()
	if account and account.open_ocean:
		chart_field=load("res://ocean_field.gd").new()
		chart_field.setup(_swim_files)
		chart_field.ladders(self)
	if OS.has_feature("web"):
		var traffic=JavaScriptBridge.eval("new URLSearchParams(location.search).get('reef-traffic')",true)
		traffic_enabled = traffic!="0"
		charter_effects = traffic_enabled and JavaScriptBridge.eval("new URLSearchParams(location.search).get('charter-effects')!=='0'",true)
		ocean_crossing = JavaScriptBridge.eval("new URLSearchParams(location.search).get('ocean-crossing')==='1'",true)
		animated_swimmer = traffic!="flat"
		if JavaScriptBridge.eval("new URLSearchParams(location.search).get('clear-water')==='1'",true):
			shallows = preload("res://connected_shallows.gd").new()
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
	if reef_water: ocean.material_override.set_shader_parameter("night",_sea_weights.x)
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
	if shallows:
		shallows.update(self,dt)
	_update_swimmer(dt)
	if deck_mode in ["descend","climb"]: _cross_step(dt)
	var mode := ""
	if _on_key() and not failure and stops[state.port].safe and deck_mode in ["","swim"]:
		mode = "swim" if _swimming() else "walk"
	if mode!=_controls_mode:
		_reset_sticks()
		_controls_mode = mode
		move_stick.visible = mode!=""
		look_stick.visible = mode!=""
	if not splash_request.is_empty() and Time.get_ticks_msec()>=waiting_water:
		waiting_water=Time.get_ticks_msec()+1800
		_send(splash_request)
	if not splash_request.is_empty() and not failure: return
	if state.get("ocean",false) and state.aboard and stops.reef.safe and not failure and _wearing():
		if state.get("jump",0) and not dive_prep: prepare_dive(false)
		if dive_prep: dive_prep.advance(self,_avatar(state.player))
		return
	if not state.has("deck") or not state.deck.introduced or failure:
		if deck_locker or dive_prep or _deck_files: drop_locker()
		return
	if _swimming() and state.get("ocean",false) and account.wearing_dive_gear and state.get("rescue",{}).get("phase","idle")=="idle":
		if not dive_prep: prepare_dive(false)
		if dive_prep and dive_prep.ready and splash_request.is_empty() and dive_prep.check_entry():
			_start_wash()
			splash_request={"op":"submerge"}
			waiting_water=Time.get_ticks_msec()+1800
			_send(splash_request)
	if dive_prep:
		if not stops.reef.safe or state.aboard:
			cancel_dive()
		elif not locker:
			dive_prep.advance(self,_avatar(state.player))
			if gear_up and (dive_prep.failed or gear_up.advance(self)):
				_end_gear_up()
			if entry_requested and (not _at_ladder() or dive_prep.failed): entry_requested=false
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
	if not _on_platform() and (animate or not state.get("jump",0) or not stops.reef.safe): return
	cancel_dive()
	_prefetched=true
	dive_prep=_deck_files if _deck_files and not _deck_files.failed else load("res://game/scuba/reef_preparation.gd").new()
	_deck_files=null
	dive_prep.reuse_template=ocean_crossing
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
	splash_request.clear()
	if wash_audio:
		wash_audio.queue_free()
		wash_audio=null
	_end_gear_up()
	if dive_prep: dive_prep.close()
	dive_prep=null
	entry_requested=false
	waiting_water=0

func _wearing() -> bool:
	for row in state.riders:
		if row.id==state.player:
			return row.has("suit") and row.suit==account.dive_style.look and not row.has("rest")
	return false

func _at_ladder() -> bool:
	return ((local_pos-at(stops.reef.d.deck.ladder))*XZ).length()<2.2

func request_dive() -> bool:
	if not _on_platform() or deck_mode!="" or not _at_ladder() or not _wearing():
		entry_requested=false
		return false
	if not dive_prep: prepare_dive(false)
	if dive_prep.failed: return false
	entry_requested=true
	if not dive_prep.ready: return false
	entry_requested=false
	if not dive_prep.check_entry(): return false
	deck_mode="descend"
	touched.clear()
	crossing_time=0.
	from_foot=local_pos
	_start_wash()
	_reset_sticks()
	return true

func _start_wash() -> void:
	if not wash_audio:
		wash_audio=AudioStreamPlayer.new()
		wash_audio.playback_type=dive_prep.reef._waves.playback_type
		controller.get_parent().overlay.add_child(wash_audio)
	wash_audio.stream=dive_prep.reef._waves.stream
	wash_audio.volume_db=-19
	wash_audio.play()

func mount_reef(view: SubViewport) -> SubViewportContainer:
	# Mount once. Reparenting a live Reef would run its exit handlers.
	var screen := SubViewportContainer.new()
	screen.size_flags_horizontal=Control.SIZE_FILL
	screen.size_flags_vertical=Control.SIZE_FILL
	screen.hide()
	# Prepare controls for the same physical rectangle as the deck, even
	# while drawing small shader previews. Avoid binding at 2 x 2.
	view.size_2d_override=get_viewport().size
	get_viewport().get_parent().get_parent().add_child(screen)
	screen.add_child(view)
	return screen

func align_reef(reef) -> void:
	if chart_field:
		var field=load("res://ocean_field.gd").new()
		field.setup(_swim_files)
		field.start(reef.art,reef.art._sand,false)
		field.scenery(self,reef.art)
		reef.art.shelf=field
		load("res://game/scuba/ocean_shelf.gd").new().mount(reef.art,_swim_files,field)
	elif ocean_crossing:
		reef.art.shelf=load("res://game/scuba/ocean_shelf.gd").new()
		reef.art.shelf.mount(reef.art,_swim_files)
	# The chart pins the platform rim to the old launch origin. The old
	# boat's ladder was offset from it. Use the real deck meshes in both views.
	var launch: Node3D=reef.get_node("ReefArt/ReefLayout/Activities/ReturnBoat")
	launch.rotation=Vector3.ZERO
	launch.get_node("Afloat").hide()
	for shape in launch.get_node("Solid").get_children(): shape.disabled=true
	var ladder: Marker3D=launch.get_node("Ladder")
	ladder.position=Vector3.ZERO
	ladder.rotation.y=deg_to_rad(chart.reef[2])
	reef.art._sea.set_shader_parameter("platform",true)
	reef.art._sea.set_shader_parameter("open_sea",reef_water)
	var dock:=Node3D.new()
	ladder.add_child(dock)
	dock.position=Vector3(0,.16,-29)
	var root: Node3D=stops.reef.root
	for mesh in root.find_children("*","MultiMeshInstance3D",true,false):
		var copy:=MultiMeshInstance3D.new()
		copy.multimesh=mesh.multimesh
		copy.material_override=mesh.material_override
		copy.transform=root.global_transform.affine_inverse()*mesh.global_transform
		dock.add_child(copy)
	var floor_body:=StaticBody3D.new()
	var collision:=CollisionShape3D.new()
	var disk:=CylinderShape3D.new()
	disk.radius=7.92
	disk.height=.62
	collision.shape=disk
	floor_body.position=Vector3(0,.05,21)
	floor_body.add_child(collision)
	dock.add_child(floor_body)
	reef.diver.position=ladder.to_global(Vector3(0,-1.72,1.14))

# Send intent only. The host chooses the actual splash position, including
# any movement between showing the button and accepting the request.
func _enter_water(op: String,side: int) -> void:
	if not splash_request.is_empty() or deck_mode!="" or not side or not stops.reef.safe: return
	var afloat := not _wearing()
	if not afloat:
		if not dive_prep: prepare_dive(false)
		afloat = not dive_prep or not dive_prep.ready or not dive_prep.check_entry()
		if not afloat: _start_wash()
	splash_request={"op":op,"side":side,"float":afloat}
	waiting_water=Time.get_ticks_msec()+1800
	_send(splash_request)

func pickup_exit(order: Dictionary) -> void:
	if deck_mode!="diving" or waiting_water: return
	pickup_order=order
	pickup_order.op="surface"
	dive_prep.reef._changing=true
	climb(false)

func _water_request(op: String) -> void:
	waiting_water=Time.get_ticks_msec()+1800
	_send(pickup_order.duplicate() if pickup_order else {"op":op,"reboard":boarding_own and op=="surface"})

func water_reply(status: String,packet: Dictionary) -> void:
	if status=="blocked" and not splash_request.is_empty():
		slip_retry=Time.get_ticks_msec()+550
		splash_request.clear()
		if wash_audio: wash_audio.stop()
		waiting_water=0
		return
	if status=="wet" and (deck_mode=="descend" or not splash_request.is_empty()):
		splash_request.clear()
		_reset_sticks()
		touched.clear()
		waiting_water=0
		var link=controller.get_parent()
		var reef=dive_prep.reef
		link.underwater=true
		deck_mode="diving"
		controller.reset()
		account.park_deck_binding()
		get_viewport().gui_disable_input=true
		get_viewport().render_target_update_mode=SubViewport.UPDATE_DISABLED
		get_viewport().get_parent().hide()
		process_mode=PROCESS_MODE_DISABLED
		dive_prep.screen.size=get_viewport().size
		dive_prep.screen.stretch=true
		dive_prep.screen.show()
		dive_prep.view.size_2d_override=Vector2i.ZERO
		dive_prep.view.gui_disable_input=false
		dive_prep.view.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
		dive_prep.view.process_mode=PROCESS_MODE_INHERIT
		reef.diver.position=reef.boarding.ladder.to_global(_entry_point())
		reef.avatar.rotation.y=reef.boarding.ladder.rotation.y
		reef.preparing=false
		var point: Dictionary=packet.get("entry",{})
		if point:
			reef.diver.position=Vector3(point.x,-.42,point.z)
			reef.avatar.rotation.y=point.yaw+deg_to_rad(chart.reef[2])
		reef._activate()
		if point:
			reef._yaw=reef.avatar.rotation.y+PI
			reef.diver.velocity=Vector3.BACK.rotated(Vector3.UP,reef.avatar.rotation.y)*clampf(point.speed,-3.,3.)
			reef._update_camera(0.)
		account._send_pose()
		if traffic_enabled or point or state.get("ocean",false):
			_send({"op":"watchCharter","enabled":true})
		_splash()
		reef._bubbles.volume_db=-30
		var fade: Tween=reef.create_tween()
		fade.tween_property(wash_audio,"volume_db",-45.,.55)
		fade.chain().tween_callback(wash_audio.stop)
		fade=reef.create_tween()
		fade.tween_property(reef._bubbles,"volume_db",-12.,.55)
	elif status=="blocked" and deck_mode=="descend":
		waiting_water=0
		deck_mode=""
		cancel_dive()
	elif status=="dry" and deck_mode=="diving":
		land(false)
		if packet.get("aboard",false) or packet.get("pickup",false): deck_mode=""
	elif status=="tooFar" and deck_mode=="diving":
		waiting_water=0
		pickup_order={}
		dive_prep.reef.boarding._last_help=0
		dive_prep.reef._changing=false
		dive_prep.reef.hud.show()
		dive_prep.reef.sonar.enabled=true

func _entry_point() -> Vector3:
	match entry_choice:
		1: return Vector3(-1.59,-1.86,1.12)
		2: return Vector3(1.55,-2.45,3.15)
	return Vector3(0,-1.72,1.14)

func _splash() -> void:
	var splash: Control=load("res://game/scuba/platform_splash.gd").new()
	controller.get_parent().overlay.add_child(splash)
	splash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func near_charter() -> bool:
	if not own_hull or not overhead or not overhead.visible or Time.get_ticks_msec()-overhead.last_ms>650: return false
	var pos: Vector3=dive_prep.reef.diver.position
	return pos.y>=-1.5 and ((pos-overhead.position)*XZ).length()<5.

func climb(stuck: bool,aboard := false) -> void:
	if deck_mode!="diving" or waiting_water: return
	boarding_own=aboard and not stuck
	exit_op="recoverDiver" if stuck else "surface"
	account._send_pose()
	_water_request(exit_op)

func swim_tick() -> void:
	if waiting_water and Time.get_ticks_msec()>=waiting_water: _water_request(exit_op)

func receive_charter(tick: int, hull: Variant) -> void:
	if deck_mode!="diving" or not dive_prep: return
	own_hull=hull!=null and hull.get("own",false)
	if hull==null:
		if overhead: overhead.clear()
		return
	if not overhead:
		overhead=CharterView.new()
		dive_prep.reef.add_child(overhead)
		overhead.setup(boat)
	overhead.effects_enabled=charter_effects
	overhead.push(tick,hull)

func land(disconnected: bool) -> void:
	# The view belongs to the retiring Reef, never the saved deck.
	if overhead: overhead.clear()
	overhead=null
	dive_info={}
	dive_departed=false
	pickup_order={}
	waiting_water=0
	var reef=dive_prep.reef
	if reef.theft.recovered_gear: get_tree().set_meta("scuba_shop_return","gear")
	reef._reset_input()
	reef._bubbles.stop()
	reef._waves.stop()
	# Return the same display nodes before the underwater viewport retires.
	if shore_view and shore_view.get_parent()!=self:
		shore_view.reparent(self,false)
		shore_view.visible=shore_view.finished and island.visible
		offshore.visible=not shore_view.finished
	reef._presence=null
	dive_prep.view.process_mode=PROCESS_MODE_DISABLED
	dive_prep.screen.hide()
	account.resume_deck_binding()
	cancel_dive()
	controller.get_parent().underwater=false
	controller.reset()
	get_viewport().gui_disable_input=false
	get_viewport().get_parent().show()
	get_viewport().render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
	process_mode=PROCESS_MODE_INHERIT
	deck_mode="" if disconnected else "climb"
	if not disconnected and not controller.get_parent().beach_step: _splash()
	crossing_time=0.
	landing=Vector3(.64 if int(state.player)%2 else -.64,.36,27.)
	local_pos=landing
	heading=PI
	_view_yaw=PI
	_view_pitch=-.26

func _cross_step(dt: float) -> void:
	var down:=deck_mode=="descend"
	crossing_time+=minf(dt,.08)
	var t:=minf(crossing_time/1.25,1.)
	var u:=t if down else 1.-t
	var way:=entry_choice if down else 0
	var edge:=Vector3(0,.36,29.38)
	if way==1: edge=Vector3(-1.59,.36,28.95)
	if way==2: edge=Vector3(1.55,.65,29.84)
	var start:=from_foot if down else landing
	var foot:=start.lerp(edge,smoothstep(0.,.55,u))
	var fall:=clampf((u-.55)/.45,0.,1.)
	if way==0:
		foot.y-=1.8*smoothstep(.48,1.,u)
		foot.z+=.52*fall
	else:
		foot.z+=(2.31 if way==2 else 1.17)*fall
		foot.y+=(2.7 if way==2 else .25)*fall-(4.8 if way==2 else 2.1)*fall*fall
	var actor: Node3D=figures.get(state.player)
	if actor:
		actor.position=stops.reef.root.position+foot
		actor.rotation.y=(PI*smoothstep(.23,.55,u) if way==0 else 0.) if down else PI
		# A companion waits on dry timbers throughout the crossing.
		var pet:=actor.get_child(1) as Node3D
		pet.global_position=stops.reef.root.position+start+Vector3(-.86,0,-.4)
		if t>=1.: pet.position=Vector3(.66,0,-.4)
	var eye: Vector3=stops.reef.root.position+Vector3(3.8+edge.x,1.65,31.8)
	var focus: Vector3=stops.reef.root.position+foot+Vector3.UP*.86
	var shot:=Transform3D(Basis.IDENTITY,eye).looking_at(focus)
	camera.global_transform=camera.global_transform.interpolate_with(shot,smoothstep(0.,.38,u))
	if t<1.: return
	if down:
		if Time.get_ticks_msec()>=waiting_water: _water_request("descend")
	else: deck_mode=""

func get_dive_template() -> PackedScene:
	return _swim_files.get("scene")

func keep_dive_template(scene: PackedScene) -> void:
	_swim_files.scene=scene

func drop_locker() -> void:
	cancel_dive()
	_swim_files.clear()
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
	if state.get("ocean",false): ocean_crossing=true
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
					if state.get("ocean",false):
						splash_request.clear()
						waiting_water=0
						_view_yaw=paddle_yaw
						touched.clear()
						_reset_sticks()
						if not row.rest.get("ride",false): _splash()
				elif row.rest.kind=="swim" and state.get("ocean",false):
					var actual := Vector3(row.rest.x,0,row.rest.z)
					if row.rest.get("ride",false) or swimmer.distance_to(actual)>1.6: swimmer=actual
				deck_mode = row.rest.kind
			elif deck_mode in ["swim","sit"]:
				if _swimming() and state.get("ocean",false): local_pos=Vector3(row.foot.x,.36,row.foot.z)
				deck_mode = ""
			break
	if state.port!="home" or state.aboard or _flying():
		left_terminal = true
	elif left_terminal and not exiting:
		exit_terminal()

func _update_swimmer(dt: float) -> void:
	var watching: bool = traffic_enabled and not state.is_empty() and not failure and (state.aboard or deck_mode=="window")
	if watching!=watching_swimmer:
		watching_swimmer=watching
		_send({"op":"watchSwimmer","enabled":watching,"animated":animated_swimmer})
	if not watching or not state.has("swimmer"):
		if below: below.clear()
		return
	if not below:
		below=SwimmerView.new()
		add_child(below)
		below.setup()
	var focus: Vector3=boat.position if state.aboard else stops.reef.root.position+Vector3(.9,0,21)
	below.water_view = shallows
	below.follow(state.swimmer,state.tick,dt,camera.global_position,focus,SEA,_sea_weights.x if _sky_light else 0.)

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
	if staging or not splash_request.is_empty(): return
	if event.is_pressed() and not event.is_echo() and event.keycode==KEY_J and buttons.has("jump"):
		_action("jump")
		return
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
	if staging or locker or not splash_request.is_empty(): return
	if key=="jump" and state.get("ladder",false):
		_send({"op":"ladder"})
		return
	if key=="jump":
		_enter_water("jump",int(state.get("jump",0)))
		return
	if key=="cancelDive":
		cancel_dive()
		return
	if key=="checkDive":
		if dive_prep and dive_prep.failed: prepare_dive(false)
		elif _at_ladder() and _wearing():
			entry_choice=(entry_choice+1)%ENTRIES.size()
		elif _station()=="Dive locker" and _wearing():
			cancel_dive()
			_send({"op":"change"})
		else: request_dive()
		return
	if key=="use" and state.has("deck"):
		touched.clear()
		if _swimming() and state.get("boardNear",false): _send({"op":"reboard"})
		elif gear_up: _end_gear_up()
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
		if deck_mode in ["descend","climb"]:
			if deck_mode=="descend" and not waiting_water: _button("use","E    Stay on deck",483,605,314,67)
			return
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
	if state.get("ladder",false) and not failure and not in_activity:
		_button("jump","J    Swim",836,390,248,74,MINT)
	if state.get("jump",0) and not failure and stops.reef.safe and splash_request.is_empty():
		var title := "Jump in"
		if _wearing() and (not dive_prep or not dive_prep.ready): title="Jump in • surface"
		_button("jump","J    "+title,836,509,248,80,MINT)
	if state.has("deck") and not failure and stops.reef.safe:
		if dive_prep and not _swimming():
			var message := "Preparing Reef…"
			if dive_prep.failed: message="Reef unavailable"
			elif dive_prep.ready: message="Dive at the ladder"
			elif entry_requested: message="Waiting for Reef…"
			_card(Rect2(434,20,412,65),INK)
			_text(434,60,message,21,MINT,412)
			if dive_prep.failed:
				_button("checkDive","R    Retry",434,94,200,58,MINT)
			_button("cancelDive","Cancel dive",646,94,200,58)
		var label := _station()
		if label=="Dive locker" and _wearing() and (not dive_prep or not dive_prep.failed):
			_button("checkDive","R    Change clothes",459,499,362,72)
		if label=="Dive" and (not dive_prep or not dive_prep.failed):
			_button("checkDive","R    Entry   •   "+ENTRIES[entry_choice],459,499,362,72)
		if label: _button("use","E    "+label,459,598,362,76,MINT)
	if not state.is_empty() and not failure and state.port=="home" and not state.aboard and not _flying():
		_button("exit","Walk away",835,24,192,62)

func on_rescue() -> bool:
	return state.get("rescue",{}).get("phase","")=="riding"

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
	if deck_mode=="swim":
		if state.get("boardNear",false): return "Board charter"
		if on_rescue(): return ""
		if state.get("ocean",false) and swimmer.distance_to(Vector3(0,0,29))>2.65: return ""
		return "Climb ladder"
	if _at_ladder(): return "Dive" if _wearing() else "Surface swim"
	if ((local_pos-at(deck.locker))*XZ).length()<2.45: return "Dive locker"
	if _seat()>=0: return "Sit in the shade"
	if absf(local_pos.x-.9)<2.22 and absf(local_pos.z-21)<2.45: return "Look through glass"
	return ""

func _visit(label: String) -> void:
	match label:
		"Dive": request_dive()
		"Look through glass": deck_mode = "window"
		"Sit in the shade": _send({"op":"sit","seat":_seat()})
		"Surface swim": _send({"op":"swim"})
		"Dive locker":
			if not state.deck.introduced:
				deck_mode = "locked"
				return
			_open_locker()

func close_modal() -> void:
	if not splash_request.is_empty() or deck_mode=="climb" or (deck_mode=="descend" and waiting_water): return
	if deck_mode=="descend" and wash_audio: wash_audio.stop()
	if deck_mode=="descend" and figures.has(state.player):
		figures[state.player].get_child(1).position=Vector3(.66,0,-.4)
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
	if on_rescue(): return
	if deck_mode in ["climb","diving"] or not splash_request.is_empty(): return
	if deck_mode=="swim":
		if state.tick-walking_tick>=3:
			walking_tick = state.tick
			_send({"op":"paddle","x":swimmer.x,"z":swimmer.z,"yaw":wrapf(paddle_yaw,-PI,PI)})
	elif deck_mode!="sit": super._controls()

func _visitor_pose(row: Dictionary) -> Variant:
	if row.port!="reef" or not row.has("rest") or not stops.reef.safe: return super._visitor_pose(row)
	var p: Vector3
	var angle := PI*.5
	if row.rest.get("ride",false):
		p=Vector3(row.rest.x,.27,row.rest.z)
		angle=row.rest.yaw
	elif row.rest.kind=="sit":
		# The land sit clip drops the hip almost to the rig origin.
		p = at(stops.reef.d.deck.benches[int(row.rest.seat)],.92)+Vector3.RIGHT*.18
	else:
		p = swimmer if row.id==state.player else Vector3(row.rest.x,0,row.rest.z)
		angle = paddle_yaw if row.id==state.player else row.rest.yaw
		# The crawl rotates the torso forward, lowering the head by .46 m.
		# Follow the clip blend, including for spectators.
		var stroke := _visitor_moving(row)
		var level := -.57 if stroke else -1.03
		var bed:float=chart_field.wade_floor(stops.reef.root.position+p) if chart_field else -100.
		var wade:=bed> -1.13
		if wade: level=bed-.16
		if figures.has(row.id):
			var actor: Node3D = figures[row.id]
			level = move_toward(actor.get_meta("waterline",level),level,get_process_delta_time()*2.6)
			actor.set_meta("waterline",level)
			actor.set_meta("wading",wade)
		p.y = level if wade else level+.04*sin(state.tick*.06)
	return Transform3D(Basis(Vector3.UP,angle),stops.reef.root.position+p)

# Walk and paddle relative to the view. The dock opens toward +Z,
# so screen-right points toward -X before the first camera turn.
func _advance_visitor(dt: float) -> bool:
	shore_input=Vector3.ZERO
	_local_stride = 0.
	if deck_mode in ["descend","climb"]: return true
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
		shore_input=dir
		if on_rescue(): return false
		var previous := swimmer
		swimmer += dir*dt*2.6
		if chart_field:
			var origin:Vector3=stops.reef.root.position
			swimmer=chart_field.move(previous+origin,swimmer+origin)-origin
		elif state.get("ocean",false):
			swimmer.x=clampf(swimmer.x,-16.,84.)
			swimmer.z=clampf(swimmer.z,4.,50.)
			var center:=Vector3(0,0,21)
			if swimmer.distance_to(center)<8.26: swimmer=center+(swimmer-center).normalized()*8.26
			if absf(swimmer.x)<2.73 and swimmer.z<21: swimmer.x=2.73*signf(previous.x)
		else:
			var pool: Array = stops.reef.d.deck.pool
			swimmer.x = clampf(swimmer.x,pool[0]-pool[2],pool[0]+pool[2])
			swimmer.z = clampf(swimmer.z,pool[1]-pool[3],pool[1]+pool[3])
		if swimmer.is_equal_approx(previous): return false
		var delta := swimmer-previous
		paddle_yaw = rotate_toward(paddle_yaw,atan2(delta.x,delta.z),dt*12.)
		return true
	var before := local_pos
	if Time.get_ticks_msec()>=slip_retry and state.get("ocean",false) and state.has("deck") and local_pos.z>=6.1 and local_pos.z<=11.6:
		if absf(local_pos.x+dir.x*dt*6.)>2. and absf(local_pos.x)>=1.45 and (local_pos.x<0 or absf(local_pos.z-9.)>.55):
			_enter_water("slip",int(signf(local_pos.x)))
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
		var pivot := origin+(swimmer+Vector3.UP*(1.46 if on_rescue() else .55) if _swimming() else local_pos+Vector3.UP*1.48)
		var yaw := Basis(Vector3.UP,_view_yaw+PI)
		var pitch := _view_pitch
		var arm := yaw*Basis(Vector3.RIGHT,clampf(pitch,-.48,.14))*Vector3(.7,.3,3.85)
		if shallows and state.has("deck") and deck_mode in ["","swim"]:
			var eye_local := pivot-origin+arm
			if _swimming():
				# Lift over the pier on splashdown, then ease back to free look.
				var pier := maxf(absf(eye_local.x)-2.5,absf(eye_local.z-9.25)-4.25)
				var lift := 1.-smoothstep(0.,1.6,pier)
				pitch-=.41*lift*smoothstep(-1.05,-.17,pitch)
				arm=yaw*Basis(Vector3.RIGHT,clampf(pitch,-.58,.14))*Vector3(.7,.3,3.85)
			else:
				# Keep the lens under the striped shelter when looking down.
				var roof := maxf(absf(eye_local.x+3.2)-2.8,absf(eye_local.z-21.)-3.85)
				var limit := clampf((2.88-(pivot.y-origin.y))/maxf(arm.y,.01),0.,1.)
				arm*=lerpf(limit,1.,smoothstep(0.,1.25,roof))
		var eye := pivot+arm
		eye.y = maxf(eye.y,origin.y+.45)
		if chart_field and _swimming(): eye=chart_field.clip_town_eye(pivot,eye)
		camera.global_transform = Transform3D(yaw*Basis(Vector3.RIGHT,pitch),eye)
		if gear_up:
			var focus := origin+local_pos+Vector3.UP*.83
			var shot := Transform3D(yaw,focus+yaw*Vector3(0,.32,2.68)).looking_at(focus)
			camera.global_transform = camera.global_transform.interpolate_with(shot,gear_up.framing)

# The ferry strip belongs to the paused walking world. Only borrow its art.
const BEACH_NEAR:=175.
const BEACH_FAR:=225.
var shore_view

func beach_distance(eye:Vector3) -> float:
	return Vector2(eye.x+5.,eye.z-122.).length()

func stream_beach(ferry_link) -> void:
	var eye:Vector3=stops.reef.root.position+swimmer if _swimming() else boat.position
	update_beach(ferry_link,beach_distance(eye))

func update_beach(ferry_link,distance:float,field=null) -> void:
	# Only one display copy. All copied transforms are already in Town
	# space, so keep them local when switching the camera's World3D.
	var anchor:Node3D=field.coast_root if field else self
	var proxy:Node3D=field.far_beach if field else offshore
	if distance>BEACH_FAR:
		if shore_view:
			shore_view.queue_free()
			shore_view=null
			offshore.show()
			proxy.show()
		return
	if not shore_view:
		if distance>=BEACH_NEAR or not ferry_link.coast or ferry_link.stage<=ferry_link.LAST_STAGE or ferry_link._failed: return
		shore_view=load("res://connected_coast.gd").new()
		anchor.add_child(shore_view)
		shore_view.begin(ferry_link)
	elif shore_view.get_parent()!=anchor:
		shore_view.reparent(anchor,false)
	if not shore_view.finished: shore_view.advance()
	if shore_view.finished:
		proxy.hide()
		shore_view.show()

func _travel_scenery(enabled: bool) -> void:
	super._travel_scenery(enabled)
	if shore_view: shore_view.visible = enabled and shore_view.finished

func beach_ready() -> bool:
	return shore_view!=null and shore_view.finished

# One display-only hull in the diver's World3D. Share existing meshes
# without duplicating the boat scene, crew, collision shapes or helm.
class CharterView extends Node3D:
	var samples: Array[Dictionary]=[]
	var craft:=0
	var display_tick:=0.
	var last_ms:=0
	var effects_enabled:=true
	var strength:=0.
	var motor: AudioStreamPlayer

	# A quiet, band-limited outboard loop. Whole cycles meet at the seam.
	# Allocate only for a moving boat within earshot.
	func _make_motor() -> void:
		var sound:=AudioStreamWAV.new()
		sound.format=AudioStreamWAV.FORMAT_16_BITS
		sound.mix_rate=8000
		sound.loop_mode=AudioStreamWAV.LOOP_FORWARD
		sound.loop_end=2000
		var pcm:=PackedByteArray()
		pcm.resize(sound.loop_end*2)
		for i in sound.loop_end:
			var t:=TAU*i/sound.loop_end
			var rev:=t*24.+.17*sin(t*3.)
			var hum:=.36*sin(rev)+.24*sin(2.*rev)+.13*sin(3.*rev)+.06*sin(5.*rev)
			pcm.encode_s16(i*2,roundi(32767.*hum*(.85+.15*sin(t*7.))))
		sound.data=pcm
		motor=AudioStreamPlayer.new()
		motor.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
		motor.stream=sound
		add_child(motor)

	func _quiet() -> void:
		if strength>0.:
			strength=0.
			get_parent().art.charter_wake(Vector3.ZERO,0.,0.)
		if motor and motor.playing: motor.stop()

	func _effects(reef, speed: float, dt: float) -> void:
		if not effects_enabled or not visible or speed<.45:
			_quiet()
			return
		var offset: Vector3=reef.diver.position-position
		var shallow:=1.-smoothstep(2.,10.,-reef.diver.position.y)
		var near:=1.-smoothstep(5.,26.,Vector2(offset.x,offset.z).length())
		var gain:=near*shallow*smoothstep(.45,8.,speed)
		if gain<.005:
			_quiet()
			return
		strength=move_toward(strength,gain,dt*4.)
		reef.art.charter_wake(position,rotation.y,strength)
		if not motor: _make_motor()
		motor.volume_db=-21.+linear_to_db(strength)
		motor.pitch_scale=.78+.35*smoothstep(0.,15.,speed)
		if not motor.playing: motor.play()

	func setup(source: Node3D) -> void:
		hide()
		scale=source.scale
		for part in source.find_children("*","MeshInstance3D",true,false):
			if part.name not in [&"HullDeck",&"Outboards",&"Pilothouse"]: continue
			var copy:=MeshInstance3D.new()
			copy.mesh=part.mesh
			copy.transform=source.global_transform.affine_inverse()*part.global_transform
			copy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(copy)

	func clear() -> void:
		_quiet()
		hide()
		craft=0
		samples.clear()
		set_process(false)

	func push(tick: int, hull: Dictionary) -> void:
		# Town sea is at -.16, while the Reef surface is at zero.
		var pos:=Vector3(hull.x,-.646-(-.16),hull.z)
		if craft!=int(hull.id) or samples.is_empty() or tick-samples.back().tick>20:
			clear()
			craft=int(hull.id)
			display_tick=tick-7.
			set_process(true)
		elif tick<=samples.back().tick: return
		last_ms=Time.get_ticks_msec()
		samples.append({"tick":tick,"pos":pos,"yaw":hull.yaw})
		if samples.size()>5: samples.pop_front()

	func _process(dt: float) -> void:
		if samples.is_empty() or Time.get_ticks_msec()-last_ms>600:
			clear()
			return
		var newest: float=samples.back().tick
		display_tick=minf(newest,display_tick+dt*clampf(60.+(newest-display_tick-7.)*1.5,54.,66.))
		while samples.size()>1 and samples[1].tick<=display_tick:
			samples.pop_front()
		var a:=samples.front() as Dictionary
		var b:=samples[1] if samples.size()>1 else a
		var t:=clampf((display_tick-a.tick)/maxf(1.,b.tick-a.tick),0.,1.)
		position=(a.pos as Vector3).lerp(b.pos,t)
		rotation.y=lerp_angle(a.yaw,b.yaw,t)
		var reef=get_parent()
		visible=reef.caverns.current<0 and reef.diver.position.distance_squared_to(position)<32.*32.
		# Same timestamped segment as the displayed hull. No engine for a
		# stalled feed, a replacement craft or a mooring correction.
		var speed:=0.
		if b.tick>a.tick:
			var velocity: Vector3=(b.pos-a.pos)*(60./(b.tick-a.tick))
			if velocity.length_squared()<25.*25.:
				speed=absf(velocity.dot(Vector3(sin(rotation.y),0,cos(rotation.y))))
		_effects(reef,speed,dt)

# The clear patch borrows the equipped rig. Outside it the existing
# portrait projects onto opaque water. Never draw both at once.
class SwimmerView extends MeshInstance3D:
	var portrait: DiverPortrait
	var water_view: RefCounted
	var submerged: Node3D
	var silhouette: ArrayMesh
	var paint:=StandardMaterial3D.new()
	var swimmer_id:=0
	var last_tick:=-1
	var seen_ms:=0
	var vertices:=PackedVector3Array()
	var colors:=PackedColorArray()

	func patch(points: Array, color: Color, side:=1.) -> void:
		for i in range(1,points.size()-1):
			for j in [0,i,i+1]:
				vertices.append(Vector3(side*points[j][0],0,points[j][1]))
				colors.append(color)

	func setup() -> void:
		hide()
		var suit:=Color("073347")
		var trim:=Color("ffd657")
		var glass:=Color("77eff0")
		# Fins, wetsuit, mask and tank. The head points toward local +Z.
		for side in [-1.,1.]:
			patch([[.02,-.19],[.19,-.15],[.24,-.7],[.11,-.73]],suit,side)
			patch([[.1,-.65],[.23,-.62],[.36,-1.07],[.12,-1.12]],trim,side)
			patch([[.14,-.86],[.27,-.84],[.28,-.89],[.15,-.91]],suit,side)
			patch([[.13,.32],[.49,.14],[.45,.02],[.12,.15]],suit,side)
			patch([[.38,.09],[.49,.02],[.65,.34],[.54,.39]],suit,side)
			patch([[.52,.34],[.64,.3],[.7,.45],[.59,.5]],trim,side)
		patch([[-.18,-.32],[.18,-.32],[.29,.24],[.18,.4],[-.18,.4],[-.29,.24]],suit)
		patch([[-.14,.34],[.14,.34],[.23,.45],[.23,.63],[.12,.76],[-.12,.76],[-.23,.63],[-.23,.45]],suit)
		patch([[-.21,.58],[.21,.58],[.17,.69],[-.17,.69]],glass)
		patch([[-.12,-.22],[.12,-.22],[.12,.22],[.07,.29],[-.07,.29],[-.12,.22]],trim)
		for z in [-.14,.12]:
			patch([[-.13,z],[.13,z],[.13,z+.053],[-.13,z+.053]],suit)
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=vertices
		arrays[Mesh.ARRAY_COLOR]=colors
		var shape:=ArrayMesh.new()
		shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		silhouette=shape
		mesh=shape
		vertices.clear()
		colors.clear()
		paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.vertex_color_use_as_albedo=true
		paint.cull_mode=BaseMaterial3D.CULL_DISABLED
		paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		material_override=paint
		cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func clear() -> void:
		hide()
		swimmer_id=0
		if portrait: portrait.pause()
		if submerged: submerged.process_mode=Node.PROCESS_MODE_DISABLED

	func draw_diver(row: Dictionary,live: bool) -> void:
		if not portrait:
			portrait=DiverPortrait.new()
			add_child(portrait)
			portrait.setup()
		if live:
			if not submerged:
				submerged=Node3D.new()
				add_child(submerged)
			submerged.position.y=-maxf(.72,row.depth)-.018
			submerged.process_mode=Node.PROCESS_MODE_INHERIT
			layers=0
		else:
			layers=1
		portrait.show_pose(row.character,row.diveLook,row.moving,submerged if live else null)
		if mesh==silhouette:
			mesh=portrait.plane
			scale=Vector3.ONE
			paint.vertex_color_use_as_albedo=false
			paint.albedo_texture=portrait.get_texture()

	func follow(row: Dictionary,tick: int,dt: float,eye: Vector3,focus: Vector3,water: float,moon: float) -> void:
		var now:=Time.get_ticks_msec()
		if tick!=last_tick:
			seen_ms=now
			last_tick=tick
		if now-seen_ms>600:
			clear()
			return
		var goal:=Vector3(row.x,water+.018,row.z)
		var blend:=1.-exp(-dt*18.)
		if swimmer_id!=int(row.id) or position.distance_squared_to(goal)>9.:
			blend=1.
		swimmer_id=int(row.id)
		position=position.lerp(goal,blend)
		rotation.y=lerp_angle(rotation.y,row.yaw,blend)
		var ray:=eye-position
		var clarity:=smoothstep(.06,.51,absf(ray.y)/maxf(.01,ray.length()))
		var fade: float=(1.-smoothstep(1.5,8.,row.depth))*(1.-smoothstep(10.,24.,position.distance_to(focus)))
		var strength:=clarity*fade*(.93-.34*moon)
		visible=strength>.015
		if not visible:
			if submerged: submerged.process_mode=Node.PROCESS_MODE_DISABLED
			if portrait: portrait.pause()
			return
		paint.albedo_color=Color(.82,.97,1.,strength)
		if row.has("character"):
			draw_diver(row,water_view!=null and water_view.covers(position))
			return
		if mesh!=silhouette:
			layers=1
			portrait.pause()
			if submerged and portrait.model.get_parent()==submerged:
				portrait.model.reparent(portrait,false)
			paint.albedo_texture=null
			paint.vertex_color_use_as_albedo=true
			mesh=silhouette
		var kick:=sin(now*.009)*.045 if row.moving else 0.
		scale=Vector3(1.,1.,1.+kick)

# The multiplayer rig owns its animation, wearable sockets and materials.
# Retain one rig for repeat passes and stop all work while out of sight.
class DiverPortrait extends SubViewport:
	const DIVER=preload("res://game/scuba/diver_presentation.gd")
	const SPAN:=3.4
	var plane:=PlaneMesh.new()
	var model: Node3D
	var animation: AnimationPlayer

	func setup() -> void:
		world_3d=World3D.new()
		transparent_bg=true
		size=Vector2i(256,256)
		render_target_update_mode=SubViewport.UPDATE_DISABLED
		plane.size=Vector2.ONE*SPAN
		var camera:=Camera3D.new()
		camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		camera.size=SPAN
		camera.position=Vector3(0,5,0)
		camera.rotation.x=-PI*.5
		camera.environment=Environment.new()
		camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		camera.environment.ambient_light_color=Color("d4f4ff")
		camera.environment.ambient_light_energy=.76
		add_child(camera)
		var sun:=DirectionalLight3D.new()
		sun.rotation_degrees=Vector3(-58,-32,0)
		sun.light_energy=1.1
		add_child(sun)

	func pause() -> void:
		if render_target_update_mode==SubViewport.UPDATE_DISABLED: return
		render_target_update_mode=SubViewport.UPDATE_DISABLED
		process_mode=Node.PROCESS_MODE_DISABLED

	func show_pose(character: String,look: String,moving: bool,live: Node3D=null) -> void:
		var host: Node=live if live else self
		if live:
			pause()
		elif render_target_update_mode==SubViewport.UPDATE_DISABLED:
			process_mode=Node.PROCESS_MODE_INHERIT
			render_target_update_mode=SubViewport.UPDATE_ALWAYS
		if not model or model.get_meta("avatar_id")!=character or model.get_meta("dive_look")!=look:
			if model:
				model.get_parent().remove_child(model)
				model.queue_free()
			model=DIVER.instantiate(character)
			host.add_child(model)
			animation=DIVER.fit(model,look)
		elif model.get_parent()!=host:
			model.reparent(host,false)
		DIVER.animate(animation,moving)
