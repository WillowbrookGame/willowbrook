extends Node3D
## Owns the northern walk, never a second player or a second network binding.
const LANE = preload("res://game/airfield/lane.gd")
const WALK_FAR := 105.
const ROOT := "res://game/airfield/"
const DEPOT := Vector3(-20.4,0,23.4)
const ORIGIN := Vector3(11,.055,-LANE.LENGTH-34.)
const PLANTS := ["cherry","daisies","fence"]
# As with the Woods, prepare the script during initial setup. Its aircraft
# models belong to the instance, so the Green retains no spare flight kit.
const FIELD = preload("res://game/airfield/airfield.gd")
const CODE := ["scenery.gd","airfield.tscn"]
# Warm the larger resources individually before PackedScene resolves them.
const PARTS := ["strip","hangar","tower","sock","pole","paints","isle_0","courier_1","courier_2",
	"halo","parcel","mail","light","isle_1","isle_2","lodge","mill","blades","bumble","skipper",
	"mittens","bullseye","sail","balloon","rainbow","rocks","peaks","cloud","ripples","spruce"]
var town
var field: FIELD
var lane: LANE
var inside := false
var failed := false
var _previous_far := 0.
var _depot: Node3D
var _gate: Vector3
var _original: Vector3
var _cache: Array[Resource] = []
var _step := 0
var _ready_to_walk := false


func setup(host: Node3D) -> void:
	town = host
	_gate = town.get_node("AirMail").global_position
	global_position = _gate
	_depot = town.get_node("DashDepot")
	_original = _depot.global_position
	_depot.global_position = _gate+ORIGIN+DEPOT
	_depot.hide()
	town.get_node("BalloonFestival").airfield_backdrop.hide()
	var hills = town.get_node("TownLayout/TownScenery/Hills")
	for key in ["Skyline09","Skyline10","FarSkyline14"]:
		var hill = hills.get_node_or_null(key)
		if hill: hill.hide()
	lane = LANE.new()
	add_child(lane)
	lane.build()
	# Keep the outer evergreens to frame the view from the Bank.
	lane.plant(preload("res://game/airfield/fir.glb"),"fir")
	if get_tree().has_meta("airfield_dash") and get_tree().has_meta("dash_return"):
		get_tree().remove_meta("airfield_dash")
		get_tree().remove_meta("dash_return")
		# The minigame already has a travel cover. Restore the walk before
		# handing back input, including collision and the signed-in zone.
		while not _ready_to_walk and not failed: _advance()
		if not failed:
			_enable_path()
			_cross(true)
		town.player.global_position = _depot.get_node("Board").global_position+Vector3(0,.12,1)
		town.restore_walking_camera(0.)


func _process(_delta: float) -> void:
	if failed: return
	var p := to_local(town.player.global_position)
	if town.mainland:
		var local := p-ORIGIN
		var outside := Vector2(maxf(0.,absf(local.x)-32.5),maxf(0.,absf(local.z)-45.5))
		if not inside and outside.length()>(78. if _step else 56.):
			if _step: _release()
			return
		if not _ready_to_walk:
			_advance()
			return
		if field.airborne(): return
		var apron := absf(local.x)<31. and absf(local.z)<44.
		var on_lane := p.z<=0. and p.z>=-LANE.LENGTH and absf(p.x-LANE.centre(-p.z))<2.3
		var enter: bool = (apron or on_lane) and p.y<5. and (inside or _walking()) and not town.indoor
		if inside!=enter: _cross(enter)
		return
	if not inside:
		if p.length()>42.:
			if _step>0: _release()
			return
		if p.length()>29. and not _step: return
	if not inside: _enable_path()
	if not _ready_to_walk: _advance()


func _advance() -> void:
	var i := _step
	_step += 1
	if i<PLANTS.size():
		var plant = load(ROOT+PLANTS[i]+".glb")
		if plant == null:
			_fail()
			return
		lane.plant(plant,PLANTS[i])
		return
	i -= PLANTS.size()
	if i<PARTS.size():
		var part = load(ROOT+PARTS[i]+".glb")
		if part == null:
			_fail()
			return
		_cache.append(part)
		return
	i -= PARTS.size()
	if i<CODE.size():
		var resource = load(ROOT+CODE[i])
		if not resource:
			_fail()
			return
		_cache.append(resource)
		return
	if i==CODE.size():
		field = _cache.back().instantiate()
		field.host_town = town
		field.position = ORIGIN
		if town.mainland: field.position.y = .008
		add_child(field)
		_depot.show()
	else:
		field.install_scenery()
		_cache.clear()
		_ready_to_walk = true


func _enable_path() -> void:
	if not town.mainland and not town.player.trail_boundary.is_valid(): town.player.trail_boundary = constrain


func _walking() -> bool:
	if town.skydive or (town.town_flight and town.town_flight.active()): return false
	if town.flight_gear and (town.flight_gear.flying or town.flight_gear.falling): return false
	if town.town_skating and town.town_skating.riding: return false
	if town.mowing and town.mowing.pushing: return false
	return not town.vehicles or not (town.vehicles.is_driving() or town.vehicles.vehicle_sitting())


func constrain(previous: Vector3, next: Vector3, bounds: Vector2) -> Vector3:
	var p := next-_gate
	var old := previous-_gate
	if not inside and p.z<=0. and old.z>0. and absf(p.x)<1.78 and _walking():
		if not _ready_to_walk:
			# A faster-than-expected arrival can still back away safely.
			return Vector3(next.x,next.y,_gate.z+.025)
		_cross(true)
	elif inside and p.z>0.:
		_cross(false)
	if not inside:
		return Vector3(clampf(next.x,-bounds.x,bounds.x),next.y,clampf(next.z,-bounds.y,bounds.y))
	var d := -p.z
	var join := LANE.LENGTH-8.
	if d<join and -old.z>=join and absf(p.x)>2.2:
		p.z = -join
	elif d<join:
		var x := LANE.centre(d)
		var width := lerpf(1.65,2.12,smoothstep(0.,4.,d))
		p.x = clampf(p.x,x-width,x+width)
		return p+_gate
	p.x = clampf(p.x,ORIGIN.x-30.1,ORIGIN.x+30.1)
	p.z = clampf(p.z,ORIGIN.z-43.9,-join)
	return p+_gate


func _cross(entering: bool) -> void:
	inside = entering
	if town.backpack:
		town.backpack.launcher.visible = not entering and town.backpack._available()
	if entering:
		_previous_far = town.camera.far
		if not town.mainland: town.camera.far = WALK_FAR
		field._fit_zone_hud(0,town._touch_layout_scale)
	else:
		field._save_visit()
		field.display.hide()
		field.recall.hide()
		if not town.mainland: town.camera.far = _previous_far
	var session = get_node_or_null("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")
	if session: session.cross_airfield(town,field if entering else null)


func _release() -> void:
	if town.player.trail_boundary == constrain: town.player.trail_boundary = Callable()
	if field:
		_depot.hide()
		field.queue_free()
		field = null
	_cache.clear()
	_step = 0
	_ready_to_walk = false
	for batch in lane.get_children():
		if batch is MultiMeshInstance3D and batch.name!="fir": batch.queue_free()


func _fail() -> void:
	failed = true
	_release()
	_depot.global_position = _original
	_depot.show()
