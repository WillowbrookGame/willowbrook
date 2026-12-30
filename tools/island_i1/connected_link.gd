extends Node
## One optional crossing overlay. Keep the real map, player and account alive
## beneath a separate 3D world so both sets of collisions never interact.
const AIR := Vector3(4,0,30)
const PIER := Vector3(37.5,.65,-8.5)
var town
var net
var active := false
var underwater := false
var waiting := 0
var pickup_ui
var overlay: CanvasLayer
var voyage
var flight
var hidden_layers := []
var mode := 0
var last_mouse := Input.MOUSE_MODE_VISIBLE
var pilot: Node3D
var returning := ""
var walk_out: Array=[]
var beach_step:=false
var beach_from:=Vector3.ZERO
var beach_yaw:=0.
var shore
var skyline
# Ferry passengers keep the same player position during the ride.
# The active camera travels past the pier well before the player does.
const SKYLINE_NEAR := 86.
const SKYLINE_FAR := 96.
var coast_check
var surf_after:=0
var building_coast := false
var horizon: MeshInstance3D
var building_field := false
var disconnected := false
const Desk := preload("res://connected_desk.gd")
const TRAVEL_SCRIPTS := ["helm","voyage","voyage_crew","voyage_cross","voyage_islands","connected_voyage"]
var desk: Desk
var controller := preload("res://connected_pad.gd").new()
var snapshot := {}
var choice := ""
var invitation := 0
var prep := 0
var boarding := 0
var resources := []
var view: SubViewport
var normal_mask := 0
const LAST_STEP := 8
const WATER_LAYER := 20

func setup(host) -> void:
	town = host
	net = get_node("/root/WillowbrookBrowserSession")
	net.island_link = self
	add_child(controller)
	process_mode = PROCESS_MODE_ALWAYS

func prompt() -> String:
	if not net or not net.island_enabled or not net.admitted or active or town._world_input_blocked(): return ""
	var pos: Vector3 = town.player.global_position
	if town._at_field() and not town.air_link.field.airborne() and town.air_link.field.to_local(pos).distance_to(AIR)<3.2:
		return "Sky Pilot"
	if town._at_island_pier() and town._beach_position().distance_to(PIER)<3.2:
		return "Island charter"
	return ""

func open(resume := false) -> void:
	if waiting or (shore and shore.busy()) or (not resume and prompt().is_empty()): return
	net._send_pose()
	if net._send_packet({"type":"islandTravel","op":"resume" if resume else "open"}):
		waiting = Time.get_ticks_msec()+6000

func receive(packet: Dictionary) -> void:
	if flight:
		if packet.status=="active":
			snapshot=packet.state
			flight.receive(snapshot)
		elif packet.status=="exit":
			flight.finish_home()
		elif packet.status=="denied": flight.abort()
		return
	if shore and shore.receive(packet): return
	if packet.status=="overhead":
		if underwater and voyage:
			voyage.dive_info=packet.get("rescue") if packet.get("rescue") else {}
			voyage.dive_departed=packet.get("departed",false)
			voyage.receive_charter(packet.tick,packet.hull)
		return
	waiting = 0
	match packet.status:
		"wet","dry","tooFar","blocked":
			if packet.status=="tooFar": beach_step=false
			# Stay on the last wading view until the server returns the dry
			# point. Otherwise the old platform can flash for one packet.
			if packet.status=="dry" and beach_step and underwater and packet.get("pickup",false):
				if net._send_packet({"type":"islandTravel","op":"exit"}):
					voyage.waiting_water=0
					voyage.exiting=true
					return
			if voyage: voyage.water_reply(packet.status,packet)
		"denied":
			if active: cancel()
		"exit":
			if desk or not voyage: cancel()
			elif active:
				if underwater and beach_step: voyage.land(true)
				returning = packet.terminal
				walk_out=packet.get("walk",[])
		"active":
			snapshot = packet.state
			if not active: _mount()
			if voyage and beach_step and snapshot.port=="home" and not snapshot.aboard:
				if not voyage.exiting: voyage.exiting=net._send_packet({"type":"islandTravel","op":"exit"})
				if voyage.exiting: return
			if voyage: voyage.latest = snapshot
			if desk: _refresh_desk()

