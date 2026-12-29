extends Node
## One optional crossing overlay. Keep the real map, player and account alive
## beneath a separate 3D world so both sets of collisions never interact.
const AIR := Vector3(4,0,30)
const PIER := Vector3(37.5,.65,-8.5)
var town
var net
var active := false
var waiting := 0
var overlay: CanvasLayer
var voyage
var hidden_layers := []
var mode := 0
var last_mouse := Input.MOUSE_MODE_VISIBLE
var pilot: Node3D
var returning := ""
var building_coast := false
var building_field := false
var disconnected := false
const Desk := preload("res://connected_desk.gd")
const FLIGHT_SCRIPTS := ["helm","voyage","voyage_crew","voyage_cross","voyage_islands","connected_voyage"]
var desk: Desk
var snapshot := {}
var choice := ""
var invitation := 0
var prep := 0
var boarding := 0
var resources := []
var view: SubViewport
var normal_mask := 0
const LAST_STEP := 7

func setup(host) -> void:
	town = host
	net = get_node("/root/WillowbrookBrowserSession")
	net.island_link = self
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
	if waiting or (not resume and prompt().is_empty()): return
	net._send_pose()
	if net._send_packet({"type":"islandTravel","op":"resume" if resume else "open"}):
		waiting = Time.get_ticks_msec()+6000

func receive(packet: Dictionary) -> void:
	waiting = 0
	match packet.status:
		"denied":
			if active: cancel()
		"exit":
			if desk or not voyage: cancel()
			elif active: returning = packet.terminal
		"active":
			snapshot = packet.state
			if not active: _mount()
			if voyage: voyage.latest = snapshot
			if desk: _refresh_desk()

func _mount() -> void:
	active = true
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
	if town._at_field() and snapshot.port=="home" and snapshot.field and not snapshot.air.pilot and not snapshot.air.rider:
		desk = Desk.new()
		desk.picked.connect(_pick)
		add_child(desk)
		return
	town.hide()
	_viewport()
	_attach(load("res://connected_voyage.gd"))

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
	voyage.latest = snapshot
	view.add_child(voyage)

func _refresh_desk() -> void:
	desk.refresh(snapshot.air,choice!="",minf(1.,float(prep)/(FLIGHT_SCRIPTS.size()+LAST_STEP)),boarding!=0)

func _pick(key: String) -> void:
	if not desk or desk.leaving or boarding: return
	if key=="exit":
		desk.leaving = net._send_packet({"type":"islandTravel","op":"exit"})
	elif choice=="" and desk.choices[key].visible:
		choice = key
		invitation = snapshot.air.flight
	_refresh_desk()

func _prepare_plane() -> void:
	if desk.leaving or choice=="": return
	if snapshot.air.pilot or snapshot.air.rider:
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
		# A competing pilot may have acquired the seat between snapshots.
		if Time.get_ticks_msec()>boarding:
			boarding = 0
			_pick("exit")
		return
	if (choice=="airRide" and (not snapshot.air.invite or snapshot.air.flight!=invitation)) or (choice!="airRide" and snapshot.air.busy):
		_pick("exit")
		return
	# Paint the choice first. Keep each script reference until the derived
	# class has loaded, so loading its parent cannot undo an earlier slice.
	if prep==0:
		_viewport()
	elif prep<=FLIGHT_SCRIPTS.size():
		var script = load("res://"+FLIGHT_SCRIPTS[prep-1]+".gd")
		if not script or not script.can_instantiate():
			_pick("exit")
			return
		resources.append(script)
	else:
		match prep-FLIGHT_SCRIPTS.size():
			# Start with sky only, then draw distant terrain and runway
			# separately. Keep the departure desk visible over these draws.
			1:
				_attach(resources.back())
				normal_mask = voyage.camera.cull_mask
				voyage.camera.cull_mask = 0
				voyage.ground.hide()
			2:
				view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			3: voyage.build_mainland()
			4: voyage.camera.cull_mask = normal_mask
			5: voyage.ground.show()
			6: pass # Let the last draw finish before reserving the plane.
			_:
				# The same runway raycasts and server-side reservation rules
				# apply to a manual pilot, guided ride and passenger.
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

