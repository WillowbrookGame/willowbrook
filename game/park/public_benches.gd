extends Node3D
## Front-approach seating for authored oak benches in Town and the Skate Park.
const BENCHES := ["Bench_10_28","Bench_22_28","Bench_10_20","Bench_22_20"]
const PICNIC_SEAT_TOP := .468
const SEAT_TOP := .5285 # Top of the original Blender oak slats.
const PERCH := Vector3(0,SEAT_TOP,.04)
const MIN_FRONT := .53
const MAX_FRONT := 1.55
const MAX_SIDE := .91
const SIT := "Sit on bench"
const STAND := "Stand up"

var town: Node3D
var player: CharacterBody3D
var seats: Array[Node3D] = []
var picnic_seats: Array[Node3D] = []
var seated := false
var active_bench: Node3D
var avatar: Node3D
var _saved_presentation: Transform3D
var _saved_player_position: Vector3
var _saved_physics_state := true
var _wait_for_neutral := false
var _seat_yaw := 0.0
var _avatar_override: Node3D
var _blocked_override := Callable()
var _notify := Callable()

func setup(world: Node3D,park: Node3D) -> void:
	town=world
	player=world.player
	for id in BENCHES:
		var anchor := park.get_node_or_null(id+"/Art/OakAndIronBench") as Node3D
		if is_instance_valid(anchor): seats.append(anchor)
	var picnic := park.get_node_or_null("../Recreation/PlaygroundPicnic")
	if picnic != null:
		for label in ["EastSeat","WestSeat"]:
			var marker := picnic.get_node_or_null(label) as Marker3D
			if marker != null: picnic_seats.append(marker)
	_notify=world.set_room_seated

func setup_models(world: Node3D,walker: CharacterBody3D,actor: Node3D,models: Array[Node3D],blocked: Callable,on_seated: Callable) -> void:
	town=world
	player=walker
	_avatar_override=actor
	_blocked_override=blocked
	_notify=on_seated
	seats.assign(models)

func front(bench: Node3D) -> Vector3:
	var facing := -bench.global_basis.z
	facing.y=0.0
	return facing.normalized()

func _mower_busy() -> bool:
	var mower := town.get("mowing") as Node
	return is_instance_valid(mower) and mower.pushing

func _blocked() -> bool:
	if _blocked_override.is_valid(): return _blocked_override.call()
	if _mower_busy() or town.changing or town.zone_modal or town._hide_seeker_locked: return true
	if town.vehicles != null and (town.vehicles.is_driving() or town.vehicles.vehicle_sitting() or town.vehicles.scooter_mount()!=null): return true
	return town.playground!=null and not town.playground.ride.is_empty()

func nearest() -> Node3D:
	if not is_instance_valid(player) or _blocked() or not player.is_physics_processing() or not player.is_on_floor(): return null
	var closest: Node3D
	var best := INF
	for chair: Node3D in seats+picnic_seats:
		if not is_instance_valid(chair): continue
		var delta := player.global_position-chair.global_position
		if picnic_seats.has(chair): delta.y+=PICNIC_SEAT_TOP
		if absf(delta.y)>.50: continue
		delta.y=0.0
		var forward := front(chair)
		var toward := delta.dot(forward)
		if toward<MIN_FRONT or toward>MAX_FRONT or absf(delta.dot(forward.cross(Vector3.UP)))>MAX_SIDE: continue
		var gap := delta.length_squared()
		if gap<best:
			best=gap
			closest=chair
	return closest

func prompt() -> String:
	if seated: return STAND
	return SIT if is_instance_valid(nearest()) else ""

func interact() -> bool:
	if seated:
		stand()
		return true
	var bench := nearest()
	if not is_instance_valid(bench): return false
	_sit(bench)
	return seated

func _sit(bench: Node3D) -> void:
	var actual := _avatar_override if is_instance_valid(_avatar_override) else town.get("arena_avatar") as Node3D
	if not is_instance_valid(actual): return
	active_bench=bench
	avatar=actual
	_saved_presentation=avatar.transform
	_saved_player_position=player.global_position
	_saved_physics_state=player.is_physics_processing()
	_wait_for_neutral=_motion_pressed()
	var picnic:=picnic_seats.has(bench)
	var face:=(-1.0 if picnic else 1.0)*front(bench)
	_seat_yaw=atan2(face.x,face.z)
	seated=true
	player.velocity=Vector3.ZERO
	player.held.clear()
	player.set_physics_process(false)
	player.global_position=bench.global_position if picnic else bench.to_global(PERCH)
	_notify.call(true)
	match_avatar()

func _motion_pressed() -> bool:
	if player.analog_motion().length_squared()>.055: return true
	if Input.get_vector("ui_left","ui_right","ui_up","ui_down").length_squared()>.10: return true
	for key in [KEY_W,KEY_A,KEY_S,KEY_D]:
		if Input.is_physical_key_pressed(key): return true
	for direction in ["left","right","up","down"]:
		if player.held.has(direction): return true
	return false

func prepare() -> void:
	if not seated: return
	if not is_instance_valid(active_bench) or (not _blocked_override.is_valid() and town.changing):
		stand()
		return
	if _blocked(): return
	var move := _motion_pressed()
	if not move: _wait_for_neutral=false
	elif not _wait_for_neutral: stand()

func match_avatar() -> void:
	if not seated or not is_instance_valid(avatar): return
	var yaw := wrapf(_seat_yaw-player.global_rotation.y,-PI,PI)
	avatar.rotation=Vector3(0,yaw,0)
	# Same Kenney rig seat alignment used by existing indoor rooms.
	var offset:=Vector3(0,-.02625*avatar.scale.y,.02875*avatar.scale.z)
	avatar.position=_saved_presentation.origin+offset.rotated(Vector3.UP,yaw)

func stand() -> void:
	if not seated: return
	seated=false
	active_bench=null
	if is_instance_valid(avatar): avatar.transform=_saved_presentation
	avatar=null
	player.global_position=_saved_player_position
	player.velocity=Vector3.ZERO
	player.jump_buffer=0.0
	player.set_physics_process(_saved_physics_state)
	_notify.call(false)
