extends Node3D
## Local presentation of the existing saved delivery. Never awards Stars or changes the route.
const AVATARS := preload("res://game/avatars/catalog.gd")
const LIBRARY := Vector2(-16,-17)
const RECIPIENT := Vector3(-14.9,.025,-17.1)
const PICKUP_SPOT := Vector3(-3,.205,1.35)
const PICKUP_TIME := .36
const HANDOFF_TIME := .82

var _map: Node3D
var parcel: Node3D
var recipient: Node3D
var _actor: Node3D
var _rig: Skeleton3D
var _arms: Array[int] = []
var _last_stage := ""
var _pickup_time := 0.0
var _handoff_time := 0.0
var _handoff_requested := 0
var _facing := Vector3.FORWARD
var _was_handing_off := false
var _station_ready := false
var _station_hidden := false
var _station: Node3D

func setup(world: Node3D) -> void:
	_map = world
	parcel = make_parcel()
	add_child(parcel)
	parcel.hide()

static func make_parcel() -> Node3D:
	var model := Node3D.new()
	model.name = "DeliveryParcel"
	_box(model,Vector3.ZERO,Vector3(.54,.30,.37),Color("#bb8250"))
	_box(model,Vector3(0,.153,0),Vector3(.105,.008,.366),Color("#efcb91"))
	for z in [-.187,.187]:
		_box(model,Vector3(0,.03,z),Vector3(.105,.242,.006),Color("#efcb91"))
	_box(model,Vector3(.139,.157,-.043),Vector3(.17,.006,.145),Color("#fff1cc"))
	_box(model,Vector3(.186,.161,-.082),Vector3(.041,.006,.043),Color("#50877c"))
	for z in [-.054,-.026,.003]:
		_box(model,Vector3(.128,.161,z),Vector3(.11,.006,.008),Color("#795d48"))
	return model

static func _box(parent: Node3D, at: Vector3, size_: Vector3, tint: Color) -> void:
	var piece := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size_
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = .95
	box.material = mat
	piece.mesh = box
	piece.position = at
	parent.add_child(piece)

static func account_stage(jobs: Dictionary) -> String:
	var task: Variant = jobs.get("current")
	if not task is Dictionary or task.get("job") != "delivery" or task.get("kind") != "delivery":
		return ""
	if task.get("zone") == "store": return "pickup"
	if task.get("zone") == "town": return "library" if Vector2(task.get("x",0),task.get("z",0)).distance_to(LIBRARY)<.05 else "other"
	return ""

func stage() -> String:
	var online := get_node_or_null("/root/WillowbrookBrowserSession")
	if OS.has_feature("web") and online != null and online.has_method("job_state"):
		return account_stage(online.job_state())
	var job: Dictionary = _map.profile.delivery_visual_state()
	if job.get("stage") == "pickup": return "pickup"
	if job.get("stage") == "deliver": return "library" if job.get("destination") == "library" else "other"
	return ""

func request_handoff() -> void:
	if stage() == "library" and near_library():
		_handoff_requested = Time.get_ticks_msec()+4000
		_last_stage = "library"

func near_library() -> bool:
	var p: Vector3 = _map.player.global_position
	return Vector2(p.x,p.z).distance_to(LIBRARY) <= 2.3