func _pause_walk() -> void:
	active = true
	controller.reset()
	mode = town.process_mode
	last_mouse = Input.mouse_mode
	town._reset_input_context()
	for layer in town.find_children("*","CanvasLayer",true,false):
		if layer.visible:
			hidden_layers.append(layer)
			layer.hide()
	town.process_mode = PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if town.town_progress: town.town_progress._sync_marker()

func _shared_sky() -> bool:
	return town.shared_world!=null and net.open_ocean and "--shared-reef" in OS.get_cmdline_user_args()

func _start_sky() -> void:
	flight=load("res://shared_flight.gd").new()
	add_child(flight)
	flight.setup(self)

func open_snow_pilot() -> void:
	if not shore.helm.state.air.gate or flight: return
	snapshot=shore.helm.state
	shore.phase=""
	_pause_walk()
	_open_desk(false)
	_start_sky()

func _open_desk(pier: bool) -> void:
	desk=Desk.new()
	desk.pier=pier
	desk.picked.connect(_pick)
	add_child(desk)
	move_child(controller,-1)
	_refresh_desk()

func _mount(resuming := true) -> void:
	_pause_walk()
	# Resume an occupied seat or an away port directly. Only idle home
	# terminals have a choice to make before building the crossing.
	var pier: bool = not snapshot.field and town._at_island_pier()
	var field: bool = snapshot.field and town._at_field()
	if (pier or field) and snapshot.port=="home" and not snapshot.aboard and not snapshot.air.pilot and not snapshot.air.rider:
		_open_desk(pier)
		if field and _shared_sky(): _start_sky()
		return
	if resuming and _shared_sky() and (snapshot.air.pilot or snapshot.air.rider or (snapshot.port=="snow" and not snapshot.aboard and not snapshot.has("rescue"))):
		_start_sky()
		flight.receive(snapshot)
		return
	town.hide()
	_viewport()
	_attach(load("res://connected_voyage.gd"))

# The outer island routes still use the established voyage.
# Retain the same server ticket, seats and berth across this boundary.
func resume_voyage(state: Dictionary, activity:="", foot:=Vector3.ZERO) -> void:
	shore._restore()
	snapshot=state
	_mount(false)
	if activity and voyage:
		voyage.shared_action=activity
		voyage.shared_foot=foot

func _viewport() -> void:
	overlay = CanvasLayer.new()
	overlay.layer = 38
	add_child(overlay)
	var backdrop := ColorRect.new()
	backdrop.color = Color("113546")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(backdrop)
	var fit := AspectRatioContainer.new()
	fit.ratio = 16./9.
	fit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(fit)
	var screen := SubViewportContainer.new()
	screen.stretch = true
	screen.size_flags_horizontal = Control.SIZE_FILL
	screen.size_flags_vertical = Control.SIZE_FILL
	fit.add_child(screen)
	view = SubViewport.new()
	view.own_world_3d = true
	view.size_2d_override = Vector2i(1280,720)
	view.size_2d_override_stretch = true
	screen.add_child(view)
	move_child(controller,-1)
	if desk:
		overlay.hide()
		view.gui_disable_input = true
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _attach(scene) -> void:
	if not scene:
		net._send_packet({"type":"islandTravel","op":"exit"})
		return
	voyage = scene.new()
	voyage.staging = desk!=null
	voyage.set_meta("connected",true)
	voyage.account = net
	voyage.controller = controller
	voyage.latest = snapshot
	view.add_child(voyage)
	if snapshot.get("ocean",false):
		pickup_ui=load("res://ocean_pickup.gd").new()
		overlay.add_child(pickup_ui)
		pickup_ui.setup(self)

