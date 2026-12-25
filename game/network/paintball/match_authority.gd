extends Node3D
## Authoritative virtual match. No account persistence/open sockets or user-facing HUD.
const SIGHT = preload("res://game/paintball_sight.gd")
const YARD_SCENE = preload("res://game/warehouse_yard.tscn")
const RULES = preload("res://game/match_rules.gd")
const PLAYER = preload("res://game/player.gd")
const YARD = preload("res://game/warehouse_yard.gd")
const AVATARS = preload("res://game/avatars/catalog.gd")
const ROUND_MS := 75000
const TARGET_POINTS := 12
const COUNTDOWN_MS := 1950
const TAG_IMMUNITY_MS := 2200
const HOLD_MS := 20000
const LOAD_MS := 12000
const PAINT_COOLDOWN_MS := 160
const INPUT_STALE_MS := 350
const BOT_NAMES := ["Pip","Scout","Sunny"]

var phase := "idle"
var deadline := 0
var countdown_until := 0
var slots: Dictionary = {}
var host_slot := ""
var rules := RULES.new()
var next_events: Array[Dictionary] = []
var arena: Node3D
var yard: YARD
var _spawns: Array[String] = []
var _room_time := 0
var _event_id := 0
var _next_bot_id := 0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	# Share only the yard; the client scene owns its own HUD, camera and exit.
	arena = Node3D.new()
	arena.name = "PaintballArena"
	yard = YARD_SCENE.instantiate() as YARD
	arena.add_child(yard)
	add_child(arena)
	var exit_collision := StaticBody3D.new()
	var mask := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.65,3,.24)
	mask.shape = shape
	exit_collision.position = yard.town_exit+Vector3(0,1.5,.34)
	exit_collision.add_child(mask)
	arena.add_child(exit_collision)

func open(humans: Array, host: String, now: int) -> bool:
	# An unimported project can still load the scene markers and start Godot.
	# Don't admit players if the solid yard never loaded.
	if not yard.has_arena_floor:
		push_error("Online Paintball requires an imported Warehouse Yard collision floor.")
		return false
	if phase != "idle" or humans.size()<2 or humans.size()>4:
		return false
	var seen := {}
	for row: Variant in humans:
		if not row is Dictionary or not row.get("slot") is String or not row.get("alias") is String:
			return false
		if row.slot.is_empty() or row.slot.length()>24 or row.slot.begins_with("npc_") or row.alias.is_empty() or row.alias.length()>32 or seen.has(row.slot):
			return false
		seen[row.slot] = true
	if not seen.has(host):
		return false
	host_slot = host
	_room_time = now
	_rng.randomize()
	rules.round_length = float(ROUND_MS) / 1000.0
	rules.target_points = TARGET_POINTS
	for row: Dictionary in humans:
		_add_slot(row.slot,row.alias,false,AVATARS.sanitize(row.get("avatar",AVATARS.DEFAULT)))
	_fill_bots()
	phase = "loading"
	deadline = now+LOAD_MS
	return true

func _pick_bot_avatar(used_avatars: Dictionary) -> String:
	var pool: Array[String] = []
	for id: String in AVATARS.MODELS.keys():
		if not used_avatars.has(id):
			pool.append(id)
	if pool.is_empty():
		return AVATARS.DEFAULT
	return pool[_rng.randi_range(0, pool.size() - 1)]

func _add_slot(id: String, alias: String, bot: bool, avatar_id := AVATARS.DEFAULT) -> void:
	var body := PLAYER.new()
	body.arena_movement = true
	body.floor_snap_length = .47
	body.collision_layer = 0
	body.collision_mask = 7
	body.world_bounds = YARD.WORLD_BOUNDS
	var shape := CapsuleShape3D.new()
	shape.radius = .31
	shape.height = 1.55
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = .79
	body.add_child(collider)
	arena.add_child(body)
	body.set_physics_process(false)
	var idx := _spawns.size()
	_spawns.append(id)
	body.position = yard.match_spawns[idx]
	var strafe := 1.0 if idx % 2 == 1 else -1.0
	slots[id] = {"id":id,"alias":alias,"bot":bot,"avatar":avatar_id,"body":body,"connected":true,"ready":bot,"hold":0,"retired":false,"last_input":-1,"last_at":-1,"axis":Vector2.ZERO,"pitch":0.0,"jump":false,"paint":false,"next_paint":0,"immune_until":0,"flee_at":0,"flee_from":Vector3.ZERO,"strafe_dir":strafe,"route":idx*3,"ticks_blocked":0}
	rules.points[id] = 0
	rules.totals[id] = 0

