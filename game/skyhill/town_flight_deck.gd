extends Node3D
## The visible cabin, local controls, and shared animation for Willow Bank.
const LICENSE := preload("res://game/skyhill/license_progress.gd")
const TIMETABLE := preload("res://game/skyhill/bank_elevator_timetable.gd")
const LICENSE_NOTICE := "You need a glider pilotâ€™s license to enter the elevator. Get one from the flight instructor at Skyhill Park."
const CABIN_BOTTOM := 0.06
const CABIN_TOP := 12.09
const CALL_LENGTH := 0.58
const ARM_GRIP := Vector3(-0.26, 0.0, 0.073)

@onready var street: Marker3D = $StreetStop
@onready var roof: Marker3D = $RoofStop
@onready var cabin: AnimatableBody3D = $Cabin
var _town: Node3D
var _rider: CharacterBody3D
var _session: Node
var notice: PanelContainer
var notice_text: Label
var _dismiss: Button
var _local := TIMETABLE.new()
var _row := [0, 0, 0, 0, false, -1]
var _motion_end := 0
var _waiting_until := 0
var _pending_serial := -1
var _door_floor := -1
var _door_amount := 0.0
var _press_time := -1.0
var _press_floor := -1
var _press_avatar: Node3D
var _press_avatar_yaw := 0.0
var _press_skeleton: Skeleton3D
var _press_arm := -1
var _press_origin := Vector3.ZERO
var _press_target := Vector3.ZERO
var _resume_physics := true
var licensed := false
var riding := false

func setup(town: Node3D, player: CharacterBody3D, hud: CanvasLayer) -> void:
	_town = town
	_rider = player
	_session = get_tree().root.get_node_or_null("WillowbrookBrowserSession" if OS.has_feature("web") else "WillowbrookSession")
	_refresh_license()
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	notice = PanelContainer.new()
	notice.name = "GliderLicenseNotice"
	center.add_child(notice)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#18333e")
	style.border_color = Color("#8cd0bd")
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	for edge in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(edge, 14)
	notice.add_theme_stylebox_override("panel", style)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	notice.add_child(stack)
	var title := Label.new()
	title.text = "Pilot elevator"
	title.add_theme_color_override("font_color", Color("#a7f4d4"))
	stack.add_child(title)
	notice_text = Label.new()
	notice_text.custom_minimum_size.x = 248
	notice_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(notice_text)
	_dismiss = Button.new()
	_dismiss.text = "Got it"
	_dismiss.custom_minimum_size.y = 44
	stack.add_child(_dismiss)
	_dismiss.pressed.connect(dismiss)
	notice.hide()

func _refresh_license() -> void:
	licensed = LICENSE.new(LICENSE.player_scope(get_tree(), OS.has_feature("web"))).licensed

func on_roof(point: Vector3) -> bool:
	var local := to_local(point)
	return local.y >= 11.7 and local.y < 15.5 and absf(local.x) < 6.1 and absf(local.z) < 4.55

func _near(stop: Marker3D, point: Vector3) -> bool:
	var d := stop.to_local(point)
	return absf(d.y) < 0.75 and Vector2(d.x, d.z).length_squared() <= 1.55 * 1.55

func _inside_cabin() -> bool:
	var local := cabin.to_local(_rider.global_position)
	return absf(local.x) < 0.66 and absf(local.z) < 0.88 and absf(local.y) < 0.55

func _floor() -> int:
	if _near(street, _rider.global_position):
		return 0
	if _near(roof, _rider.global_position):
		return 1
	return -1

func prompt() -> String:
	if riding or _press_time >= 0.0 or notice.visible:
		return ""
	if _inside_cabin() and _row[5] != -1 and licensed:
		return "Ride to roof" if _row[5] == 0 else "Ride to street"
	var floor_id := _floor()
	if floor_id == -1:
		return ""
	if _row[2] > 0 or _waiting_until > 0:
		return "Elevator is moving"
	if _row[5] == floor_id and licensed:
		return "Step into the elevator"
	return "Call pilot elevator"

