extends Node3D
const CATALOG = preload("res://game/pets/catalog.gd")
const BODY_RADIUS := .325
const ROOM_STRIDE := 12.
const WORK_PER_TICK := 12
const SPAWN_PER_TICK := 4
const SIDE := 1.13
const BEHIND := .47
var _rooms := 0
var _player: Node3D
var _inside: Dictionary = {}
var _insert_order: Array[String] = []
var _queued: Array[Dictionary] = []
var _state: Dictionary = {}
var _elapsed := 0.
var _index := 0
var _outside: Node3D
var _outside_kind := ""
var _trail: Array[Vector3] = []
var _last_origin := Vector3.ZERO
var _heading := Vector3.FORWARD
var _speed := 0.0
var _player_speed := 0.0
var _rest_time := 0.0
var _blocked_time := 0.0
var _exclude: Array[RID] = []
var _rng := RandomNumberGenerator.new()
var _probe := SphereShape3D.new()

func configure(player: Node3D, room_count: int) -> void:
	_player = player
	_rooms = room_count
	_probe.radius = BODY_RADIUS
	if player is CollisionObject3D:
		_exclude = [player.get_rid()]
	_rng.randomize()

func synchronize(next: Dictionary) -> void:
	if _state==next: return
	_state = next.duplicate(true)
	if _rooms<=0:
		var kind := CATALOG.active_species(next)
		if kind==_outside_kind: return
		if is_instance_valid(_outside): _outside.queue_free()
		_outside = CATALOG.make(kind)
		_outside_kind = kind
		if _outside!=null:
			_outside.name="OutdoorCompanion"
			add_child(_outside)
			# Remote player views are parented to moving, turning snapshot nodes.
			_outside.top_level = true
			_outside.hide()
		return
	var wanted: Dictionary = {}
	for row: Dictionary in next.get("owned",[]):
		if row.species in CATALOG.SPECIES:
			wanted[String(row.id)]=String(row.species)
	for id: String in _inside.keys():
		if wanted.get(id) == _inside[id].kind: continue
		var obsolete: Node3D = _inside[id].node
		obsolete.queue_free()
		_inside.erase(id)
		_insert_order.erase(id)
	_queued.clear()
	for id: String in wanted:
		if not _inside.has(id): _queued.append({"id":id,"kind":wanted[id]})

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player): return
	if _rooms<=0:
		_follow(delta)
		return
	_elapsed += delta
	for i in range(mini(SPAWN_PER_TICK,_queued.size())):
		var next: Dictionary = _queued.pop_back()
		_add_indoor(next.id,next.kind)
	for i in range(mini(WORK_PER_TICK,_insert_order.size())):
		_index %= _insert_order.size()
		var row: Dictionary = _inside[_insert_order[_index]]
		_index += 1
		_roam(row,clampf(_elapsed-float(row.last),delta,.18))
		row.last = _elapsed

func _add_indoor(id: String, species: String) -> void:
	var node := CATALOG.make(species)
	if node==null: return
	var home_room := int(hash(id)&0x7fffffff)%_rooms
	var at := Vector3.ZERO
	for i in range(24):
		at = _random_floor(home_room)
		if _safe_fraction(at,Vector3.ZERO)>=.99: break
	if _safe_fraction(at,Vector3.ZERO)<.99:
		_queued.push_front({"id":id,"kind":species})
		node.free()
		return
	node.name = "IndoorPet"
	add_child(node)
	node.global_position = at
	var row := {"node":node,"kind":species,"room":home_room,"goal":_random_floor(home_room),"last":_elapsed,"pause":_rng.randf_range(.2,1.8),"speed":0.0}
	_inside[id]=row
	_insert_order.append(id)

func _random_floor(room_number: int) -> Vector3:
	return Vector3(float(room_number)*ROOM_STRIDE+_rng.randf_range(-5.4,5.4),.025,_rng.randf_range(-4.35,4.35))

func _roam(row: Dictionary,delta: float) -> void:
	var pet: Node3D = row.node
	row.pause = maxf(0.,float(row.pause)-delta)
	if row.pause>0.:
		CATALOG.animate(pet,0.0)
		return
	var move := Vector3(row.goal)-pet.global_position
	move.y = 0.
	if move.length_squared() < .045:
		row.goal = _random_floor(row.room)
		row.pause = _rng.randf_range(.35,2.1)
		row.speed = 0.0
		CATALOG.animate(pet,0.0)
		return
	var direction := move.normalized()
	var yaw := atan2(direction.x,direction.z)
	pet.rotation.y = rotate_toward(pet.rotation.y,yaw,6.0*delta)
	var pace := minf(1.3,move.length()*2.6)*maxf(0.0,cos(yaw-pet.rotation.y))
	row.speed = move_toward(row.speed,pace,4.0*delta)
	var step := direction*minf(move.length(),row.speed*delta)
	var safe := _safe_fraction(pet.global_position,step)
	if safe<.9:
		row.goal = _random_floor(row.room)
		row.pause = _rng.randf_range(.13,.55)
		row.speed = 0.0
		CATALOG.animate(pet,0.0)
		return
	pet.global_position += safe*step
	CATALOG.animate(pet,safe*step.length()/delta)

