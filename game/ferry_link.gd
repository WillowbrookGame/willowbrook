extends Node3D
## Opt-in continuous Island. This node is the Island coordinate system.
## Keep Town's camera, player and water. Only the visible shuttle crosses.
const Dock = preload("res://game/ferry_landing.gd")
const Routes = preload("res://game/town_routes.gd")
const Ground = preload("res://game/avatars/catalog.gd").GROUND_MOTION
const SPAWN := Vector3(0,.05,34)
const STOW := Dock.BOARD_PAUSE + Dock.FOLD_SECONDS
const ROOT := "res://game/ferry_art/"

var town
var ride
var origin: Dock
var dest: Dock
var island: Dock
var strip: Node3D
var distant := MeshInstance3D.new()
var on_island := false
const LAST_STAGE := 25
const sailing := 6.5
var coast
var _old_mask := 1
var stage := 0
var costs := {}
var _frame := -1
var _ready_frame := -1
var _walk_off: Array[Vector3] = []
var _checked := false
var _end := 0.
var _start := Transform3D.IDENTITY
var _hold := 0.
var _old_boundary: Callable
var _failed := false
var _entry := Vector3.ZERO
var _body_yaw := PI
var _shore := Vector3.ZERO


func setup(host) -> void:
	town = host
	ride = town.ferry_crossing
	town.get_node("TownLayout/TownScenery/Waterfront/DistantBeachSnapshot").queue_free()
	position = Vector3(-5,0,144)
	rotation.y = PI
	distant.name = "DistantIsland"
	distant.mesh = load(ROOT+"IslandDistance.res")
	distant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(distant)


func begin() -> void:
	origin = ride.landing
	_start = origin._boat.global_transform
	_frame = -1
	_ready_frame = -1
	_checked = false
	_end = 0.
	_hold = 0.
	_failed = false
	_walk_off.clear()
	costs.clear()
	stage = 0
	_entry = town.player.global_position
	_shore = Routes.BEACH_RETURN if on_island else to_global(SPAWN)
	dest = town.get_node("TownLayout/FerryLanding") if on_island else null
	town.outdoor_pets.hide()


# The standalone Dive Shop replaces the current map. On its normal covered
# return there is no retained Town, so rebuild both shores before first draw.
func return_from_shop() -> void:
	var dock: Dock = town.get_node("TownLayout/FerryLanding")
	ride.begin(dock,town.player,town.arena_avatar)
	begin()
	_shore = to_global(town.DIVE_DOOR+Vector3(0,.06,.75))
	for i in LAST_STAGE+1:
		_prepare(true)
		if _failed:
			_abort()
			return
	dest.depart(0.,sailing)
	_complete()


func _prepare(resuming := false) -> void:
	# Multiple physics steps can share a single rendered frame.
	var frame := Engine.get_process_frames()
	if (not resuming and frame == _frame) or _ready_frame >= 0 or _failed: return
	_frame = frame
	# Pace expensive work over the crossing, never twice on one draw.
	if not resuming and not on_island and stage>=5 and ride.clock<(stage-5)*.19: return
	var start := Time.get_ticks_usec()
	var job := stage
	if on_island:
		_moor()
	else:
		match stage:
			0:
				var packed = load(ROOT+"ArrivalPier.tscn")
				if not packed:
					_failed = true
					return
				strip = packed.instantiate()
				strip.hide()
				add_child(strip)
			1:
				var beach = load(ROOT+"IslandSand.scn") as PackedScene
				if not beach:
					_failed = true
					return
				var sand := beach.instantiate()
				strip.add_child(sand)
				var net := get_node_or_null("/root/WillowbrookBrowserSession")
				if net and "world_light" in net and net.world_light.active:
					net.world_light.tint_coast(sand.get_node("Sand").material_override)
			2:
				island = Dock.new()
				strip.add_child(island)
				island.transform = strip.get_node("FerryPier").transform
				island.build("Town",town.shared_world == null)
				dest = island
				dest._boat.hide()
				dest.depart(STOW,sailing)
			3:
				var scene = load(ROOT+"Shoreline.tscn").instantiate()
				strip.add_child(scene)
				scene.get_node("Palms/Palm02").position = Vector3(-42,0,31)
				scene.get_node("Palms/Palm06").position = Vector3(46,0,31)
			4:
				coast = load("res://game/island_stream.gd").new()
				strip.add_child(coast)
				coast.town = town
				coast.pier = strip
			LAST_STAGE: _moor()
			_:
				if not coast.prepare(stage-5): _failed = true
				# Draw the foreground first. Add distant piers, cove and sky
				# in separate frames, while the ramp is still stowing.
				if stage==8 and not _failed:
					distant.hide()
					strip.show()
	costs[job] = Time.get_ticks_usec()-start
	stage += 1