func _refresh_desk() -> void:
	desk.refresh(snapshot,choice!="",minf(1.,float(prep)/(TRAVEL_SCRIPTS.size()+LAST_STEP)),boarding!=0)
	if choice=="" and town._gamepad.device>=0: controller.menu.focus_first(desk.row)

func _pick(key: String) -> void:
	if not desk or desk.leaving or boarding: return
	if key=="exit":
		if flight and snapshot.port=="snow":
			flight.close_snow_desk()
			return
		desk.leaving = net._send_packet({"type":"islandTravel","op":"exit"})
	elif choice=="" and desk.choices[key].visible:
		choice = key
		invitation = snapshot.invite if desk.pier else snapshot.air.flight
	_refresh_desk()

func _choice_available() -> bool:
	match choice:
		"ride": return invitation!=0 and snapshot.invite==invitation
		"board": return not snapshot.busy
		"airRide": return snapshot.air.invite and snapshot.air.flight==invitation
		_: return not snapshot.air.busy

func _prepare_departure() -> void:
	if desk.leaving or choice=="": return
	if desk.pier and shore and shore.reef_trial and shore.stage>=0:
		if snapshot.aboard:
			desk.queue_free()
			desk=null
			_reset_prep()
			town.process_mode=mode
			for layer in hidden_layers:
				if is_instance_valid(layer): layer.show()
			hidden_layers.clear()
			Input.mouse_mode=last_mouse
			town._reset_input_context()
			controller.reset()
			shore.board_at_pier(snapshot)
			return
		if boarding:
			if Time.get_ticks_msec()>boarding:
				boarding=0
				_pick("exit")
			return
		if not _choice_available():
			_pick("exit")
			return
		if not shore.ready_for_entry():
			shore.tick(0.)
			return
		if net._send_packet({"type":"islandTravel","op":choice,"boat":invitation}):
			boarding=Time.get_ticks_msec()+3000
			_refresh_desk()
		return
	if snapshot.aboard or snapshot.air.pilot or snapshot.air.rider:
		desk.queue_free()
		desk = null
		town.hide()
		voyage.staging = false
		view.gui_disable_input = false
		overlay.show()
		view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		_reset_prep()
		return
	if boarding:
		# Another crew may have claimed the berth or seat between snapshots.
		if Time.get_ticks_msec()>boarding:
			boarding = 0
			_pick("exit")
		return
	if desk.pier and voyage and prep>TRAVEL_SCRIPTS.size()+3:
		voyage.stream_beach(town.ferry_link)
	if not _choice_available():
		_pick("exit")
		return
	# Paint the choice first. Keep each script reference until the derived
	# class has loaded, so loading its parent cannot undo an earlier slice.
	if prep==0:
		_viewport()
	elif prep<=TRAVEL_SCRIPTS.size():
		var script = load("res://"+TRAVEL_SCRIPTS[prep-1]+".gd")
		if not script or not script.can_instantiate():
			_pick("exit")
			return
		resources.append(script)
	else:
		match prep-TRAVEL_SCRIPTS.size():
			# Draw offscreen behind the desk. At the pier the real beach is
			# already streaming, so skip drawing its distant stand-in.
			1:
				_attach(resources.back())
				normal_mask = voyage.camera.cull_mask
				voyage.camera.cull_mask = 0
				voyage.ground.hide()
				if desk.pier:
					voyage.island.hide()
					voyage.offshore.hide()
			2:
				# Let the two 3D labels upload their glyphs before the first sky draw.
				voyage.add_pilot_signs()
			3:
				view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			4: voyage.build_mainland()
			5:
				if desk.pier:
					# Give the ocean shader a frame before drawing the boats.
					voyage.ocean.set_layer_mask_value(WATER_LAYER,true)
					voyage.camera.set_cull_mask_value(WATER_LAYER,true)
				else:
					voyage.camera.cull_mask = normal_mask
			6:
				if desk.pier:
					voyage.ocean.set_layer_mask_value(WATER_LAYER,false)
					voyage.camera.cull_mask = normal_mask
				else:
					voyage.ground.show()
			7:
				if desk.pier:
					voyage.island.show()
					voyage.ground.show()
			_:
				# Do not reserve a seat before the correct landing is safe.
				if desk.pier:
					if not voyage.home_safe or not voyage.beach_ready(): return
					voyage._send({"op":choice,"boat":invitation})
				else:
					if voyage.strip!="home": return
					voyage._send({"op":"strip","port":"home"})
					voyage._send({"op":choice})
				boarding = Time.get_ticks_msec()+3000
	prep += 1
	_refresh_desk()

