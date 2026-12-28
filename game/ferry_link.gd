extends Node3D
## Opt-in dock-to-dock test. This node is the Island coordinate system.
## Keep Town's camera, player and water. Only the visible shuttle crosses.
const Dock = preload("res://game/ferry_landing.gd")
const Routes = preload("res://game/town_routes.gd")
const Shore = preload("res://game/ferry_shore.gd")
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
var snapshot: Node3D
var on_island := false
var sailing := 3.0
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
	snapshot = town.get_node("TownLayout/TownScenery/Waterfront/DistantBeachSnapshot")
	position = Vector3(-5,0,144)
	rotation.y = PI
	if OS.has_feature("web"):
		var query: String = JavaScriptBridge.get_interface("window").location.search
		if "ferry-seconds=1.8" in query.trim_prefix("?").split("&"): sailing = 1.8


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


func _prepare() -> void:
	# Multiple physics steps can share a single rendered frame.
	var frame := Engine.get_process_frames()
	if frame == _frame or _ready_frame >= 0 or _failed: return
	_frame = frame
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
				# Cut the original sand in its native coordinates before placing it.
				var base = load(ROOT+"IslandSand.tscn").instantiate()
				var sand = base.get_node("Sand")
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color("ecc686")
				sand.material_override = mat
				town.add_child(base)
				Shore.install(sand,sand.get_node("SandBody/BoxCollision"),Shore.ISLAND_BERTH)
				base.reparent(strip,false)
			2:
				island = Dock.new()
				strip.add_child(island)
				island.transform = strip.get_node("FerryPier").transform
				island.build("Town")
				dest = island
				dest._boat.hide()
				dest.depart(STOW,sailing)
			3:
				var scene = load(ROOT+"Shoreline.tscn").instantiate()
				strip.add_child(scene)
				for i in 4:
					var palm = scene.get_node("Palms/Palm0"+str(i+1)).duplicate()
					scene.add_child(palm)
					palm.position = [Vector3(-10,0,35),Vector3(10,0,32),Vector3(-8,0,22),Vector3(12,0,19)][i]
				for i in 2:
					var seat = scene.get_node("LoungeAreas/Lounge0"+str(i+1)).duplicate()
					scene.add_child(seat)
					seat.position = Vector3(14 if i else -12,0,23)
			4: _landmark("marina_snacks/marina-snacks",Vector3(-19,0,30))
			5: _landmark("island_dive_shop/island-dive-co",Vector3(-25,0,8))
			6:
				_fence()
				snapshot.hide()
				strip.show()
			7: _moor()
	costs[job] = Time.get_ticks_usec()-start
	stage += 1


func _landmark(asset: String, at: Vector3) -> void:
	var shell = load("res://game/beach_art/"+asset+".glb").instantiate()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = .92
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mesh: MeshInstance3D in shell.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = paint
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.add_child(shell)
	shell.position = at


func _fence() -> void:
	# A visible end to this prototype's short walk.
	for pair in [[Vector3(0,0,22),Vector3.RIGHT,8],[Vector3(-8,0,22),Vector3.BACK,8],[Vector3(8,0,22),Vector3.BACK,8]]:
		for j in range(pair[2]+1):
			var pos: Vector3 = pair[0]+pair[1]*2.*j
			island._block(strip,pos+Vector3.UP*.49,Vector3(.16,.98,.16),Dock.TIMBER)
			island._block(strip,pos+Vector3.UP,Vector3(.19,.12,.19),Dock.CREAM)
			if j<pair[2]:
				island._block(strip,pos+pair[1]+Vector3.UP*.7,Vector3.ONE*.085+pair[1]*2.,Dock.TIMBER)
	island._block(strip,Vector3(0,1.22,22),Vector3(3.8,.78,.12),Dock.TEAL)
	island._label(strip,Vector3(0,1.36,22.08),"ISLAND PIER",.007,0)
	island._label(strip,Vector3(0,1.06,22.08),"Ferry preview  •  Turn back here",.0038,0)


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
		if _move_to(ride.points[ride.segment],delta*1.34): ride.segment += 1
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
			if _move_to(_walk_off.front(),delta*2.): _walk_off.pop_front()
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
	var finish := dest._boat.global_position if dest else start+_start.basis.z*31.69
	var span := _start.basis.inverse()*(finish-start)
	var radius := absf(span.x)*.5
	var run := span.z-7.
	var length := run+PI*radius
	var distance := length*smoothstep(0.,.79,t)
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
	p.z = clampf(p.z,22.48,46.1)
	var edge := 7.62 if p.z<38.8 else 2.38
	var ramp := p.z>41.15 and p.z<42.7
	p.x = clampf(p.x,-edge,3.12 if ramp else edge)
	if p.y<-.28: p = SPAWN
	return to_global(p)


func _release() -> void:
	origin._boat.global_transform = _start
	ride.restore_pose(town.player,town.arena_avatar)
	town.changing = false
	town._reset_input_context()
	town.outdoor_pets.show()


func _complete() -> void:
	var body: CharacterBody3D = town.player
	dest._boat.show()
	origin._boat.hide()
	_release()
	on_island = not on_island
	if on_island:
		_old_boundary = body.trail_boundary
		body.trail_boundary = _limit
	else:
		body.trail_boundary = _old_boundary
		snapshot.show()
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
	if town.backpack: town.backpack.launcher.visible = not on_island
	origin = null
	dest = null


func _abort() -> void:
	_release()
	if not on_island and strip:
		strip.queue_free()
		strip = null
		island = null
		snapshot.show()
	town.player.global_position = _entry
	origin = null
	dest = null
