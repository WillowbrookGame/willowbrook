extends SceneTree
## Run headless at 60 fixed FPS with --town-stream --shared-world
## --airfield-stream --woods-full --ferry-stream --interiors-stream.
const TRAVEL := preload("res://game/travel/transition.gd")
const MIRROR := preload("res://game/wearables/mirror.gd")
const TOWN := "res://game/town.tscn"
var failures := 0

func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	run.call_deferred()

func check(ok: bool, note: String) -> void:
	if not ok:
		push_error(note)
		failures += 1

func frames(n: int) -> void:
	for i in n: await physics_frame

func run() -> void:
	change_scene_to_file(TOWN)
	await scene_changed
	await frames(15)
	var mirror := MIRROR.new()
	current_scene.add_child(mirror)
	var stage: WeakRef = weakref(mirror.stage)
	check(mirror.stage.render_target_update_mode==SubViewport.UPDATE_WHEN_VISIBLE,"Only render a visible mirror")
	mirror.hide()
	mirror.queue_free()
	await frames(3)
	check(not stage.get_ref(),"Mirror released")
	for game in ["balloon","dash","paint","skate"]:
		await round_trip(game)
		if failures: break
	if not failures:
		# A conflicting route must consume the old pose without using it.
		set_meta(TRAVEL.ACTIVITY_RETURN,{"marker":&"dash_return"})
		set_meta("balloon_return",true)
		change_scene_to_file(TOWN)
		await scene_changed
		await frames(8)
		check(not has_meta(TRAVEL.ACTIVITY_RETURN) and current_scene.player.is_on_floor(),"Mismatch falls back safely")
		check(current_scene.player.position.distance_to(current_scene.get_node("BalloonStop/Return").global_position)<.6,"Use destination marker")
	if not failures: print("PASS four activity exits, lens, retirement and mismatched arrival")
	unload_current_scene()
	await frames(4)
	quit(1 if failures else 0)

func round_trip(game: String) -> void:
	var town = current_scene
	var gate: Vector3
	var expected: String
	match game:
		"balloon":
			gate = town.get_node("BalloonStop/Board").global_position
			expected = "res://game/balloon_climb/climb.tscn"
		"dash":
			var link = town.air_link
			while not link._ready_to_walk and not link.failed: link._advance()
			link._enable_path()
			link._cross(true)
			gate = town.get_node("DashDepot/Board").global_position
			expected = "res://game/mail_dash/dash.tscn"
		"paint":
			gate = town.door_position
			expected = town.ARENA
		"skate":
			gate = town.skate_town.gate.global_position
			expected = town.SKATE_QUEST.PARK
	town.player.global_position = Vector3(gate.x+.28,.18,gate.z+1.36)
	town.look_shoulder = -1.
	town.look_pitch = -.29
	town.restore_walking_camera(.63)
	await frames(24)
	var at: Vector3 = town.player.global_position
	var old: WeakRef = weakref(town)
	print(game," departure ",at," ",town._interaction_text())
	check(town.player.is_on_floor() and not town.activity_departure(expected).is_empty(),game+" on foot near entrance")
	if failures: return
	town._interact()
	await scene_changed
	await frames(25)
	check(not old.get_ref() and current_scene.scene_file_path==expected,game+" retired Town")
	if failures: return
	var active = current_scene
	old = weakref(active)
	match game:
		"balloon": active._return()
		"dash": active.press("exit")
		"paint": active._return_to_town_after_match()
		"skate": active.visit._go_to_town()
	await scene_changed
	await frames(20)
	town = current_scene
	print(game," return ",town.player.global_position," yaw ",town.look_yaw," pitch ",town.look_pitch)
	check(not old.get_ref() and not has_meta(TRAVEL.ACTIVITY_RETURN),game+" release once")
	check(town.player.global_position.distance_to(at)<.14 and town.player.is_on_floor(),game+" return position")
	check(town._at_field()==(game=="dash") and not town._world_input_blocked(),game+" safe controls")
	check(town.camera.is_current() and town.shared_world.camera==town.camera,game+" restored main lens")
	check(is_equal_approx(town.look_yaw,.63) and is_equal_approx(town.look_pitch,-.29) and town.look_shoulder==-1.,game+" direction")