func _reset_prep() -> void:
	choice = ""
	boarding = 0
	prep = 0
	resources.clear()

func rally_packet(message: Dictionary) -> void:
	if voyage and voyage.in_activity and voyage.rally.activity: voyage.rally.activity.rally_packet(message)

# The walking world is paused while travelling. Advance at most one
# ferry preparation stage per rendered frame, even with a Reef camera.
func _prepare_coast(ferry) -> void:
	if ferry.on_island: return
	if not ferry.strip:
		ferry.stage = 0
		ferry._failed = false
		ferry._ready_frame = -1
		ferry._shore = ferry.to_global(PIER)
	if ferry.stage<=ferry.LAST_STAGE and not ferry._failed: ferry._prepare(true)

# Town, the ferry and the beach share one existing bay mesh. Its legacy
# scrolling material remains the fallback for sessions without open ocean.
var _bay: ShaderMaterial
var _bay_moon := -1.
var _bay_checked := false

func _update_bay() -> void:
	if not _bay_checked:
		_bay_checked=true
		var water:=town.get_node_or_null("TownLayout/TownScenery/Waterfront/TownBayWater") as MeshInstance3D
		var look:=preload("res://connected_shallows.gd")
		if water and look.enabled():
			var geography:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://geography.json"))
			_bay=look.surface(geography.reef,false,true)
			water.material_override=_bay
	if _bay and net.world_light.active and _bay_moon!=net.world_light.weights.x:
		_bay_moon=net.world_light.weights.x
		_bay.set_shader_parameter("night",_bay_moon)

func _island_skyline() -> void:
	if not town._at_island_pier() and not town.ferry_crossing.landing:
		if skyline:
			skyline.restore()
			if is_instance_valid(skyline.proxy): skyline.proxy.queue_free()
			skyline = null
		return
	var z: float = town.camera.global_position.z
	if z > SKYLINE_FAR:
		if not skyline: skyline = load("res://game/town_skyline.gd").new()
		skyline.show_ocean(town.get_node("TownLayout"), town.cedar)
	elif skyline and z < SKYLINE_NEAR:
		skyline.restore()