func try_interact() -> bool:
	if prompt().is_empty():
		return false
	_refresh_license()
	if not licensed:
		_show_notice(LICENSE_NOTICE)
		return true
	if _row[2] > 0 or _waiting_until > 0:
		return true
	if _inside_cabin() and _row[5] != -1:
		_request(_row[5], true)
		return true
	var floor_id := _floor()
	if floor_id != -1 and _row[5] != floor_id:
		_press_time = 0.0
		_press_floor = floor_id
		_press_origin = _rider.global_position
		_press_target = (street if floor_id == 0 else roof).global_position + Vector3(0.38 if floor_id == 0 else -0.46, 0.0, 0.0)
		_press_target.y = _press_origin.y
		_town._release_look()
		_town.set_zone_modal(true)
		_press_avatar = _town.arena_avatar
		_press_avatar_yaw = _press_avatar.rotation.y
		_press_arm = -1
		_press_skeleton = null
		var rigs: Array = _press_avatar.find_children("*", "Skeleton3D", true, false)
		if not rigs.is_empty():
			_press_skeleton = rigs[0]
			_press_arm = _press_skeleton.find_bone("arm-right")
	return true

func _show_notice(copy: String) -> void:
	_town._release_look()
	_town.set_zone_modal(true)
	notice_text.text = copy
	notice.show()
	_dismiss.grab_focus()

func dismiss() -> void:
	if notice.visible:
		notice.hide()
		_town.set_zone_modal(false)

func _shared() -> bool:
	return is_instance_valid(_session) and _session.admitted and _session.zone == "town"

func _request(floor_id: int, board: bool) -> void:
	_waiting_until = Time.get_ticks_msec() + 2200
	_pending_serial = _row[3]
	if _shared():
		if not _session.request_bank_elevator(floor_id, board):
			denied()
	else:
		var now := Time.get_ticks_msec()
		if TIMETABLE.at_stop(_rider.global_position, floor_id, board) and _local.request(floor_id, board, 1, now):
			sync(_local.snapshot(1, now))
		else:
			denied()

func denied() -> void:
	if _waiting_until > 0:
		_waiting_until = 0
		_show_notice("The elevator is busy. Wait for it to stop and try again.")

func sync(snapshot: Array) -> void:
	if not TIMETABLE.valid(snapshot):
		return
	var now := Time.get_ticks_msec()
	var same: bool = snapshot[3] == _row[3]
	if not same or snapshot[2] == 0:
		_motion_end = now + int(snapshot[2])
	elif absi(_motion_end - now - int(snapshot[2])) > 160:
		_motion_end = now + int(snapshot[2])
	_row = snapshot
	if _waiting_until > 0 and _row[3] != _pending_serial:
		_waiting_until = 0
		if _row[4] and _row[2] > 0:
			_begin_ride()

func _begin_ride() -> void:
	riding = true
	_town._release_look()
	_town.set_zone_modal(true)
	_resume_physics = _rider.is_physics_processing()
	_rider.velocity = Vector3.ZERO
	_rider.set_physics_process(false)
	_rider.global_position = cabin.global_position + Vector3.UP * 0.06
	_rider.reset_physics_interpolation()

func _finish_ride() -> void:
	riding = false
	_rider.velocity = Vector3.ZERO
	_rider.set_physics_process(_resume_physics)
	_town.set_zone_modal(false)
	# Look out of the open side of the cabin, not into the tower.
	var exit_yaw := PI * .5 if _row[1] == 1 else -PI * .5
	_town.restore_walking_camera(exit_yaw)

