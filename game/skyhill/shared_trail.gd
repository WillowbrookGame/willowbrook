extends Node
## The hike uses the Town walker. The schools keep their authored flight
## controllers, but borrow the outdoor camera, weather and server connection.
const Transfer := preload("res://game/skyhill/jetpack_transfer.gd")
const Ridge := preload("res://game/skyhill/ridge.gd")
const Link := preload("res://game/skyhill/town_link.gd")
const ACADEMY := "res://game/jetpack/academy.tscn"
const DOOR := Ridge.ORIGIN + Vector3(0,23.17,21.5)
var town
var session
var frame: Node3D
var ridge: Node3D
var park
var academy
var campus
var line_host: Node3D
var _course: PackedScene
var _approach := PackedStringArray()
var _held: Array[Resource] = []
var _next_load := 0
var _school: PackedScene
var _visiting := false
var _upper := false
var _hidden: Array[Node] = []
var _camera := {}
var _prior_process: int
var _returning := false

func setup(host) -> void:
	town = host
	session = get_node("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	frame = town.shared_world.mount_region(&"SkyhillRegion",Transform3D(Basis.IDENTITY,Ridge.ORIGIN))
	frame.process_mode = Node.PROCESS_MODE_PAUSABLE
	# Replace the old decorative dead end and the two ridges crossing the hike.
	var entrance: Node3D = town.get_node("TownLayout/SkyhillTrailhead")
	entrance.get_node("TrailScenery").hide()
	# Keep both posts out of the camera's path on the hike and shortcut.
	# The prompt is reachable from either the path or the sign.
	entrance.get_node("Sign").position.x = -3.7
	entrance.get_node("InteractPoint").position.x = -1.65
	# The old eastern treeline stretched across the first climb at x=87.
	town.get_node("BalloonFestival").skyhill_backdrop.position.z = 24.
	for id in ["Skyline02","Skyline03"]:
		town.get_node("TownLayout/TownScenery/Hills/"+id).hide()

func _prepare_trail() -> void:
	if ridge: return
	ridge = Ridge.new()
	ridge.mainland = town.mainland!=null
	ridge.name = "SkyhillTrail"
	ridge.process_mode = Node.PROCESS_MODE_PAUSABLE
	town.shared_world.add_child(ridge)

func _process(_delta: float) -> void:
	if _visiting:
		if town.outdoor_weather and town.outdoor_weather.shared_sky():
			town.outdoor_weather.paint_outdoors(0.)
		if not academy and ridge:
			ridge.stream(town.camera.global_position)
			var pilot: Vector3 = park.walker.global_position
			if not _returning and park._pack_flying and pilot.z>64. and absf(pilot.x-DOOR.x)<10. and pilot.y>DOOR.y and town.flight_gear and town.flight_gear.enabled():
				var flight := Transfer.new()
				flight.from_park(park)
				_returning = true
				_finish_leave.call_deferred(false,flight)
		return
	var body: CharacterBody3D = town.player
	var at := body.global_position
	var near: bool = at.x>34 and at.z>13 and not town.indoor and not town._in_forest() and not town._at_field() and not town._at_island_pier()
	if town.mainland:
		near = at.x>40 and at.x<466 and at.z> -120 and at.z<125 and not town.indoor and not town._at_island_pier()
	if not near or (not town.mainland and at.z>98):
		if body.trail_boundary==constrain: body.trail_boundary = Callable()
		if _upper: _cross(false)
		if ridge: ridge.hide()
		if ridge and (at.x<18 or at.z<0 or at.z>110):
			ridge.queue_free()
			ridge = null
		_clear_approach()
		_release_park()
		return
	_prepare_trail()
	ridge.show()
	ridge.stream(at)
	if not town.mainland and at.x>68 and absf(at.z-51)<10 and not body.trail_boundary.is_valid():
		body.trail_boundary = constrain
	elif at.x<75 and body.trail_boundary==constrain:
		body.trail_boundary = Callable()
	if town.mainland:
		var on_ridge: bool = at.x>200 and ((at-ridge.closest(at))*Vector3(1,0,1)).length()<13. and not town._in_forest()
		if on_ridge!=_upper: _cross(on_ridge)
	elif at.x>207 and not _upper: _cross(true)
	elif at.x<195 and _upper: _cross(false)
	if at.x<90 and not _approach.is_empty():
		_clear_approach()
	if at.x>240 and not _course:
		_course = load(Link.PARK)
		_clear_approach()
	elif not _course and at.x>105 and body.velocity.x>0:
		_stage_approach(at.x)
	elif at.x>254 and not park:
		# Spread resource loading, scene attachment and first draw over the climb.
		_prepare_park(true)
	elif at.x>271 and park and not park.visible:
		park.show()
	elif at.x>281 and park and not campus:
		_prepare_campus()
	elif at.x<224:
		_release_park()
	elif park:
		# The parked region cannot process itself until deck entry.
		park.prepare_ground_step()
	if park and town.flight_gear and town.flight_gear.flying and at.z<62. and absf(at.x-DOOR.x)<10. and at.y>DOOR.y:
		var flight := Transfer.new()
		flight.from_town(town)
		_enter(false,flight)
		return
	if park and absf(at.x-DOOR.x)<1.95 and absf(at.y-DOOR.y)<.4 and at.z>DOOR.z-2. and at.z<DOOR.z+.55 and body.is_on_floor() and not town._world_input_blocked():
		_enter(false)

func _cross(upper: bool) -> void:
	_upper = upper
	session.cross_skyhill(town,frame if upper else null)

func constrain(previous: Vector3, next: Vector3, bounds: Vector2) -> Vector3:
	# Enter on foot through the signed path. Keep the old Town boundary elsewhere.
	if previous.x<=bounds.x and (absf(next.z-52.)>3. or town.vehicles.is_driving() or (town.town_flight and town.town_flight.active())):
		return Vector3(clampf(next.x,-bounds.x,bounds.x),next.y,clampf(next.z,-bounds.y,bounds.y))
	if next.x<bounds.x or not ridge: return next
	var mid: Vector3 = ridge.closest(next)
	# A licensed pack has room to bank above the ridge. The corridor
	# narrows to the trail as the pilot descends to a walking surface.
	var radius := 1.87
	if town.flight_gear and town.flight_gear.flying:
		radius += 7.8*smoothstep(.15,4.5,next.y-mid.y)
	var offset := ((next-mid)*Vector3(1,0,1)).limit_length(radius)
	if next.y<mid.y-.65: next.y = mid.y+.08
	return Vector3(mid.x+offset.x,next.y,mid.z+offset.z)

# Web loads a scene synchronously. Resolve the park's heavy script preloads
# first, then its authored dependencies, at most one load per walking frame.
# The normal scene load still handles shortcuts, fast travel and new content.
func _stage_approach(x: float) -> void:
	if _approach.is_empty():
		for file in ["flight_camera", "personal_terrain", "flight_atmosphere", "flight_goals", "flight_instructor", "license_celebration"]:
			_approach.append("res://game/skyhill/%s.gd" % file)
		_approach.append("res://game/jetpack/ride.gd")
		for dependency in ResourceLoader.get_dependencies(Link.PARK):
			# Godot may report uid::type::fallback or a plain path.
			_approach.append(dependency.get_slice("::", dependency.get_slice_count("::") - 1))
	while _next_load < _approach.size() and x >= 105. + 122. * _next_load / _approach.size():
		var path := _approach[_next_load]
		_next_load += 1
		if path.is_empty() or ResourceLoader.has_cached(path): continue
		var resource := load(path)
		if resource: _held.append(resource)
		break

func _clear_approach() -> void:
	_held.clear()
	_approach.clear()
	_next_load = 0

func _prepare_park(hidden := false) -> void:
	if park: return
	if not _course:
		_course = load(Link.PARK)
		_clear_approach()
	if not _course: return
	park = _course.instantiate()
	park.shared_route = self
	park.process_mode = Node.PROCESS_MODE_DISABLED
	# Neither the alternate sky nor the scene's lens ever enters the tree.
	for key in ["WorldEnvironment","Sun","Camera3D","Scenery/DeckRail1","Scenery/DeckRail2"]:
		park.get_node(key).free()
	park.get_node("HUD").hide()
	park.visible = not hidden
	frame.add_child(park)
	park.open_trail_gate()

func _prepare_campus() -> void:
	if campus: return
	campus = load("res://game/jetpack/shared_campus.gd").new()
	campus.name = "AcademyRidge"
	var lower: Vector3 = frame.to_local(park.walker.get_parent().to_global(park.ACADEMY_STOP))
	campus.position = lower + campus.SPAN - campus.STATION
	frame.add_child(campus)
	line_host = Node3D.new()
	line_host.name = "SkyhillCable"
	line_host.position = lower
	frame.add_child(line_host)
	park._academy_ride.seamless = true
	park._academy_ride.setup(line_host,Vector3.ZERO,campus.SPAN,"TO JETPACK ACADEMY","JETPACK ACADEMY",true)

func _release_campus() -> void:
	if not campus: return
	line_host.free()
	line_host = null
	campus.free()
	campus = null

func _release_park() -> void:
	_release_campus()
	if park:
		park.hide()
		park.queue_free()
		park = null
	_course = null
	_school = null

func shortcut() -> void:
	if _visiting: return
	_prepare_trail()
	ridge.show()
	_prepare_park()
	if park: _enter(true)

func _arrival() -> Dictionary:
	return {"avatar":town.arena_avatar.get_meta("avatar_id",""),"style":town.arena_avatar.get_meta("style","-----"),"town":true}

func _enter(shortcut_entry: bool, flight: Transfer = null) -> void:
	_prepare_campus()
	_visiting = true
	var lens: Camera3D = town.camera
	for key in ["fov","near","far","h_offset","v_offset"]:
		_camera[key] = lens.get(key)
	town._reset_input_context()
	town.player.velocity = Vector3.ZERO
	town.set_zone_modal(true)
	if town.town_progress: town.town_progress._sync_marker()
	session.park_deck_binding()
	_prior_process = town.process_mode
	town.process_mode = Node.PROCESS_MODE_DISABLED
	for child in town.get_children():
		if child==town.shared_world: continue
		if (child is Node3D or child is CanvasLayer or child is CanvasItem) and child.visible:
			_hidden.append(child)
			child.hide()
	_activate_park(false)
	if flight and park._own_pack:
		flight.to_park(park)
	elif not shortcut_entry:
		park.walker.global_position = Vector3(town.player.global_position.x,DOOR.y+.04,DOOR.z-.32)
		park.walker.reset_physics_interpolation()
		park._camera_pose(1.)
	town.camera.reset_physics_interpolation()

func _activate_park(from_school: bool) -> void:
	town.camera.fov = 71.
	town.camera.near = .14
	town.camera.far = 625.
	park.show()
	park.process_mode = Node.PROCESS_MODE_INHERIT
	park.hud.show()
	if park._license:
		park.resume_visit(from_school)
	else:
		park.begin_visit(_arrival(),false)
	_returning = false

func leave(shortcut_exit: bool) -> void:
	if _returning: return
	_returning = true
	_finish_leave.call_deferred(shortcut_exit)

func _finish_leave(shortcut_exit: bool, flight: Transfer = null) -> void:
	var feet: Vector3 = park.walker.global_position
	park.pause_visit(false)
	session.resume_deck_binding()
	town.process_mode = _prior_process
	for item in _hidden:
		if is_instance_valid(item): item.show()
	_hidden.clear()
	town.set_zone_modal(false)
	if town.town_progress: town.town_progress._sync_marker()
	var body: CharacterBody3D = town.player
	if shortcut_exit:
		var marker: Marker3D = town.get_node("TownLayout/SkyhillTrailhead/TownReturn")
		body.global_position = marker.global_position
		town.look_yaw = marker.global_rotation.y
		_cross(false)
		_release_park()
	else:
		body.global_position = Vector3(feet.x,DOOR.y+.05,DOOR.z+.9)
		town.look_yaw = PI
		if not town.mainland: body.trail_boundary = constrain
		_cross(true)
	body.rotation.y = town.look_yaw
	body.velocity = Vector3.ZERO
	body.reset_physics_interpolation()
	town._reset_input_context()
	for key in _camera: town.camera.set(key,_camera[key])
	if flight: flight.to_town(town)
	else: town._update_camera(1.)
	town.camera.reset_physics_interpolation()
	_visiting = false
	_returning = false

func prepare_academy() -> void:
	if not _school: _school = load(ACADEMY)

func to_academy(fly_in: bool) -> void:
	prepare_academy()
	if not _school:
		park._crossing_academy = false
		park._academy_ride.cancel()
		park._on_deck()
		return
	academy = _school.instantiate()
	academy.shared_route = self
	academy.visit = _arrival()
	academy.visit.fly_in = fly_in
	academy.visit.cable_car = not fly_in
	academy.visit.feet = campus.to_local(park.walker.global_position)
	for key in ["WorldEnvironment","Sun","Grounds","Summits"]: academy.get_node(key).free()
	for rotor in academy.get_node("Turbines").get_children(): rotor.free()
	academy.position = campus.position
	academy.ride = park._academy_ride
	park.pause_visit(true)
	town.camera.h_offset = 0.
	town.camera.near = .05
	frame.add_child(academy)

func continue_free_flight() -> void:
	if _returning: return
	_returning = true
	var flight := Transfer.new()
	flight.from_school(academy)
	from_academy.call_deferred(flight)

func from_academy(flight: Transfer = null) -> void:
	academy.free()
	academy = null
	park._academy_ride.dock(false)
	_activate_park(true)
	if flight: flight.to_park(park)