func _process(_dt: float) -> void:
	if not net: return
	if flight:
		if net.admitted: flight.tick(_dt)
		else: flight.abort()
		return
	if shore and shore.busy():
		if not net.admitted: shore.cancel()
		else:
			# A flight can land directly on Snowbell, skipping the ferry
			# frames that normally select the distant Town scenery.
			_island_skyline()
			shore.tick(_dt)
		return
	if active and not underwater: controller.sample()
	if waiting and Time.get_ticks_msec()>waiting: waiting = 0
	if not net.admitted:
		if active and not disconnected:
			disconnected = true
			if desk or not voyage:
				cancel()
				return
			if underwater: voyage.land(true)
			voyage.process_mode = PROCESS_MODE_DISABLED
			# Rejoin at the safe berth with the server's saved outfit.
			voyage.drop_locker()
			voyage.deck_mode = ""
			voyage.touched.clear()
			voyage.failure = "Reconnecting..."
			voyage.layer.queue_redraw()
		return
	if not net.island_enabled: return
	if net.open_ocean and not active: _update_bay()
	if disconnected or net.island_resume:
		net.island_resume = false
		disconnected = false
		waiting = 0
		if voyage: voyage.process_mode = PROCESS_MODE_INHERIT
		open(true)
		return
	if not active:
		if net.open_ocean and town.shared_world and _bay:
			_island_skyline()
			# The sand becomes available during boarding. Keep this same
			# ocean through the beach walk and the return to the Town pier.
			var ferry = town.ferry_link
			var riding: bool = ferry != null and ferry.ride.landing != null
			if town._at_island_pier() or (riding and ferry.stage >= 2 and ferry.strip != null):
				if not shore:
					shore = load("res://game/shared_beach.gd").new()
					add_child(shore)
					shore.setup(self)
				shore.tick(_dt)
			elif shore:
				shore.release()
				shore = null
		if net.open_ocean and town._at_island_pier() and not town._world_input_blocked():
			_enter_surf()
		var crossing = town.ferry_link
		if crossing and crossing.coast and crossing.stage>14:
			if not is_instance_valid(horizon):
				horizon = load("res://connected_coast.gd").skyline(crossing.coast,town.shared_world!=null)
			# Scale about the eye so Town fog and clipping do not erase distant peaks.
			var eye: Vector3 = town.camera.global_position
			eye.y = -.16
			horizon.global_position = eye.lerp(horizon.get_meta("origin"),horizon.scale.x)
		if town._at_field() and not is_instance_valid(pilot):
			pilot = load("res://game/avatars/catalog.gd").instantiate_player("female-a")
			town.air_link.field.add_child(pilot)
			pilot.position = AIR
			pilot.scale = Vector3.ONE*2.5
			pilot.rotation.y = PI
			load("res://game/avatars/catalog.gd").animator(pilot).play("idle")
			var sign_ := Label3D.new()
			sign_.text = "Sky Pilot"
			sign_.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sign_.position.y = 1.1
			sign_.font_size = 40
			sign_.visibility_range_end = 30
			pilot.add_child(sign_)
		return
	if desk:
		_prepare_departure()
		return
	if not voyage: return
	if underwater:
		voyage.swim_tick()
		if voyage.chart_field and voyage.dive_prep:
			var reef=voyage.dive_prep.reef
			var field=reef.art.shelf
			var distance: float=voyage.beach_distance(field.frame*reef.diver.position)
			if distance<voyage.BEACH_NEAR:
				building_coast=true
				_prepare_coast(town.ferry_link)
			voyage.update_beach(town.ferry_link,distance,field)
		return
	var s: Dictionary = voyage.state
	if s.is_empty(): return
	# Time-slice the opposite terminal while heading home. No cross-map
	# shortcut is exposed to the player. Cancelled trips retain the origin.
	if s.port!="home":
		if (s.aboard or (voyage._swimming() and (voyage.stops.reef.root.position+voyage.swimmer).z<225)) and not town._at_island_pier(): building_coast = true
		if voyage._flying() and not town._at_field(): building_field = true
	if returning=="beach" and not town._at_island_pier(): building_coast = true
	if returning=="airfield" and not town._at_field(): building_field = true
	var ferry = town.ferry_link
	var air = town.air_link
	if building_coast: _prepare_coast(ferry)
	if building_field and not air._ready_to_walk and not air.failed:
		air._advance()
	if ferry.coast and ferry.stage>ferry.LAST_STAGE and (s.aboard or voyage._swimming()):
		voyage.stream_beach(ferry)
	if returning=="": return
	if returning=="airfield" and not air._ready_to_walk and not air.failed: return
	if returning=="beach" and not ferry.on_island and ferry.stage<=ferry.LAST_STAGE and not ferry._failed: return
	_land(returning)