func update_ride_camera(camera: Camera3D) -> void:
	var center := cabin.global_position
	camera.global_position = center + Vector3(6.0, 3.0, 5.2)
	camera.look_at(center + Vector3.UP * 1.25)
	camera.near = 0.09
	_town.arena_avatar.show()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_rider):
		return
	var now := Time.get_ticks_msec()
	if not _shared():
		if riding and _row[4] != _local.snapshot(1, now)[4]:
			# If a networked session disconnects mid-ride, finish at its destination.
			cabin.position.y = CABIN_TOP if _row[1] == 1 else CABIN_BOTTOM
			_rider.global_position = (roof if _row[1] == 1 else street).global_position
			_finish_ride()
		sync(_local.snapshot(1, now))
	if _waiting_until > 0 and now > _waiting_until:
		denied()
	var t := 1.0 if _row[2] == 0 else clampf(1.0 - float(_motion_end - now) / TIMETABLE.RIDE_MS, 0.0, 1.0)
	var progress := smoothstep(0.10, 0.93, t)
	cabin.position.y = lerpf(CABIN_TOP if _row[0] == 1 else CABIN_BOTTOM, CABIN_TOP if _row[1] == 1 else CABIN_BOTTOM, progress)
	if riding:
		_rider.global_position = cabin.global_position + Vector3.UP * 0.06
		if _row[2] == 0:
			_finish_ride()
		if riding:
			update_ride_camera(_town.camera)
	_update_doors(delta)

func _update_doors(delta: float) -> void:
	var next: int = _row[5]
	if next != -1:
		_door_floor = next
	_door_amount = move_toward(_door_amount, 1.0 if next != -1 else 0.0, delta * 2.5)
	for floor_id in [0, 1]:
		var opening := _door_amount if floor_id == _door_floor else 0.0
		var door := $Cabin/StreetDoor if floor_id == 0 else $Cabin/RoofDoor
		door.get_node("North").position.z = -0.41 - 0.53 * opening
		door.get_node("South").position.z = 0.41 + 0.53 * opening
		var block := $Cabin/StreetDoorBlock if floor_id == 0 else $Cabin/RoofDoorBlock
		var can_pass: bool = licensed and opening > 0.76 and next == floor_id
		if block.disabled != can_pass:
			block.set_deferred("disabled", can_pass)
	var gate := $RoofShaftGate/Collision
	var roof_open := licensed and next == 1 and _door_floor == 1 and _door_amount > 0.76
	if gate.disabled != roof_open:
		gate.set_deferred("disabled", roof_open)

func _process(delta: float) -> void:
	if _press_time < 0.0:
		return
	_press_time += delta
	var button := $StreetButton if _press_floor == 0 else $RoofButton
	_rider.global_position = _press_origin.lerp(_press_target, smoothstep(0.0, 0.17, _press_time))
	var aim: Vector3 = button.global_position - _rider.global_position
	if is_instance_valid(_press_avatar):
		_press_avatar.global_rotation.y = atan2(aim.x, aim.z)
	var push := smoothstep(0.10, 0.26, _press_time) * (1.0 - smoothstep(0.34, CALL_LENGTH, _press_time))
	button.scale.x = 1.0 - 0.36 * push
	if _press_arm >= 0 and is_instance_valid(_press_skeleton):
		var pose := _press_skeleton.get_bone_global_pose(_press_arm)
		var reach := _press_skeleton.to_local(button.global_position) - pose.origin
		var wrist := _press_skeleton.find_bone("wrist-right")
		var palm := pose * ARM_GRIP
		if wrist >= 0:
			palm = _press_skeleton.get_bone_global_pose(wrist) * (Vector3.UP * .019)
		var rest := (palm - pose.origin).normalized()
		if reach.length_squared() > 0.0001:
			pose.basis = Basis(Quaternion(rest, rest.slerp(reach.normalized(), push))) * pose.basis
			_press_skeleton.set_bone_global_pose(_press_arm, pose)
	if _press_time >= CALL_LENGTH:
		button.scale.x = 1.0
		if _press_arm >= 0 and is_instance_valid(_press_skeleton):
			_press_skeleton.reset_bone_pose(_press_arm)
		# Button interaction rotates only the avatar mesh; restore its local
		# alignment so it follows the player's turn and walking direction again.
		if is_instance_valid(_press_avatar):
			_press_avatar.rotation.y = _press_avatar_yaw
		_press_avatar = null
		var floor_id := _press_floor
		_press_time = -1.0
		_town.set_zone_modal(false)
		_request(floor_id, false)