func _fill_bots() -> void:
	var used := {}
	var used_avatars := {}
	for id: String in _spawns:
		used_avatars[slots[id].avatar]=true
		if slots[id].bot: used[slots[id].alias]=true
	while _spawns.size()<4:
		for bot_alias: String in BOT_NAMES:
			if not used.has(bot_alias):
				_next_bot_id += 1
				var avatar_id := _pick_bot_avatar(used_avatars)
				_add_slot("npc_%d" % _next_bot_id,bot_alias,true,avatar_id)
				used[bot_alias]=true
				used_avatars[avatar_id]=true
				break

func ready_slot(id: String, now: int) -> bool:
	var s: Dictionary = slots.get(id,{})
	if phase!="loading" or now>=deadline or s.is_empty() or s.bot or not s.connected:
		return false
	s.ready=true
	for current: String in _spawns:
		if not slots[current].ready or not slots[current].connected:
			return true
	_begin_round(now)
	return true

func _begin_round(now: int) -> void:
	if not rules.start_round():
		return
	phase="playing"
	countdown_until=now+COUNTDOWN_MS
	deadline=countdown_until+ROUND_MS
	for i in _spawns.size():
		var s: Dictionary=slots[_spawns[i]]
		var body: PLAYER=s.body
		body.position=yard.match_spawns[i]
		body.velocity=Vector3.ZERO
		body.touch_motion=Vector2.ZERO
		body.movement_locked=true
		body.movement_locked=false
		body.rotation.y=yard.spawn_yaw(body.position)
		s.pitch=-0.043
		body.collision_layer=4 if s.connected else 0
		s.axis=Vector2.ZERO
		s.paint=false
		s.jump=false
		s.immune_until=0
		s.following=""
		s.turn_until=0
		s.walk_check=0
		s.last_tag=""
		s.return_at=0
		s.flee_at=0
		s.route=yard.FIRST_ROUTE[i]
		s.ticks_blocked=0
		s.next_paint=countdown_until+(1000+i*200 if s.bot else 0)
	_emit("round",{"round":rules.round_number})

func next_round(id: String, now: int) -> bool:
	if phase!="between" or id!=host_slot or not _can_play(id):
		return false
	for s: Dictionary in slots.values():
		if not s.bot and not s.connected and not s.retired and s.hold>now:
			return false
	for id_now: String in _spawns.duplicate():
		if not slots[id_now].connected:
			_retire(slots[id_now])
	_fill_bots()
	_begin_round(now)
	return true

func _can_play(id: String) -> bool:
	var s: Dictionary=slots.get(id,{})
	return not s.is_empty() and not s.bot and s.connected and not s.retired

func input(id: String, frame: Dictionary, now: int) -> bool:
	if phase!="playing" or now>=deadline or not _can_play(id):
		return false
	if frame.size()!=7 or frame.get("jump") is not bool or frame.get("paint") is not bool:
		return false
	for k in ["sequence","x","z","yaw","pitch"]:
		if not (frame.get(k) is float or frame.get(k) is int) or not is_finite(float(frame[k])):
			return false
	var s: Dictionary=slots[id]
	var seq := int(frame.sequence)
	var at := Vector2(float(frame.x),float(frame.z))
	if float(seq)!=float(frame.sequence) or seq<=int(s.last_input) or seq>2147483647 or absf(at.x)>1.0 or absf(at.y)>1.0 or absf(float(frame.yaw))>PI or absf(float(frame.pitch))>1.1:
		return false
	s.last_input=seq
	s.last_at=now
	s.axis=at.limit_length()
	s.pitch=frame.pitch
	s.body.rotation.y=float(frame.yaw)
	s.jump=s.jump or frame.jump
	s.paint=s.paint or frame.paint
	return true