func tick(delta: float, riding: bool) -> void:
	var current := stage()
	var in_store: bool = _map.indoor and _map.room_id == "store"
	var in_town: bool = _map.current_zone_id() == "town"
	if in_store: _store_prop(current in ["library","other"])
	if in_store and _last_stage == "pickup" and current in ["library","other"]:
		_pickup_time = PICKUP_TIME
	if in_town and _last_stage == "library" and current.is_empty() and _handoff_requested > Time.get_ticks_msec() and near_library() and not riding:
		_handoff_requested = 0
		_handoff_time = HANDOFF_TIME
		var direction: Vector3 = RECIPIENT - _map.player.global_position
		direction.y = 0
		if direction.length() > .45:
			_facing = direction.normalized()
		else:
			_facing = -_map.player.global_basis.z
	_last_stage = current
	var receiving := in_town and (current == "library" or _handoff_time > 0.0)
	if receiving:
		_show_recipient()
		var toward: Vector3 = _map.player.global_position - recipient.global_position
		if toward.length_squared() > .04:
			recipient.rotation.y = atan2(toward.x,toward.z)
	elif is_instance_valid(recipient):
		recipient.queue_free()
		recipient = null
	var avatar: Node3D = _map.arena_avatar
	if _was_handing_off and _handoff_time <= 0.0:
		avatar.rotation.y = PI
	_was_handing_off = _handoff_time > 0.0
	var carry := (in_store or in_town) and not riding and (current in ["library","other"] or _handoff_time > 0.0)
	parcel.visible = carry and avatar.visible
	if not carry: return
	var grip := avatar.to_global(Vector3(0,.46,.24))
	parcel.rotation.y = avatar.global_rotation.y
	var hands := grip
	var npc_reach := 0.0
	if _handoff_time > 0.0 and is_instance_valid(recipient):
		var t := clampf(1.0-_handoff_time/HANDOFF_TIME,0,1)
		avatar.rotation.y = atan2(_facing.x,_facing.z)-_map.player.global_rotation.y
		grip = avatar.to_global(Vector3(0,.46,.24))
		var p: Vector3 = _map.player.global_position
		var meet := Vector3(p.x,RECIPIENT.y,p.z)+_facing*1.42
		var anchor := RECIPIENT.lerp(meet,smoothstep(0,.52,t))
		recipient.global_position = anchor
		var destination := recipient.to_global(Vector3(0,.44,.23))
		hands = grip.lerp(destination,smoothstep(.06,.84,t)) + Vector3.UP*sin(t*PI)*.18
		parcel.rotation.y = lerp_angle(avatar.global_rotation.y,recipient.global_rotation.y,smoothstep(.48,.82,t))
		npc_reach = smoothstep(.30,.77,t)
		_handoff_time = maxf(0.0,_handoff_time-delta)
		if t>.72: grip = grip.lerp(hands,1.0-smoothstep(.72,1.0,t))
		else: grip = hands
		_reach(recipient,hands,npc_reach)
	elif _pickup_time > 0.0:
		var t := 1.0-_pickup_time/PICKUP_TIME
		hands = PICKUP_SPOT.lerp(grip,smoothstep(0,1,t))+Vector3.UP*sin(t*PI)*.16
		grip = hands
		_pickup_time = maxf(0.0,_pickup_time-delta)
	parcel.global_position = hands
	_reach(avatar,grip,1.0)

func _store_prop(hidden: bool) -> void:
	if not _station_ready:
		var room: Node3D = _map.room
		if not is_instance_valid(room): return
		_station = room.get_node_or_null("RoomArt/JobStations/StationParcel")
		_station_ready = true
		if is_instance_valid(_station):
			for old_name in ["Box","Tape","Label"]:
				_station.get_node(old_name).hide()
			var model := make_parcel()
			model.position = Vector3.UP*.185
			_box(_station,Vector3(0,.017,0),Vector3(.65,.034,.48),Color("#775742"))
			_station.add_child(model)
	if is_instance_valid(_station) and _station_hidden != hidden:
		_station_hidden = hidden
		_station.get_node("DeliveryParcel").visible = not hidden
		_station.get_node("BoxBody/BoxCollision").set_deferred("disabled",hidden)

func _show_recipient() -> void:
	if is_instance_valid(recipient): return
	recipient = AVATARS.instantiate_neighbor("librarian","female-b")
	recipient.name = "LibraryParcelRecipient"
	add_child(recipient)
	recipient.global_position = RECIPIENT
	recipient.scale = Vector3.ONE * 2.5
	AVATARS.animator(recipient).play("idle")

func _reach(actor: Node3D, target: Vector3, weight: float) -> void:
	if actor == recipient:
		var rigs := actor.find_children("*","Skeleton3D",true,false)
		if rigs.is_empty(): return
		var rig := rigs.front() as Skeleton3D
		_reach_arms(actor,rig,[rig.find_bone("arm-left"),rig.find_bone("arm-right")],target,weight)
		return
	if _actor != actor:
		_actor = actor
		var rigs := actor.find_children("*","Skeleton3D",true,false)
		_rig = rigs.front() as Skeleton3D if not rigs.is_empty() else null
		_arms.clear()
		if is_instance_valid(_rig):
			for arm in ["arm-left","arm-right"]:
				_arms.append(_rig.find_bone(arm))
	if is_instance_valid(_rig): _reach_arms(actor,_rig,_arms,target,weight)

func _reach_arms(actor: Node3D, rig: Skeleton3D, arms: Array, target: Vector3, weight: float) -> void:
	for i in arms.size():
		var bone: int = arms[i]
		if bone < 0: continue
		var parent := rig.get_bone_global_pose(rig.get_bone_parent(bone))
		var rest := rig.get_bone_rest(bone)
		var offset := actor.global_basis.x.normalized() * (.24 if i == 0 else -.24)
		var aim := (rig.global_transform*parent).affine_inverse()*(target+offset)-rest.origin
		if aim.length_squared() > .0001:
			rig.set_bone_pose_rotation(bone,rig.get_bone_pose_rotation(bone).slerp(Quaternion(Vector3.DOWN,aim.normalized()),weight))