func _process(_dt: float) -> void:
	if not net: return
	if waiting and Time.get_ticks_msec()>waiting: waiting = 0
	if not net.admitted:
		if active and not disconnected:
			disconnected = true
			if desk or not voyage:
				cancel()
				return
			voyage.process_mode = PROCESS_MODE_DISABLED
			voyage.touched.clear()
			voyage.failure = "Reconnecting..."
			voyage.layer.queue_redraw()
		return
	if not net.island_enabled: return
	if disconnected or net.island_resume:
		net.island_resume = false
		disconnected = false
		waiting = 0
		if voyage: voyage.process_mode = PROCESS_MODE_INHERIT
		open(true)
		return
	if not active:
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
		_prepare_plane()
		return
	if not voyage: return
	var s: Dictionary = voyage.state
	if s.is_empty(): return
	# Time-slice the opposite terminal while heading home. No cross-map
	# shortcut is exposed to the player. Cancelled trips retain the origin.
	if s.port!="home":
		if s.aboard and not town._at_island_pier(): building_coast = true
		if voyage._flying() and not town._at_field(): building_field = true
	if returning=="beach" and not town._at_island_pier(): building_coast = true
	if returning=="airfield" and not town._at_field(): building_field = true
	var ferry = town.ferry_link
	var air = town.air_link
	if building_coast and not ferry.on_island:
		if not ferry.strip:
			ferry.stage = 0
			ferry._failed = false
			ferry._ready_frame = -1
			ferry._shore = ferry.to_global(PIER)
		if ferry.stage<=ferry.LAST_STAGE and not ferry._failed: ferry._prepare(true)
	if building_field and not air._ready_to_walk and not air.failed:
		air._advance()
	if returning=="": return
	if returning=="airfield" and not air._ready_to_walk and not air.failed: return
	if returning=="beach" and not ferry.on_island and ferry.stage<=ferry.LAST_STAGE and not ferry._failed: return
	_land(returning)

func _land(terminal: String) -> void:
	var air = town.air_link
	var ferry = town.ferry_link
	var field := terminal=="airfield"
	if (field and air.failed) or (not field and ferry._failed):
		cancel()
		return
	if field and ferry.on_island:
		ferry.coast.leave()
		town.player.trail_boundary = ferry._old_boundary
		town.player.collision_mask = ferry._old_mask
		ferry.on_island = false
		town.get_node("TownLayout/FerryLanding")._boat.show()
		net.cross_ferry(town,null)
	if not field and air.inside:
		air._cross(false)
		air._release()
	if field:
		air._enable_path()
		if not air.inside: air._cross(true)
		town.player.global_position = air.field.to_global(AIR+Vector3(0,.15,2))
	else:
		if not ferry.on_island:
			ferry._old_boundary = town.player.trail_boundary
			ferry._old_mask = town.player.collision_mask
			town.player.trail_boundary = ferry._limit
			town.player.collision_mask = 3
			ferry.on_island = true
			ferry.island._boat.show()
			town.get_node("TownLayout/FerryLanding")._boat.hide()
			ferry.island.depart(0.,ferry.sailing)
			net.cross_ferry(town,ferry)
			ferry.coast.enter()
			ferry.dest = null
		town.player.global_position = ferry.to_global(PIER+Vector3(-1,.15,0))
	if town.backpack: town.backpack.launcher.hide()
	town.player.velocity = Vector3.ZERO
	town.player.reset_physics_interpolation()
	town.restore_walking_camera(0. if field else PI)
	cancel()
	net._send_pose()

func cancel() -> void:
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
	disconnected = false
	active = false
	voyage = null
	if desk: desk.queue_free()
	desk = null
	snapshot = {}
	_reset_prep()
	if overlay: overlay.queue_free()
	overlay = null
	view = null
	town.process_mode = mode
	town.show()
	for layer in hidden_layers:
		if is_instance_valid(layer): layer.show()
	hidden_layers.clear()
	Input.mouse_mode = last_mouse
	town._reset_input_context()
	town.camera.make_current()
	if town.town_progress: town.town_progress._sync_marker()
