extends SceneTree
const PREVIEW := preload("res://game/skatepark/skatepark_preview.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var park := PREVIEW.instantiate()
	root.add_child(park)
	for area in ["flat", "half-pipe", "pool"]:
		await _run_air(park, area, false)
		await _run_air(park, area, true)
	park.queue_free()
	await process_frame
	if failures == 0:
		print("SKATE_180_PASSED")
	quit(0 if failures == 0 else 1)

func _run_air(park: Node3D, area: String, sideways: bool) -> void:
	var player: CharacterBody3D = park.player
	player.held.clear()
	park._reset_preview()
	var start := Vector3(-10, 0.16, 16)
	if area == "half-pipe":
		start = Vector3(19, 0.16, -6.9)
	elif area == "pool":
		start = Vector3(45, -1.35, 3)
	player.position = start
	for i in 22:
		await physics_frame
	park._set_skating(true)
	park.skate.speed = 8.0 if area == "flat" else 10.5
	if area == "flat":
		park.skate.ollie()
	else:
		player.held["up"] = true
	for i in 130:
		await physics_frame
		if park.skate.trick_air:
			break
	_check(park.skate.trick_air and (park.skate.vert_air == (area != "flat")), area + " creates the intended air")
	var launch := player.position
	var takeoff_heading: float = park.skate.heading
	var key := "right" if area == "pool" else "left"
	player.held[key] = true
	var peak_spin := 0.0
	var announced_in_air := false
	for i in 155:
		await physics_frame
		if not park.skate.trick_air:
			break
		announced_in_air = announced_in_air or park.trick_notice.visible
		peak_spin = maxf(peak_spin, absf(park.skate.air_spin))
		if peak_spin >= (1.43 if sideways else 3.12):
			player.held.erase(key)
	player.held.clear()
	_check(not announced_in_air, area + " does not award an airborne trick before wheels down")
	if sideways:
		_check(peak_spin > 1.35 and peak_spin < 1.85, area + " holds the partial spin without auto-finishing")
		_check(park.skate.sideways_bail and not park.skating and not park.trick_notice.visible,
			area + " rejects wheels-down but sideways contact")
		_check(park.controls.text.contains("Sideways"), area + " explains the wipeout")
		return

	_check(peak_spin > 3.02 and park.skating and player.is_on_floor() and park.skate.switch_stance
		and park.trick_notice.visible and not park.skate.bailed, area + " banks a clean 180 on contact")
	var landed := player.position
	var roll := Vector3.FORWARD.rotated(Vector3.UP, park.skate.heading)
	if area == "flat":
		_check(absf(angle_difference(takeoff_heading, park.skate.heading)) < 0.06 and landed.z < launch.z - 2.0,
			"Flat spin leaves the travel direction unchanged")
	for i in 10:
		await physics_frame
	_check((player.position - landed).dot(roll) > 0.2, area + " continues rolling after the 180")
	var rider_normal: Vector3 = -park.rider.global_basis.z
	_check(rider_normal.slide(Vector3.UP).normalized().dot(roll) < -0.75, area + " rider faces switch without changing travel")
	if area == "flat":
		park.skate.ollie()
		for i in 7:
			await physics_frame
		player.held["right"] = true
		for i in 27:
			await physics_frame
		player.held.erase("right")
		for i in 18:
			await physics_frame
		_check(park.skating and not park.skate.switch_stance, "A second clean flat 180 returns to regular stance")

func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)
