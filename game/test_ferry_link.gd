extends SceneTree
## --headless --fixed-fps 60 --script res://game/test_ferry_link.gd -- --ferry-stream --woods-full --town-stream
var town
var link
var errors := 0

func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		push_error(label)


func frames(n: int) -> void:
	for i in n: await physics_frame


func run() -> void:
	town = load("res://game/town.tscn").instantiate()
	root.add_child(town)
	current_scene = town
	await frames(10)
	link = town.ferry_link
	var net = root.get_node("WillowbrookSession")
	var player = town.player
	var camera = town.camera
	for i in 6:
		var home := i%2==1
		player.global_position = town._ferry_landing().to_global(Vector3(0,.1,.7))
		await frames(8)
		check(town._interaction_text()==("Ferry to Town" if home else "Ferry to Island"),"Boarding prompt")
		town._interact()
		town._interact()
		check(town.changing and player.movement_locked,"Repeated tap")
		for frame in 650:
			await physics_frame
			check(not root.has_node("WillowbrookTravel"),"Unexpected card")
			if not town.changing: break
		await frames(8)
		print(i," ",net.zone," ",player.global_position," ",link.costs," hold ",link._hold)
		check(not town.changing and link.on_island!=home and player.is_on_floor(),"Crossing and ground")
		check(town.camera==camera and player==town.player and not player.movement_locked,"Release")
		check(net.zone==("town" if home else "beach"),"Network zone")
		var pos: Vector3 = net._presence_sample().position
		check(pos.distance_to(Vector3(-5,0,55) if home else link.SPAWN)<.25,"Arrival coordinates")
		player.held["up"]=true
		await frames(18)
		player.held.clear()
		check(net._presence_sample().position.z<pos.z-1.,"Walk inland")
		if home: check(not link.strip and link.snapshot.visible,"Release Island")
		if errors: break
	if not errors:
		player.global_position=Vector3(-5,.1,58.5)
		await frames(5)
		town._interact()
		link._failed=true
		await frames(6)
		check(not town.changing and not player.movement_locked and net.zone=="town" and link.snapshot.visible,"Abort and restore")
		# Even if the player boards at the lip, missing ground must not
		# commit the zone or leave the gangway up. Force a late readiness signal.
		var dock = town._ferry_landing()
		player.global_position = dock.to_global(Vector3(3.04,.61,2.78))
		await frames(5)
		town._interact()
		check(town.changing,"Board directly from the ramp")
		await frames(15)
		link._ready_frame = Engine.get_process_frames()+700
		await frames(420)
		check(link._hold>=1. and not town.changing and not link.on_island,"Timeout restores origin")
		check(not player.movement_locked and player.is_on_floor() and link.snapshot.visible and dock._boat.visible,"Safe recovery at ramp")
		check(not link.strip and net.zone=="town","No partial Island after timeout")
	print("Ferry errors ",errors)
	quit(1 if errors else 0)
