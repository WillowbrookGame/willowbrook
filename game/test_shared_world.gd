extends SceneTree
## Run with -- --town-stream [--shared-world]. Never use a saved profile.
var failures := 0


func _initialize() -> void:
	set_meta("willowbrook_save_override", "")
	set_meta("fishing_save_override", "")
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1


func run() -> void:
	var town = load("res://game/town.tscn").instantiate()
	root.add_child(town)
	current_scene = town
	for i in 10: await physics_frame
	var stream = town.get_node("TownLayout/TownStream")
	var shared = town.shared_world
	var enabled := "--shared-world" in OS.get_cmdline_user_args()
	check((shared != null) == enabled, "Launch option")
	check(root.get_camera_3d() == town.camera, "Gameplay camera")
	check(stream.focus_source.is_valid() == enabled, "One source of streaming focus")
	if enabled and shared:
		check(shared.get_world_3d() == town.player.get_world_3d(), "Shared physics and rendering")
		check(shared.get_viewport() == root and shared.camera == town.camera, "Reuse viewport and camera")
		check(shared.sky.environment == root.find_world_3d().environment, "One outdoor sky")
		check(shared.sun.get_parent() == shared and not shared.sun.shadow_enabled, "Town sunlight")
		var frame := Transform3D(Basis(Vector3.UP, -deg_to_rad(220.0)), Vector3(-48.503626, -.16, 287.232081))
		var reef: Node3D = shared.mount_region(&"Survey", frame)
		var local := Vector3(-7.45, -.5, 21.55)
		check(reef.to_global(local).is_equal_approx(town.to_global(frame * local)), "Town origin and rotation")
		check(reef.to_local(reef.to_global(local)).distance_to(local) < .0001, "Survey round trip")
		var other := Camera3D.new()
		reef.add_child(other)
		other.position = local
		other.make_current()
		check(shared.stream_eye(reef).distance_to(local) < .0001, "Region focus")
		check(shared.stream_eye() == other.global_position, "Temporary activity camera")
		var last: Vector3 = stream.previous
		stream.set_process(false)
		for i in 4: await process_frame
		check(stream.previous == last, "Respect door suspension")
		stream.set_process(true)
		for i in stream.sites.size() + 3: await process_frame
		check(stream.previous == other.global_position, "Town released distant details")
		town.camera.make_current()
		reef.free()
		for i in stream.sites.size() + 3: await process_frame
		check(root.get_camera_3d() == shared.camera and shared.camera.is_current(), "Camera returns")
		check(stream.previous.distance_to(town.camera.global_position) < 1.01, "Residency follows Town")
		check(shared.sky.environment == root.find_world_3d().environment, "Region release keeps sky")
	var old: WeakRef = weakref(town.camera)
	town.free()
	await process_frame
	check(old.get_ref() == null, "Scene teardown releases camera")
	if not failures: print("PASS shared world enabled=", enabled)
	quit(failures)