func _moor() -> void:
	dest._boat.hide()
	dest.depart(STOW,sailing)
	_walk_off = dest.boarding_points(_shore)
	_walk_off.reverse()
	_walk_off.append(_shore)
	_ready_frame = Engine.get_process_frames()


func _solid() -> bool:
	if _ready_frame < 0 or Engine.get_process_frames() <= _ready_frame+1: return false
	var space := get_world_3d().direct_space_state
	for point: Vector3 in [_shore,dest.to_global(Vector3(0,0,Dock.RAMP_Z))]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP,point-Vector3.UP,1)).is_empty(): return false
	return true


func _move_to(p: Vector3, delta: float) -> bool:
	var forward: Vector3 = p-ride.foot
	if Vector2(forward.x,forward.z).length_squared()>.0001:
		_body_yaw = atan2(-forward.x,-forward.z)
	ride.foot = ride.foot.move_toward(p,delta*ride.FERRY_WALK_MPS)
	return ride.foot.is_equal_approx(p)


func advance(delta: float) -> void:
	_prepare()
	if _failed:
		_abort()
		return
	var walking := false
	if ride.segment < ride.points.size():
		if _move_to(ride.points[ride.segment],delta*1.12): ride.segment += 1
		walking = true
	elif ride.clock < STOW+sailing:
		ride.clock = minf(ride.clock+delta,STOW+sailing)
		origin.depart(minf(ride.clock,STOW),sailing)
		var t := clampf((ride.clock-STOW)/sailing,0.,1.)
		if t>.67 and not _checked:
			if not _solid():
				ride.clock = STOW+sailing*.67
				t = .67
				_hold += delta
				if _hold>1.:
					_abort()
					return
			else: _checked = true
		_sail(t)
		ride.foot = origin.deck_position()
		_body_yaw = origin._boat.global_rotation.y+PI
	elif not _walk_off.is_empty():
		ride.clock += delta
		var left: float = STOW+sailing+Dock.FOLD_SECONDS-ride.clock
		dest.depart(Dock.BOARD_PAUSE+maxf(left,0.),sailing)
		if left<=0.:
			if _move_to(_walk_off.front(),delta*1.33): _walk_off.pop_front()
			walking = true
	else:
		_end += delta
		if _end>=.30:
			_complete()
			return
	_present(delta,walking)


func _sail(t: float) -> void:
	# Follow a port turn in open water, then back into the slot. The hull
	# must clear the pier before rotating since the stern extends past the lip.
	var start := _start.origin
	var finish := dest._boat.global_position if dest else start+_start.basis*Vector3(-9.3,0,31.69)
	var span := _start.basis.inverse()*(finish-start)
	var radius := absf(span.x)*.5
	var run := span.z-7.
	# Give the turn its own time instead of whipping the stern around at full speed.
	var distance := run*smoothstep(0.,.44,t) + PI*radius*smoothstep(.44,.79,t)
	var angle := clampf((distance-run)/maxf(.01,radius),0.,PI)
	var x := radius*(cos(angle)-1.)
	var z := minf(distance,run)+radius*sin(angle)+7.*smoothstep(.79,1.,t)
	origin._boat.global_transform = _start*Transform3D(Basis(Vector3.UP,-angle),Vector3(x,0,z))