func disconnect_player(id: String, now: int) -> void:
	if not _can_play(id): return
	var s: Dictionary=slots[id]
	s.connected=false
	s.hold=now+HOLD_MS
	s.body.collision_layer=0
	s.body.velocity=Vector3.ZERO
	s.axis=Vector2.ZERO
	s.paint=false
	s.jump=false
	_choose_host()

func reconnect(id: String, now: int) -> bool:
	var s: Dictionary=slots.get(id,{})
	if s.is_empty() or s.bot or s.connected or s.retired or now>=int(s.hold) or phase in ["abandoned","finished"]:
		return false
	s.connected=true
	s.hold=0
	s.body.collision_layer=4 if phase=="playing" else 0
	s.last_input=-1
	s.last_at=-1
	_choose_host()
	return true

func leave(id: String) -> Dictionary:
	var s: Dictionary=slots.get(id,{})
	if s.is_empty() or s.bot or s.retired:
		return {"ok":false}
	_retire(s)
	_choose_host()
	_check_abandon()
	return {"ok":true,"returnTown":true}

func _retire(s: Dictionary) -> void:
	s.connected=false
	s.hold=0
	s.retired=true
	s.body.collision_layer=0
	s.body.velocity=Vector3.ZERO
	_spawns.erase(s.id)

func _choose_host() -> void:
	if _can_play(host_slot): return
	host_slot=""
	for id: String in _spawns:
		if _can_play(id):
			host_slot=id
			return

func _check_abandon() -> void:
	if phase not in ["loading","playing","between"]: return
	var remaining := 0
	for id: String in _spawns:
		if not slots[id].bot and not slots[id].retired:
			remaining+=1
	if remaining>0 and (phase!="loading" or remaining>=2): return
	phase="abandoned"
	_emit("abandoned",{"message":"Not enough players are still in this match."})

func step(delta: float, now: int) -> void:
	if phase in ["idle","abandoned","finished"] or now<_room_time:
		return
	_room_time=now
	for id: String in _spawns.duplicate():
		var s: Dictionary=slots[id]
		if not s.bot and not s.connected and now>=int(s.hold):
			_retire(s)
	_check_abandon()
	if phase=="loading" and now>=deadline:
		phase="abandoned"
		_emit("abandoned",{"message":"The arena did not finish loading. Return to Town and try again."})
	if phase!="playing": return
	if now<countdown_until:
		rules.remaining=float(ROUND_MS)/1000.
		for id: String in _spawns:
			var s: Dictionary=slots[id]
			s.jump=false
			s.paint=false
		return
	if now>=deadline:
		_finish_round()
		return
	rules.remaining=float(deadline-now)/1000.
	if host_slot.is_empty(): return
	var dt := clampf(delta,0.0,.05)
	if dt<=0.0: return
	for id: String in _spawns:
		var s: Dictionary=slots[id]
		if not s.connected: continue
		var body: PLAYER=s.body
		if s.bot:
			_bot(s,dt,now)
		else:
			var fresh: bool=now-int(s.last_at)<=INPUT_STALE_MS
			body.touch_motion=s.axis if fresh else Vector2.ZERO
			if fresh and s.jump: body.request_jump()
			body._physics_process(dt)
			if fresh and s.paint and now>=int(s.next_paint):
				var aim := (Basis(Vector3.UP,body.rotation.y)*Basis(Vector3.RIGHT,float(s.pitch)))*Vector3.FORWARD
				_tag_ray(s,aim,now)
			s.jump=false
			s.paint=false
		if phase!="playing":
			return

func _finish_round() -> void:
	if rules.phase==RULES.Phase.PLAYING:
		rules.tick(rules.remaining)
	phase="finished" if rules.phase==RULES.Phase.FINISHED else "between"
	for id: String in _spawns:
		slots[id].body.collision_layer=0
		slots[id].body.velocity=Vector3.ZERO
	_emit("results",{"round":rules.round_number,"rankings":_rank(phase=="finished")})

