extends SceneTree
## Run with --fixed-fps 60 --script res://game/test_dive_door.gd -- --ferry-stream
var town
var door
var link
var net
var errors := 0


func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if ok: return
	errors += 1
	push_error(message)


func frames(n: int) -> void:
	for i in n: await physics_frame


func walk(key: String, n: int) -> void:
	town.player.held[key] = true
	await frames(n)
	town.player.held.clear()
	await frames(3)


func place(z: float) -> void:
	town.player.global_position = link.to_global(Vector3(-24.15,.1,z))
	town.player.velocity = Vector3.ZERO
	town.restore_walking_camera(PI)
	await frames(10)


func run() -> void:
	town = load("res://game/town.tscn").instantiate()
	root.add_child(town)
	current_scene = town
	await frames(10)
	link = town.ferry_link
	net = root.get_node("WillowbrookSession")
	var avatar = town.player
	var camera = town.camera
	link.return_from_shop()
	await frames(55)
	door = link.coast.dive_shop
	check(not door.shop and door.pieces.is_empty() and not door.inside and town._interaction_text()=="Open Dive Shop","No shop preparation on approach")
	town._interact()
	await frames(5)
	check(door.opening and door.swing>0. and not door.shop and not door.gate.disabled,"Move latch but keep gate solid while loading")
	await walk("down",32)
	check(not door.opening and door.swing==0. and not door.shop and door.pieces.is_empty(),"Walk away cancels partial load")
	await place(13.2)
	await walk("up",26)
	check(door._offset().z>0 and not door.gate.disabled,"Closed leaf blocks entry")
	var before: Vector3 = camera.global_position
	town._interact()
	await frames(100)
	check(door.shop and door.gate.disabled and door.swing==1.,"Open door from boardwalk")
	check(camera.global_position.distance_to(before)<.08 and town.arena_avatar.visible,"Steady view while opening")
	await walk("down",48)
	await frames(30)
	check(not door.gate.disabled and door.swing==0. and net.zone=="beach","Walk away closes door")
	await place(13.2)
	town._interact()
	await frames(60)
	await walk("up",14)
	await frames(60)
	check(door.gate.disabled and door.swing==1.,"Never close on someone standing in the passage")
	town.player.held.up = true
	for i in 38:
		await physics_frame
		check(town.arena_avatar.visible,"Keep shoulder camera through doorway")
	town.player.held.clear()
	await frames(30)
	check(door.inside and net.zone=="dive_shop" and not door.gate.disabled,"Walk inside and close")
	check(net._presence_sample().position.distance_to(door.shop.to_local(avatar.global_position))<.01,"Shop coordinates")
	check(town.player==avatar and town.camera==camera and not root.has_node("WillowbrookTravel"),"Same player and camera")
	town.player.global_position=door.shop.to_global(Vector3(-1.5,.1,0))
	await frames(10)
	check(town._interaction_text()=="Talk to Dive Master","Dive Master")
	town._interact()
	await frames(5)
	check(door.shop.is_modal_open(),"Open shop choices")
	# The fallback shop offers the gear preview. Open ocean keeps the
	# locker on the platform and uses this same self-contained view.
	door.shop.open_locker()
	await frames(8)
	var preview: WeakRef = weakref(door.shop._panel._stage.get_child(0))
	check(preview.get_ref().get_camera_3d()!=null and root.get_camera_3d()==camera,"Gear preview leaves the outdoor lens current")
	door.shop.close_modal()
	await frames(5)
	check(not preview.get_ref() and root.get_camera_3d()==camera,"Closing gear releases its preview")
	town.player.global_position=door.shop.to_global(Vector3(2.2,.1,3.2))
	await frames(8)
	check(town._interaction_text()=="Open door","Inside door prompt")
	town._interact()
	await frames(28)
	await walk("down",56)
	await frames(26)
	check(not door.inside and net.zone=="beach" and door.swing==0.,"Walk out and close")
	check(not door.shop.visible and not door.shop.can_process(),"Closed Dive Shop is dormant")
	check(not town.fishing_ui.actions_suspended and not town.indoor,"Fishing restored")
	town.player.global_position=link.to_global(link.SPAWN)
	await frames(12)
	check(not door.shop and not town.room,"Room released")
	await place(13.2)
	await frames(60)
	check(not door.shop and door.pieces.is_empty() and not door.gate.disabled and town._interaction_text()=="Open Dive Shop","No preparation on reapproach")
	town.first_person = true
	town._interact()
	await frames(100)
	check(door.shop and door.gate.disabled and not town.arena_avatar.visible and town.camera_distance==0.,"Reload on request, preserve first person")
	town.first_person = false
	# Finish on the far shore so the normal ferry teardown also retires
	# the shop, its displays and the Island sound players.
	avatar.global_position = link.to_global(Vector3(0,.84,39.5))
	await frames(18)
	town._interact()
	await frames(900)
	check(net.zone=="town" and not link.strip and not town.room,"Return to Town")
	await create_timer(.15).timeout
	print("Door errors ",errors)
	quit(1 if errors else 0)
