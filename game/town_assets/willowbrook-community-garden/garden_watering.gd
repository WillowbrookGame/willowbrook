extends Node3D
## Town presentation for the shared garden starter. The profile/server still validates
## the two jobs steps and owns their timing and payout. The can is not inventory.
const MODEL := preload("res://game/nursery/art/watering-can.glb")
const JOBS := preload("res://game/progression/web_tasks.json")
const BOUNDS := Rect2(14.5,41.35,11.0,12.2)
const STAND := Vector3(18.70,0,45.55)
const REST := Vector3(18.43,.075,45.57)
const PICKUP_RANGE := 1.20
const DROPS := 20
const GRIP := Vector3(-.245,.18,0)
const SPOUT := Vector3(.391,.290,0)
const RIGHT_HAND := Vector3(-.238,0,.01)

var town: Node3D
var can: Node3D
var model: Node3D
var carried := false
var pouring := false
var _seen_run := false
var _pending_step := -1
var _pour_time := 0.0
var _pickup_time := 0.0
var _restore_facing := false
var _droplets: Array[MeshInstance3D] = []
var _avatar: Node3D
var _rig: Skeleton3D
var _arm := -1
var _steps: Array
var _online: Node

func setup(world: Node3D) -> void:
	town = world
	_steps = JOBS.data.starterQuests.garden.steps
	_online = get_node_or_null("/root/WillowbrookBrowserSession") if OS.has_feature("web") else null
	can = Node3D.new()
	can.name = "WateringCan"
	add_child(can)
	model = MODEL.instantiate()
	can.add_child(model)
	_reset_can()
	var mesh := SphereMesh.new()
	mesh.radius = .020
	mesh.height = .065
	mesh.radial_segments = 6
	mesh.rings = 3
	var tint := StandardMaterial3D.new()
	tint.albedo_color = Color("#7bdbff")
	tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tint.roughness = .30
	mesh.material = tint
	for i in DROPS:
		var drop := MeshInstance3D.new()
		drop.mesh = mesh
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(drop)
		drop.hide()
		_droplets.append(drop)

func _location() -> Vector3:
	return town.player.global_position

func _inside(p: Vector3) -> bool:
	return BOUNDS.has_point(Vector2(p.x,p.z)) and absf(p.y) < 2.0