func _flee_waypoint(s: Dictionary, away_from: Vector3) -> void:
	var body: PLAYER=s.body
	s.route=yard.open_route(body.position,s.route,_rng,away_from)
	s.ticks_blocked=0

func _bot(s: Dictionary, dt: float, now: int) -> void:
	var body: PLAYER=s.body
	if int(s.flee_at)>0 and now>=int(s.flee_at):
		s.flee_at=0
		_flee_waypoint(s,s.flee_from)
	var goal: Vector3=yard.bot_waypoints[int(s.route)%yard.bot_waypoints.size()]
	var offset:=goal-body.position
	offset.y=0
	# A bot bobbing against the corner of a box can have nonzero velocity
	# every frame while making no progress along the lane.
	if now>=s.walk_check:
		if s.walk_check>0 and body.position.distance_squared_to(s.walk_start)<0.36:
			s.ticks_blocked=49
		s.walk_start=body.position
		s.walk_check=now+1650
	if offset.length_squared()<1.2 or int(s.ticks_blocked)>48:
		s.route=yard.open_route(body.position,s.route,_rng)
		s.ticks_blocked=0
		s.strafe_dir=-float(s.strafe_dir)
	var nearest: PLAYER
	var other: String
	var best:=15.0
	for id: String in _spawns:
		var candidate: Dictionary=slots[id]
		if candidate.id==s.id or not candidate.connected or now<int(candidate.immune_until): continue
		if candidate.id==s.last_tag and now<int(s.return_at): continue
		var target: PLAYER=candidate.body
		var distance:=body.position.distance_to(target.position)
		if distance>=best: continue
		var hit:=_ray(body,body.position+Vector3.UP*1.05,target.position+Vector3.UP*.94)
		if hit.get("collider")==target:
			best=distance
			nearest=target
			other=id
	var motion:=Vector2(0,-.57)
	var facing:=false
	if is_instance_valid(nearest):
		if s.following!=other:
			s.following=other
			s.turn_until=now+450
		var aim:=nearest.position-body.position-Vector3.UP*.08
		s.pitch=atan2(aim.y,Vector2(aim.x,aim.z).length())
		var desired:=atan2(-aim.x,-aim.z)
		body.rotation.y=rotate_toward(body.rotation.y,desired,4.8*dt)
		facing=absf(angle_difference(body.rotation.y,desired))<0.17
		motion=Vector2.ZERO if now<s.turn_until else Vector2(float(s.strafe_dir)*0.45,-0.25)
	elif offset.length_squared()>.01:
		s.following=""
		s.pitch=0.0
		var desired:=atan2(-offset.x,-offset.z)
		body.rotation.y=rotate_toward(body.rotation.y,desired,7.0*dt)
	body.touch_motion=motion
	body._physics_process(dt)
	s.ticks_blocked=int(s.ticks_blocked)+1 if body.get_real_velocity().length()<.45 else 0
	if not facing or now<int(s.next_paint) or now<int(s.turn_until): return
	# Give kids a visible cue and use the same playful spread as solo bots.
	var variation:=Vector3(_rng.randf_range(-0.58,0.58),_rng.randf_range(0.61,1.43),_rng.randf_range(-0.58,0.58))
	var shot_aim:=nearest.position+variation-(body.position+Vector3.UP*1.05)
	_tag_ray(s,shot_aim.normalized(),now)

func _ray(body: PLAYER, from: Vector3, to: Vector3) -> Dictionary:
	var query:=PhysicsRayQueryParameters3D.create(from,to,5,[body.get_rid()])
	return arena.get_world_3d().direct_space_state.intersect_ray(query)

