extends RefCounted
## Only free flight can cross a region seam. Keep velocity, fuel, the
## camera and any held movement/boost through the controller change.
var feet: Vector3
var speed: Vector3
var fuel: float
var lens: Transform3D
var yaw: float
var finger := -1
var motion := Vector2.ZERO
var boost := -1
var keys := {}
var axes := Vector2.ZERO
var held := false

func _capture(body: CharacterBody3D, camera: Camera3D, tank: float, pad) -> void:
	feet = body.global_position
	speed = body.velocity
	lens = camera.global_transform
	yaw = camera.global_rotation.y
	fuel = tank
	axes = pad.left_axes()
	held = pad.jump_held()

func from_town(host) -> void:
	_capture(host.player,host.camera,host.flight_gear.fuel,host._gamepad)
	finger = host._touches._move_index
	motion = host.player.touch_motion
	for id in host._touches._touches:
		if host._touches._touches[id].kind=="jump": boost = id
	for key in [KEY_W,KEY_S,KEY_A,KEY_D,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_SPACE]:
		if Input.is_physical_key_pressed(key): keys[key] = true
	host.flight_gear.flying = false

func from_park(park) -> void:
	_capture(park.walker,park.camera,park._pack_fuel,park._pad)
	finger = park.touch_index
	motion = park._walk_touch
	boost = park._pack_boost_finger

func from_school(school) -> void:
	_capture(school.walker,school.camera,school.course.fuel,school.pad)
	speed = school.course.velocity
	finger = school._touch_id
	motion = school._touch_move
	boost = school._boost_touch_id
	keys = school._keys.duplicate()

func _apply(body: CharacterBody3D, camera: Camera3D, pad) -> void:
	body.global_position = feet
	body.velocity = speed
	body.reset_physics_interpolation()
	camera.global_transform = lens
	camera.reset_physics_interpolation()
	pad._left = axes
	pad._left_ready = true
	pad._a = held

func to_park(park) -> void:
	park.finish_personal_ground()
	_apply(park.walker,park.camera,park._pad)
	park._view.reset(yaw)
	park._view.aimed = true
	park._pack_selected = true
	park._pack_fuel = fuel
	park._pack_release = false
	park._pack_flying = true
	park._personal_walk = true
	park.walker.collision_mask = park.PERSONAL_MASK
	park.walker.floor_snap_length = .38
	park.walker.hold_neutral_pose()
	park._pack_legs.reset()
	park.glider.hide()
	park.touch_index = finger
	park._walk_touch = motion
	park._pack_boost_finger = boost
	park._pack_hold = boost>=0
	park._flight_keys = keys
	park._update_personal_pack()
	park._refresh_deck_hud()

func to_town(host) -> void:
	_apply(host.player,host.camera,host._gamepad)
	host.look_yaw = yaw
	host.player.rotation.y = yaw
	var router = host._touches
	if finger>=0:
		router._retired.erase(finger)
		router._touches[finger] = {"kind":"move"}
		router._move_index = finger
		host.player.touch_motion = motion
	if boost>=0:
		router._retired.erase(boost)
		router._touches[boost] = {"kind":"jump"}
		router.jump_held = true
	var pack = host.flight_gear
	pack.flying = true
	pack.fuel = fuel
	pack._steering = false
	pack._need_release = false
	pack._heading = yaw
	pack._view_heading = yaw
	pack._drive_heading = yaw
	pack._flight_blend = 0.
	pack._flight_start_arm = lens.origin-(feet+Vector3.UP*1.17)
	pack._flight_start_basis = lens.basis.orthonormalized()
	pack._air.reset()