static func _distance(a: Vector3,b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()

func _point(i: int) -> Vector3:
	return Vector3(float(_steps[i].x),0,float(_steps[i].z))

func _state() -> Dictionary:
	if not is_instance_valid(_online):
		return town.profile.garden_visual_state()
	var task: Variant = _online.job_state().get("current")
	if not task is Dictionary:
		return {"step":-1,"pending":false,"allowed":bool(_online.admitted)}
	if task.get("job") != "garden" or task.get("kind") != "starter":
		return {"step":-1,"pending":false,"allowed":false}
	var at := Vector3(float(task.x),0,float(task.z))
	return {"step":0 if _distance(at,_point(0)) < .1 else 1,"pending":bool(task.get("pending")),"allowed":true}

func _reset_can() -> void:
	carried = false
	pouring = false
	_pickup_time = 0
	_pour_time = 0
	_pending_step = -1
	can.global_transform = Transform3D(Basis(Vector3.UP, -.65)*.85,REST)
	model.position = Vector3.ZERO
	for drop in _droplets: drop.hide()

func _hands_free() -> bool:
	return (town.town_skating == null or not town.town_skating.riding) and (town.vehicles == null or (not town.vehicles.is_driving() and town.vehicles.scooter_mount() == null)) and (town.playground == null or town.playground.ride.is_empty())

func owns_input() -> bool:
	return _inside(_location()) and bool(_state().allowed)

func prompt() -> String:
	var p := _location()
	if not _inside(p) or not town.player.is_on_floor() or not _hands_free():
		return ""
	var state := _state()
	if not state.allowed: return ""
	if not carried:
		return "Pick up watering can" if _distance(p,STAND) <= PICKUP_RANGE else ""
	var i: int = maxi(0,state.step)
	if _distance(p,_point(i)) > float(_steps[i].radius): return ""
	return "Watering…" if state.pending else ("Water vegetables" if i == 0 else "Water melons")

func interact() -> Dictionary:
	var label := prompt()
	if label.is_empty() or label == "Watering…": return {}
	if not carried:
		carried = true
		_seen_run = int(_state().step) >= 0
		_pickup_time = .32
		return {"text":"Take the watering can to the marked bed."}
	if is_instance_valid(_online):
		_online.job_action("interact","garden")
		return {}
	return town.profile.perform("town",_location(),-1.0,true)

func marker() -> Dictionary:
	var p := _location()
	if _distance(p,STAND) > 9.0: return {}
	var state := _state()
	if not state.allowed: return {}
	if not carried or not _inside(p):
		return {"position":STAND,"label":"Pick up the watering can"}
	var i: int = maxi(0,state.step)
	return {"position":_point(i),"label":"Water vegetables" if i == 0 else "Water melons"}

func tick(delta: float) -> void:
	var p := _location()
	if not carried:
		_unturn()
		return
	if not _inside(p) or not _hands_free() or town.changing:
		_reset_can()
		_unturn()
		return
	var state := _state()
	if not state.allowed or (_seen_run and int(state.step) < 0):
		_seen_run = false
		_reset_can()
		_unturn()
		return
	_seen_run = int(state.step) >= 0
	var i: int = maxi(0,state.step)
	var avatar: Node3D = town.arena_avatar
	var position := _point(i)
	var soil := Vector3(17.10 if i == 0 else 22.90,.43,position.z)
	var near := _distance(p,position) <= float(_steps[i].radius)
	pouring = state.pending and near
	if not pouring or _pending_step != i: _pour_time = 0
	_pending_step = i if pouring else -1
	var tilt := 0.0
	if pouring:
		_pour_time += delta
		var duration := float(_steps[i].durationMs)*.001
		tilt = smoothstep(0,.32,_pour_time)*(1.0-smoothstep(duration-.29,duration,_pour_time))
		var face := soil-p
		if Vector2(face.x,face.z).length() > .14:
			avatar.rotation.y = lerp_angle(avatar.rotation.y,atan2(face.x,face.z)-town.player.global_rotation.y,minf(1.0,delta*15.0))
			_restore_facing = true
	else:
		_unturn()
	var wrist := avatar.to_global(Vector3(-.205,.43+.075*tilt,.168+.15*tilt))
	var facing := avatar.global_basis.z.normalized()
	var hold := Basis(Vector3.UP,atan2(facing.x,facing.z)-PI/2.0) * Basis(Vector3.FORWARD,1.07*tilt)
	var grip := _reach(avatar,wrist)
	if _pickup_time > 0:
		var amount := smoothstep(0,1,1.0-_pickup_time/.32)
		grip = (REST+Vector3.UP*.19).lerp(grip,amount)+Vector3.UP*.08*sin(amount*PI)
		hold = Basis(Vector3.UP,-.65).slerp(hold,amount)
		_pickup_time = maxf(0,_pickup_time-delta)
	can.global_transform = Transform3D(hold*.85,grip)
	model.position = -GRIP
	_water(model.to_global(SPOUT),soil,tilt if avatar.visible else 0.0)

func _unturn() -> void:
	if _restore_facing:
		town.arena_avatar.rotation.y = PI
		_restore_facing = false

func _reach(avatar: Node3D,target: Vector3) -> Vector3:
	if avatar != _avatar:
		_avatar = avatar
		var rigs := avatar.find_children("*","Skeleton3D",true,false)
		_rig = rigs.front() as Skeleton3D if not rigs.is_empty() else null
		_arm = _rig.find_bone("arm-right") if is_instance_valid(_rig) else -1
	if _arm < 0 or not is_instance_valid(_rig): return target
	var parent := _rig.get_bone_global_pose(_rig.get_bone_parent(_arm))
	var aim := (_rig.global_transform*parent).affine_inverse()*target-_rig.get_bone_pose_position(_arm)
	if aim.length_squared() > .001:
		_rig.set_bone_pose_rotation(_arm,Quaternion(Vector3.LEFT,aim.normalized()))
	return _rig.to_global(_rig.get_bone_global_pose(_arm)*RIGHT_HAND)

func _water(from: Vector3,to: Vector3,tilt: float) -> void:
	for i in DROPS:
		var drop := _droplets[i]
		var phase := fposmod(_pour_time*2.8+float(i%5)/5.0,1.0)
		var skew := (float(i/5)-1.5)*.107
		var target := to+Vector3(0,0,skew)
		var t := phase*phase*.37+phase*.63
		drop.visible = tilt > .57 and _pour_time > .26 and phase < minf(1.0,(_pour_time-.26)*2.8)
		if drop.visible:
			drop.global_position = from.lerp(target,t)+Vector3.UP*sin(t*PI)*.078
			var direction := target-from+Vector3.UP*cos(t*PI)*.245
			if direction.length_squared() > .001:
				drop.global_basis = Basis(Quaternion(Vector3.UP,direction.normalized()))