func _enter_surf() -> void:
	if waiting or Time.get_ticks_msec()<surf_after: return
	if not coast_check:
		coast_check=load("res://ocean_field.gd").new()
		coast_check.setup({})
	var motion:Vector3=town.player.shore_motion
	if motion.length_squared()<.09: return
	var pos:Vector3=town.player.global_position
	var dir:=motion.normalized()
	if coast_check.water(pos+dir*2.15)!=3 or coast_check.water(pos-dir*1.4)!=0: return
	if not town.ferry_link.on_island or town.changing: return
	if shore and shore.covers(pos,dir):
		if shore.ready_for_entry(): shore.request()
		return
	net._send_pose()
	surf_after=Time.get_ticks_msec()+750
	if net._send_packet({"type":"islandTravel","op":"open","surf":true}): waiting=Time.get_ticks_msec()+6000

func _enter_beach(ferry) -> void:
	if not ferry.on_island:
		ferry._old_boundary = town.player.trail_boundary
		ferry._old_mask = town.player.collision_mask
		town.player.trail_boundary = ferry._limit
		town.player.collision_mask = 3
		ferry.on_island = true
		ferry.berth(true)
		ferry.island.depart(0.,ferry.sailing)
		net.cross_ferry(town,ferry)
		ferry.coast.enter()
		ferry.dest = null

func _land(terminal: String) -> void:
	var air = town.air_link
	var ferry = town.ferry_link
	var field := terminal=="airfield"
	var facing:=0. if field else PI
	if (field and air.failed) or (not field and ferry._failed):
		cancel()
		return
	if field and ferry.on_island:
		ferry.coast.leave()
		town.player.trail_boundary = ferry._old_boundary
		town.player.collision_mask = ferry._old_mask
		ferry.on_island = false
		ferry.berth(false)
		net.cross_ferry(town,null)
	if not field and air.inside:
		air._cross(false)
		air._release()
	if field:
		air._enable_path()
		if not air.inside: air._cross(true)
		town.player.global_position = air.field.to_global(AIR+Vector3(0,.15,2))
	else:
		_enter_beach(ferry)
		var at:=PIER+Vector3(-1,.15,0)
		if walk_out.size()==2:
			at=Vector3(walk_out[0],.48,walk_out[1])
			if beach_step:
				facing=beach_yaw
				var dry:Vector3=ferry.to_global(at)
				var approach:=(dry-beach_from)*Vector3(1,0,1)
				# Start on solid sand, then finish the stride using Town collision.
				if approach.length()<4.5:
					at=ferry.to_local(dry-approach.normalized()*1.72)
					town.player.finish_beach_step(dry)
			walk_out=[]
			surf_after=Time.get_ticks_msec()+1200
		town.player.global_position = ferry.to_global(at)
	if town.backpack: town.backpack.launcher.hide()
	town.player.velocity = Vector3.ZERO
	town.player.reset_physics_interpolation()
	town.restore_walking_camera(facing)
	cancel()
	net._send_pose()

func cancel() -> void:
	if flight:
		flight.abort()
		return
	if shore and shore.busy():
		shore.cancel()
		return
	if underwater and voyage: voyage.land(true)
	waiting = 0
	if not active: return
	var ferry = town.ferry_link
	if not ferry.on_island and is_instance_valid(ferry.strip):
		ferry.strip.queue_free()
		ferry.strip = null
		ferry.island = null
		ferry.dest = null
		ferry.coast = null
		ferry.distant.show()
	if building_field and not town.air_link.inside: town.air_link._release()
	building_field = false
	building_coast = false
	returning = ""
	beach_step=false
	disconnected = false
	active = false
	controller.reset()
	pickup_ui = null
	voyage = null
	if desk: desk.queue_free()
	desk = null
	snapshot = {}
	_reset_prep()
	if overlay: overlay.queue_free()
	overlay = null
	view = null
	_resume_walk(true)

func _resume_walk(refresh: bool) -> void:
	town.process_mode = mode
	if refresh and net.ocean_entry: town._apply_player_avatar(net.player_avatar_id())
	town.show()
	for layer in hidden_layers:
		if is_instance_valid(layer): layer.show()
	hidden_layers.clear()
	Input.mouse_mode = last_mouse
	town._reset_input_context()
	town.camera.make_current()
	if town.town_progress: town.town_progress._sync_marker()