func _safe_fraction(at: Vector3, step: Vector3) -> float:
	var test := PhysicsShapeQueryParameters3D.new()
	test.shape = _probe
	test.transform = Transform3D(Basis.IDENTITY,at+Vector3.UP*.385)
	test.collision_mask = 1
	if _rooms <= 0: test.exclude = _exclude
	var space := get_world_3d().direct_space_state
	if step.is_zero_approx():
		return 1.0 if space.intersect_shape(test,1).is_empty() else 0.
	test.motion = step
	var hits := space.cast_motion(test)
	return 0. if hits.is_empty() else hits[0]

func following() -> bool:
	return is_instance_valid(_outside) and _outside.is_visible_in_tree()

func _follow(delta: float) -> void:
	if not is_instance_valid(_outside): return
	if not visible:
		_outside.hide()
		return
	var origin := _player.global_position
	var offset := _flat(origin - _outside.global_position)
	if not _outside.visible or origin.distance_to(_last_origin) > 6.0 or offset.length() > 14.0:
		_place_near(origin)
		return

	# Use displacement, including interpolated online players. Looking around
	# in place shouldn't send a resting companion circling its owner.
	var travel := _flat(origin - _last_origin)
	_player_speed = lerpf(_player_speed,minf(travel.length()/delta,9.0),1.0-exp(-12.0*delta))
	_last_origin = origin
	if travel.length() > .001:
		var turn := _heading.signed_angle_to(travel.normalized(),Vector3.UP)
		_heading = _heading.rotated(Vector3.UP,clampf(turn,-travel.length()*2.4,travel.length()*2.4))
	if _flat(origin - _trail.back()).length() >= .24:
		_trail.append(origin)
		if _trail.size() > 52: _trail.pop_front()

	var toward := _steer(origin)
	var gap := toward.length()
	if gap < (.31 if _rest_time > 0.0 else .12) and offset.length() > .75:
		_speed = 0.0
		_rest_time += delta
		_blocked_time = 0.0
		if _rest_time > .4:
			_face(offset,2.6*delta)
		CATALOG.animate(_outside,0.0)
		return
	_rest_time = 0.0
	_face(toward,11.0*delta)
	# Slow down during tight turns. Ease into a walk as the player stops.
	var alignment := maxf(0.0,_outside.basis.z.normalized().dot(toward.normalized()))
	var desired := minf(11.5,gap*5.0+_player_speed*.72)*alignment
	_speed = move_toward(_speed,desired,(33.0 if desired>_speed else 38.0)*delta)
	var step := toward.normalized()*minf(gap,_speed*delta)
	var progress := _advance(step)
	CATALOG.animate(_outside,progress/delta)
	if progress > .001:
		_blocked_time = 0.0
	else:
		_blocked_time += delta
		if _blocked_time > 1.2 and offset.length() > 2.7:
			_place_near(origin)

func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x,0,v.z)

func _face(direction: Vector3, turn: float) -> void:
	if direction.length_squared() < .0001: return
	_outside.rotation.y = rotate_toward(_outside.rotation.y,atan2(direction.x,direction.z),turn)

func _steer(origin: Vector3) -> Vector3:
	var at := _outside.global_position
	var owner := _flat(origin-at)
	var behind := owner - _heading*.98
	var slot := owner - _heading*BEHIND + _heading.cross(Vector3.UP)*SIDE
	# On a reversal walk around the owner's feet instead of through them.
	var closest := Geometry3D.get_closest_point_to_segment(owner,Vector3.ZERO,slot)
	if closest.distance_squared_to(owner) < .55*.55:
		var side := slot.cross(Vector3.UP).normalized()
		if side.dot(owner) > 0: side = -side
		slot = owner + side*.90
	# Try the outside shoulder, then tuck into the player's path in tight
	# spaces. A short history supplies waypoints around blind corners.
	if _safe_fraction(at,slot) >= .99: return slot
	if _safe_fraction(at,behind) >= .99: return behind
	for i in range(_trail.size()-1,-1,-1):
		var step := _flat(_trail[i]-at)
		if step.length_squared() < .04: break
		if _safe_fraction(at,step) >= .99: return step
	return slot

func _advance(step: Vector3) -> float:
	if step.is_zero_approx(): return 0.0
	var at := _outside.global_position
	var next := at + step*_safe_fraction(at,step)
	var floor_y: Variant = _floor(next)
	if floor_y == null or absf(float(floor_y)-at.y) > .41: return 0.0
	next.y = floor_y
	_outside.global_position = next
	return _flat(next-at).length()

func _place_near(origin: Vector3) -> void:
	_heading = _flat(-_player.global_basis.z).normalized()
	_last_origin = origin
	_speed = 0.0
	_player_speed = 0.0
	_blocked_time = 0.0
	_rest_time = 0.0
	_trail.assign([origin])
	_outside.hide()
	for angle in [atan2(SIDE,BEHIND),-atan2(SIDE,BEHIND),0.0,1.57,-1.57,PI]:
		var step := -_heading.rotated(Vector3.UP,angle)*Vector2(SIDE,BEHIND).length()
		var at := origin + step
		var floor_y: Variant = _floor(at)
		if floor_y == null or _safe_fraction(origin,step) < .99: continue
		at.y = floor_y
		if _safe_fraction(at,Vector3.ZERO) < .99: continue
		_outside.global_position = at
		_face(-step,PI)
		CATALOG.animate(_outside,0.0)
		_outside.show()
		return

func _floor(at: Vector3) -> Variant:
	var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.48,at-Vector3.UP*2.1,1,_exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return null if hit.is_empty() or Vector3(hit.normal).y<.62 else Vector3(hit.position).y+.008