func _present(delta: float,walking: bool) -> void:
	var avatar: Node3D = town.arena_avatar
	var anim: AnimationPlayer = town.arena_animation
	var pose: Transform3D = Transform3D(Basis(Vector3.UP,_body_yaw),ride.foot)*ride.previous_avatar
	var previous := avatar.global_position
	avatar.global_transform = pose
	var clip = Ground.prepare(avatar,anim,"walk" if walking else "idle",(pose.origin-previous)/delta,delta)
	if anim.current_animation!=clip: anim.play(clip,.11)
	anim.advance(delta)
	avatar.show()
	var basis_out := origin.global_basis
	var pivot: Vector3 = ride.foot+Vector3.UP*1.5
	var shot := Transform3D(Basis.IDENTITY,pivot+basis_out*Vector3(-4.45,4.4,-7.35)).looking_at(pivot)
	var cam: Camera3D = town.camera
	if _end>0.:
		var end_basis := dest.global_basis*Basis(Vector3.RIGHT,-.115)
		var eye := Vector3.UP*1.48
		var arm := Vector3(.7,.30,3.85)
		if town.first_person: arm = Vector3(0,.11,-.12)
		var final := Transform3D(end_basis,_shore+eye+end_basis*arm)
		cam.global_transform = shot.interpolate_with(final,smoothstep(0.,.30,_end))
	else:
		cam.global_transform = cam.global_transform.interpolate_with(shot,1.-exp(-9.*delta))


func _limit(_old: Vector3, next: Vector3, _bounds: Vector2) -> Vector3:
	var p := to_local(next)
	p.z = clampf(p.z,-54.,54.)
	p.x = clampf(p.x,-56.,56.)
	return to_global(p)


func _release() -> void:
	origin._boat.global_transform = _start
	ride.restore_pose(town.player,town.arena_avatar)
	town.changing = false
	town._reset_input_context()
	town.outdoor_pets.show()


# Each dock owns a local transform for the ramp and deck. In the shared
# world only one set of shuttle art travels, even on a non-ferry arrival.
func berth(at_island: bool) -> void:
	var home: Dock = town.get_node("TownLayout/FerryLanding")
	var arrival: Dock = island if at_island else home
	var other: Dock = home if at_island else island
	if is_instance_valid(other):
		if town.shared_world:
			for part in other._boat.get_children():
				part.reparent(arrival._boat,false)
		other._boat.hide()
	arrival._boat.show()


func _complete() -> void:
	var body: CharacterBody3D = town.player
	berth(not on_island)
	_release()
	on_island = not on_island
	if on_island:
		_old_mask = body.collision_mask
		body.collision_mask = 3
		_old_boundary = body.trail_boundary
		body.trail_boundary = _limit
	else:
		body.trail_boundary = _old_boundary
		body.collision_mask = _old_mask
		coast.leave()
		coast = null
		strip.hide()
		distant.show()
		strip.queue_free()
		strip = null
		island = null
	body.global_position = _shore
	body.velocity = Vector3.ZERO
	town.look_pitch = -.115
	town.restore_walking_camera(dest.global_rotation.y)
	body.reset_physics_interpolation()
	var net = town.get_node_or_null("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")
	if net: net.cross_ferry(town,self if on_island else null)
	if on_island: coast.enter()
	if town.backpack: town.backpack.launcher.visible = not on_island and town.backpack._available()
	origin = null
	dest = null


func _abort() -> void:
	_release()
	if not on_island and strip:
		strip.hide()
		distant.show()
		strip.queue_free()
		strip = null
		island = null
	elif on_island and town.fishing_ui:
		town.fishing_ui.set_actions_suspended(false)
	town.player.global_position = _entry
	origin = null
	dest = null
