extends SceneTree
## Replay the same scene and camera inputs on two revisions, then compare each trace.
const BAG := preload("res://game/inventory/backpack.gd")
const PROFILE := preload("res://game/progression/profile.gd")
const LICENSE := preload("res://game/skyhill/license_progress.gd")
const PARK := preload("res://game/skyhill/skyhill.tscn")
const FRAME := 1.0 / 60.0
const WEIGHT := 1.0 - exp(-5.0 * FRAME)
var samples: Array = []

func _initialize() -> void:
	_run.call_deferred()

func _vector(v: Vector3) -> Array:
	return [snappedf(v.x,0.00001),snappedf(v.y,0.00001),snappedf(v.z,0.00001)]

func _capture(label: String, park: Node3D) -> void:
	var camera: Transform3D = park.camera.global_transform
	samples.append([label,park.state,_vector(park.flight.position),
		snappedf(park.flight.heading,.00001),snappedf(park.flight.pitch,.00001),
		snappedf(park.flight.climb,.00001),_vector(park.walker.global_position),
		_vector(camera.origin),_vector(camera.basis.x),_vector(camera.basis.y),_vector(camera.basis.z)])

func _run() -> void:
	if not OS.get_user_data_dir().contains("skyhill-camera-fixture-"):
		push_error("Use a fresh skyhill-camera-fixture- user data folder.")
		quit(1)
		return
	var profile := PROFILE.new("")
	var data := profile.snapshot()
	data.stars = 340
	profile.commit(data)
	set_meta("willowbrook_profile",profile)
	for course in ["skyhill","jetpack"]:
		var count := 3 if course=="skyhill" else 6
		var license := LICENSE.new("local","",course,count)
		for i in count: license.record_pass(i)
		if not license.award_license(): quit(1); return
	var bag := BAG.new(profile)
	if not bag.purchase(self,"jetpack").is_empty() or not bag.purchase(self,"hang_glider").is_empty() or not bag.choose("jetpack"):
		push_error("The replay could not equip its disposable test profile.")
		quit(1)
		return
	var park := PARK.instantiate()
	root.add_child(park)
	current_scene = park
	await physics_frame
	park.set_process(false)
	park.set_physics_process(false)
	park._on_deck()
	_capture("deck",park)
	park._walk_look(Vector2(.42,-.17))
	for i in 36:
		park._camera_pose(WEIGHT)
		if i%9==0: _capture("walk_orbit_%d"%i,park)
	park._personal_walk = true
	park._manual_view = false
	park.walker.global_position = park._academy_pad.global_position+Vector3(.8,.03,-1.2)
	for i in 24:
		park._camera_pose(WEIGHT)
		if i%8==0: _capture("academy_approach_%d"%i,park)
	park._on_deck()
	park.walker.global_position = park.walker.arrival.global_position
	park._camera_pose(1.0)
	park._launch(0)
	for i in 112:
		park.step_flight(FRAME,.65 if i<32 else (-.4 if i<66 else 0.0),-.7 if i<52 else .5)
		park._camera_pose(WEIGHT)
		if i%8==0: _capture("glide_%d"%i,park)
	park._land(park.meadow.global_position)
	for i in 92:
		park.step_flight(FRAME,0.0,0.0)
		park._camera_pose(WEIGHT)
		if i%9==0: _capture("landing_%d"%i,park)
	park._crash(park.meadow.global_position+Vector3(2,.85,4),"Trace touchdown")
	for i in 35:
		park._step_crash(FRAME)
		park._camera_pose(WEIGHT)
		if i%8==0: _capture("crash_%d"%i,park)
	park._on_deck()
	park._walk_look(Vector2(-.48,.24))
	for i in 32: park._camera_pose(WEIGHT)
	if not is_instance_valid(park._pack):
		push_error("The replay could not load the equipped jetpack.")
		quit(1)
		return
	park._pack_selected = true
	park._pack_release = false
	park._pack_hold = true
	for i in 64:
		park._step_personal_pack(FRAME,Vector2(.7,-.4) if i>12 else Vector2.ZERO)
		park._camera_pose(WEIGHT)
		if i%7==0: _capture("jetpack_%d"%i,park)
	if samples.size()!=48:
		push_error("The camera trace did not capture all 48 samples.")
		quit(1)
		return
	print("SKYHILL_TRACE ",JSON.stringify(samples))
	quit()