func _tag_ray(shooter: Dictionary, direction: Vector3, now: int) -> void:
	if phase!="playing" or now<countdown_until or now>=deadline or not shooter.connected: return
	var body: PLAYER=shooter.body
	shooter.next_paint=now+(_rng.randi_range(1150,1550) if shooter.bot else PAINT_COOLDOWN_MS)
	var origin:=body.position+Vector3.UP*1.05
	var hit: Dictionary
	var endpoint: Vector3
	if shooter.bot:
		hit=_ray(body,origin,origin+direction*SIGHT.REACH)
		endpoint=hit.get("position",origin+direction*SIGHT.REACH)
	else:
		var anchor:=SIGHT.anchor(body,body.global_basis.x)
		var result:=SIGHT.resolve(body,anchor,direction)
		origin=result.start
		hit=result.hit
		endpoint=result.end
	var tagged: String=""
	var immune_ms:=0
	for id: String in _spawns:
		var victim: Dictionary=slots[id]
		if victim.connected and victim.body==hit.get("collider"):
			if now>=int(victim.immune_until) and rules.tag(shooter.id,id):
				tagged=id
				immune_ms=TAG_IMMUNITY_MS
				victim.immune_until=now+TAG_IMMUNITY_MS
				if shooter.bot:
					# Move on after a tag instead of camping a stationary player.
					shooter.last_tag=id
					shooter.return_at=now+6000
					shooter.following=""
					_flee_waypoint(shooter,victim.body.position)
				if victim.bot:
					victim.flee_at=now+550
					victim.flee_from=body.position
			break
	var event:={"slot":shooter.id,"tagged":tagged,"immuneMs":immune_ms,"from":_vec(origin),"to":_vec(endpoint)}
	if hit and SIGHT.actor(hit)==null: event.normal=_vec(hit.normal)
	_emit("paint",event)
	if rules.phase!=RULES.Phase.PLAYING:
		_finish_round()

func _emit(kind: String, fields: Dictionary) -> void:
	_event_id+=1
	var event: Dictionary={"eid":_event_id,"kind":kind}
	event.merge(fields)
	if next_events.size()>=48: next_events.pop_front()
	next_events.append(event)

func _rank(total: bool) -> Array[Dictionary]:
	var values: Dictionary=rules.totals if total else rules.points
	var ids:=values.keys()
	ids.sort_custom(func(a,b):
		if values[a]!=values[b]: return values[a]>values[b]
		return String(slots[a].alias).naturalnocasecmp_to(String(slots[b].alias))<0)
	var rows: Array[Dictionary]=[]
	var prior:=-1
	var rank:=0
	for i in ids.size():
		var id: String=ids[i]
		var points: int=values[id]
		if prior!=points: rank=i+1
		rows.append({"slot":id,"alias":slots[id].alias,"score":points,"rank":rank,"bot":slots[id].bot,"left":slots[id].retired})
		prior=points
	return rows

func _vec(v: Vector3) -> Array[float]:
	return [v.x,v.y,v.z]

func results_for_broker() -> Dictionary:
	# The server can settle a finished match without impersonating a player.
	if phase != "finished":
		return {}
	return {"phase":phase,"ranking":_rank(true)}

func snapshot(id: String, now: int, after_event := 0) -> Dictionary:
	if not _can_play(id): return {}
	# Event IDs are monotonic across rounds within this match. Missing, stale
	# and out-of-range cursors recover the full retained window.
	var events: Array[Dictionary] = []
	for event in next_events:
		if after_event > _event_id or int(event.eid) > after_event:
			events.append(event.duplicate(true))
	var list: Array[Dictionary]=[]
	for sid: String in _spawns:
		var s: Dictionary=slots[sid]
		var body: PLAYER=s.body
		list.append({"slot":sid,"alias":s.alias,"bot":s.bot,"avatar":s.avatar,"connected":s.connected,"ready":s.ready,"position":_vec(body.position),"yaw":body.rotation.y,"pitch":s.pitch,"grounded":body.is_on_floor(),"moving":body.active,"immuneMs":maxi(0,int(s.immune_until)-now),"points":int(rules.points.get(sid,0)),"total":int(rules.totals.get(sid,0))})
	return {"phase":phase,"hostSlot":host_slot,"selfSlot":id,"round":rules.round_number,"countdownMs":maxi(0,countdown_until-now) if phase=="playing" else 0,"remainingMs":maxi(0,deadline-now) if phase in ["playing","loading"] else 0,"players":list,"ranking":_rank(phase=="finished") if phase in ["between","finished"] else [],"events":events}
