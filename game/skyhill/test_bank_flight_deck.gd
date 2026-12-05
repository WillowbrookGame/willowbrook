extends SceneTree
const TOWN := preload("res://game/town.tscn")
const LICENSE := preload("res://game/skyhill/license_progress.gd")
var failures := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failures += 1
func pause(seconds: float) -> void:
	await create_timer(seconds).timeout
func press(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event)
func run() -> void:
	if not OS.get_user_data_dir().contains("bank-elevator-fixture"):
		push_error("Run using a fresh bank-elevator-fixture APPDATA directory")
		quit(1)
		return
	change_scene_to_packed(TOWN)
	await scene_changed
	await physics_frame
	var town := current_scene
	var lift = town.flight_deck
	if lift == null:
		quit(1)
		return
	var player = town.player
	var walking_model_yaw: float = town.arena_avatar.rotation.y
	player.global_position = lift.street.global_position
	await pause(.2)
	check(town._interaction_text() == "Call pilot elevator", "Street button is reachable through Town interaction")
	press(KEY_E)
	check(lift.notice.visible and lift.notice_text.text.contains("pilotâ€™s license") and town.zone_modal, "An unlicensed pilot sees the popup")
	check(lift.cabin.position.y < .2 and not lift.riding, "Denial does not move the cabin")
	press(KEY_ESCAPE)
	check(not lift.notice.visible and not town.zone_modal, "Escape dismisses the popup")
	var progress := LICENSE.new("local")
	for i in 3:
		check(progress.record_pass(i), "Store fixture lesson")
	check(progress.award_license(), "Store fixture license")
	press(KEY_E)
	await pause(.28)
	check(town.zone_modal and lift.get_node("StreetButton").scale.x < .9, "Licensed call visibly presses the button")
	check(absf(angle_difference(town.arena_avatar.rotation.y, walking_model_yaw)) > .15, "Button animation temporarily turns the avatar")
	await pause(.8)
	check(is_zero_approx(angle_difference(town.arena_avatar.rotation.y, walking_model_yaw)), "Button animation restores the avatar orientation before walking")
	check(lift._row[5] == 0 and lift._door_amount > .9 and not lift.riding, "Calling at the current floor opens its doors without boarding")
	check(lift.get_node("Cabin/StreetDoorBlock").disabled, "Street door allows entry for the pilot")
	var entry: Vector3 = lift.cabin.global_position + Vector3(1.25,.12,0)
	player.global_position = entry
	player.velocity = Vector3.ZERO
	for i in 18:
		await physics_frame
		player.velocity.x = -3.0
		player.move_and_slide()
	check(lift._inside_cabin(), "The pilot can walk through the open glass doors")
	press(KEY_E)
	await pause(1.8)
	check(lift.riding and player.global_position.y > 1.0 and player.global_position.y < 12.0, "Pilot physically rises inside the car")
	check(town.camera.global_position.x - lift.cabin.global_position.x > 5.0, "Rider camera stays outside the elevator")
	check(absf(player.global_position.y - lift.cabin.global_position.y) < .13, "Cabin carries rider rather than teleporting")
	if not OS.get_cmdline_user_args().is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	await pause(3.45)
	check(not lift.riding and lift.on_roof(player.global_position) and lift._row[5] == 1, "Cabin arrives at roof and opens the roof exit")
	check(town._town_room_at().is_empty(), "Roof does not accidentally enter the bank downstairs")
	check((-town.camera.global_basis.z).dot(Vector3.LEFT) > .8 and is_equal_approx(town.camera.near, .06), "After going up, the walking camera faces out onto the roof")
	check(is_zero_approx(angle_difference(town.arena_avatar.rotation.y, walking_model_yaw)) and is_zero_approx(angle_difference(player.rotation.y, town.look_yaw)), "Avatar, walking direction and camera are aligned after the ride")
	var exit: Vector3 = player.global_position
	for i in 30:
		await physics_frame
		player.velocity.x = -3.0
		player.move_and_slide()
	check(player.global_position.x < exit.x - 1.1 and lift.on_roof(player.global_position), "Pilot can walk off the elevator onto the roof")
	player.global_position = lift.cabin.global_position + Vector3.UP * .12
	await pause(.22)
	press(KEY_E)
	await pause(2.0)
	check(lift.riding and player.global_position.y < 11.8 and player.global_position.y > 0.1, "Passenger cabin descends continuously")
	await pause(3.25)
	check(not lift.riding and lift._row[5] == 0 and player.global_position.y < .3, "Passenger can get back to street")
	check((-town.camera.global_basis.z).dot(Vector3.RIGHT) > .8 and is_equal_approx(town.camera.near, .06), "After coming down, the walking camera faces out onto the street")
	# Try normal jumping controls at each roof edge with the cabin no longer docked.
	var sides := [
		[Vector3(0, 12.13, 3.02), Vector2(0, 1), 1, "south rail"],
		[Vector3(0, 12.13, -3.03), Vector2(0, -1), 1, "north rail"],
		[Vector3(-2.80, 12.13, 0), Vector2(-1, 0), 0, "west rail"],
		[Vector3(2.8, 12.13, -2.1), Vector2(1, 0), 0, "east rail"],
		[Vector3(2.99, 12.13, .26), Vector2(1, 0), 0, "undocked shaft"],
		[Vector3(2.8, 12.13, 3.06), Vector2(1, 1).normalized(), 1, "corner"],
	]
	town.look_yaw = 0.0
	player.rotation.y = 0.0
	for side in sides:
		player.global_position = lift.to_global(side[0])
		player.velocity = Vector3.ZERO
		await pause(.09)
		var start_y: float = player.global_position.y
		var apex := start_y
		player.gamepad_motion = side[1]
		player.request_jump()
		for i in 56:
			await physics_frame
			apex = maxf(apex, player.global_position.y)
		player.gamepad_motion = Vector2.ZERO
		var local: Vector3 = lift.to_local(player.global_position)
		check(apex - start_y > 1.46, "Test jumped above the visible railing at " + side[3])
		check(local.y > 11.7 and absf(local.x) < 3.86 and absf(local.z) < 4.09, "Roof containment holds at " + side[3])
	player.global_position = lift.roof.global_position
	await pause(.2)
	press(KEY_E)
	await pause(2.2)
	check(not lift.riding and lift.cabin.position.y > 1.0 and lift.cabin.position.y < 11.8 and lift._row[5] == -1, "An empty elevator travels to the requested floor before opening")
	await pause(3.85)
	check(lift._row[5] == 1 and lift._door_amount > .75 and not lift.riding, "Empty call arrives, then opens without boarding automatically")
	if failures == 0:
		print("PASS Town bank elevator: license gate, button animation, walk in/out, exterior ride camera, both directions, empty call then open")
	quit(failures)
