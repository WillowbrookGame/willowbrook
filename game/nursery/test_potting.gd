extends SceneTree
const PROFILE := preload("res://game/progression/profile.gd")
var fails := 0
const FILE := "user://nursery-proof.cfg"

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> void:
	if value: return
	fails += 1
	push_error(message)

func frames(count: int) -> void:
	for i in count: await physics_frame

func move_to(town: Node3D, point: Vector3) -> void:
	town.player.global_position = point
	town.player.velocity = Vector3.ZERO
	await frames(6)

func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	for down: bool in [true,false]:
		event.pressed = down
		root.push_input(event,true)

func pad(code: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 72
	event.button_index = code
	for down: bool in [true,false]:
		event.pressed = down
		root.push_input(event,true)

func mouse(from: Vector2, to: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = from
	event.pressed = true
	root.push_input(event,true)
	var move := InputEventMouseMotion.new()
	move.position = to
	root.push_input(move,true)
	var drop := InputEventMouseButton.new()
	drop.button_index = MOUSE_BUTTON_LEFT
	drop.position = to
	root.push_input(drop,true)

func touch(from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 4
	event.position = from
	event.pressed = true
	root.push_input(event,true)
	var move := InputEventScreenDrag.new()
	move.index = 4
	move.position = to
	root.push_input(move,true)
	var drop := InputEventScreenTouch.new()
	drop.index = 4
	drop.position = to
	root.push_input(drop,true)

func run() -> void:
	if not OS.get_user_data_dir().contains("nursery-preview-test-"):
		quit(1)
		return
	var profile := PROFILE.new(FILE)
	var state := profile.snapshot()
	state.stars = 19
	state.memberships = ["nursery"]
	state.work_completed = {"nursery":4}
	# Start an actual old shift first; the prototype must retire it without a payout.
	check(profile.commit(state),"seed profile")
	check(profile.perform("town",Vector3(-23,0,50),-1,true).ok,"old route was available before switching")
	set_meta("willowbrook_save_override",FILE)
	set_meta("nursery_potting_preview",true)
	set_meta("nursery_start_here",true)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	await frames(10)
	var town := current_scene
	var bench: Node3D = town.get_node_or_null("NurseryPotting")
	if bench == null:
		push_error("Town did not load the nursery preview")
		quit(1)
		return
	var shell := bench.get_node_or_null("LittleNurseryBlender") as Node3D
	check(shell != null and shell.get_node("NurseryFixtures").get_child_count() == 11,"Blender model and physical nursery fixtures present")
	var old := town.get_node("TownLayout/TownScenery/NurseryAndGarden")
	check(not old.has_node("LittleNursery") and old.has_node("CommunityGarden"),"Replaces only the old nursery art")
	if shell != null:
		var space := shell.get_world_3d().direct_space_state
		var above := shell.to_global(Vector3(2.7,2.0,2.72))
		var table := space.intersect_ray(PhysicsRayQueryParameters3D.create(above,above-Vector3.UP*1.7))
		check(table.get("collider") == shell.get_node("NurseryFixtures"),"Display tables are solid")
		above = shell.to_global(Vector3(0,1.6,4.1))
		var aisle := space.intersect_ray(PhysicsRayQueryParameters3D.create(above,above-Vector3.UP*1.3))
		check(aisle.is_empty(),"Greenhouse center aisle stays open")
	check(town.profile.get_stars() == 19 and town.profile.snapshot().work_completed.get("nursery") == 4,"Old wallet/history untouched")
	check(town.profile.snapshot().work.is_empty(),"Existing old shift retired in the preview")
	check(not town.profile.prompt("town",Vector3(-23,0,50),true).contains("watering can"),"Old job entry is gone")
	check(town.profile.available_markers("town").all(func(row: Dictionary): return row.id != "nursery-work"),"No old job marker")
	await move_to(town,Vector3(18.5,.04,47))
	check(town._interaction_text().to_lower().contains("water"),"Community garden starter remains reachable")
	await move_to(town,bench.to_global(bench.WORKER))
	check(town._interaction_text() == "Start potting shift","Common Town interact prompt")
	if DisplayServer.get_name() != "headless" and "--capture" in OS.get_cmdline_user_args():
		var exterior := Camera3D.new()
		town.add_child(exterior)
		exterior.global_position = bench.to_global(Vector3(7.95,5.50,-8.90))
		exterior.look_at(bench.to_global(Vector3(0,1.7,2.55)))
		exterior.make_current()
		await frames(10)
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("user://nursery-exterior.png") == OK,"Capture nursery from Town")
		print("NURSERY_EXTERIOR=",ProjectSettings.globalize_path("user://nursery-exterior.png"))
		town.camera.make_current()
		exterior.queue_free()
	press(KEY_E)
	await frames(3)
	check(bench.opened and town.player.movement_locked and root.get_camera_3d() == bench.view,"Opens physical bench with stable close-up and walking locked")
	mouse(bench._screen("can"),bench._screen("mat"))
	check(bench.stage == 0 and town.profile.get_stars() == 19,"Wrong tool cannot advance or pay")
	mouse(bench._screen("pot"),bench._screen("mat"))
	check(bench.stage == 1 and bench.pieces.planted.visible and not bench.soil.visible,"Drag places an empty visible pot")
	mouse(bench._screen("scoop"),bench._screen("planted"))
	check(bench.stage == 2 and bench.soil.visible,"Scoop adds soil")
	touch(bench._screen("seeds"),bench._screen("planted"))
	check(bench.stage == 3 and bench.seed.visible,"Touch adds seeds")
	touch(bench._screen("can"),bench._screen("planted"))
	check(bench.stage == 4 and bench.flower.visible,"Touch watering blooms a flower")
	if DisplayServer.get_name() != "headless" and "--capture" in OS.get_cmdline_user_args():
		await frames(30)
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("user://nursery-bench.png") == OK,"Capture rendered bench")
		print("NURSERY_CAPTURE=",ProjectSettings.globalize_path("user://nursery-bench.png"))
	mouse(bench._screen("planted"),bench._screen("tray"))
	check(bench.handoff != null and bench.served == 1 and town.profile.get_stars() == 20,"Correct tray handoff pays 1 Star once")
	check(bench.status.text.begins_with("+1 Star   ") and town.profile.job_guide("nursery").reward == 1,"Handoff and job guide show the one-Star reward")
	mouse(bench._screen("mat"),bench._screen("tray"))
	check(town.profile.get_stars() == 20,"Repeated tray action cannot duplicate payment")
	await bench.handoff.finished
	check(bench.stage == 0,"Tray handoff resets for next order")
	for i in 5:
		pad(JOY_BUTTON_A)
		pad(JOY_BUTTON_A)
		if bench.handoff != null: await bench.handoff.finished
		check(bench.stage == (i+1)%5,"Controller advances each physical interaction")
	check(bench.served == 2 and PROFILE.new(FILE).get_stars() == 21,"Two orders pay repeatedly and wallet survives reopening")
	# Cancel mid-order without altering the wallet.
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_B)
	check(not bench.opened and root.get_camera_3d() == town.camera and not town.player.movement_locked,"Exit restores camera and movement; no unfinished shift remains")
	check(PROFILE.new(FILE).get_stars() == 21,"Incomplete order doesn't pay")
	if fails == 0:
		print("PASS nursery potting: old route retired, garden preserved, mouse/touch/controller, wrong tools, repeat orders, saved Stars and clean exit.")
	quit(1 if fails else 0)
