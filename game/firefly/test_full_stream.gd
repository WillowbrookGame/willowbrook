extends SceneTree
## --headless --fixed-fps 60 --script res://game/firefly/test_full_stream.gd -- --woods-full
const TOWN := preload("res://game/town.tscn")
var failures := 0
var town
var trail
var session
var walker


func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message+" at "+str(walker.position))


func frames(n: int) -> void:
	for i in n: await physics_frame


func walk(action: String, n: int) -> void:
	walker.held[action] = true
	await frames(n)
	walker.held.clear()
	await frames(2)


func tap(button: Button, cancel := false) -> void:
	check(button.is_visible_in_tree() and not button.disabled,"Visible "+button.text)
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = button.get_global_rect().get_center()
		event.index = 2
		event.pressed = down
		event.canceled = cancel and not down
		town._input(event)
		await frames(2)


func check_woods_buttons(w) -> void:
	var camp = w.camp
	var woods: Button = camp._camp
	var guide: Button = w.guide.launch
	check(woods.text=="Woods" and guide.text=="Trail map","Connected Woods labels")
	check(woods.position.y==guide.position.y and not woods.get_global_rect().intersects(guide.get_global_rect()),"Two distinct touch targets on one row")
	await tap(woods,true)
	check(not camp._layer.visible and not town.zone_modal,"Canceled Woods touch")
	var before: bool = camp.mine()[4]
	for lit in [before,not before]:
		check(not camp._lamp.visible and not w.bugs.pack.launcher.visible,"No extra shortcuts while exploring")
		await tap(woods)
		check(camp._layer.visible and town.zone_modal,"Touch opens Woods")
		var lamp: Button = camp._choices.get_child(1)
		check(lamp.text==("Lantern off" if lit else "Lantern on"),"Lantern choice reflects current state")
		lamp.pressed.emit()
		await frames(6)
		check(camp.mine()[4]!=lit and not town.zone_modal,"Lantern changes and releases controls")
	await tap(woods)
	var pack: Button = camp._choices.get_child(0)
	check(pack.text=="Backpack","Backpack in Woods")
	pack.pressed.emit()
	await frames(3)
	check(w.bugs.pack.layer.visible and town.zone_modal,"Woods opens Backpack")
	if w.bugs.pack.layer.visible: w.bugs.pack.close()
	await frames(3)
	await tap(w.guide.launch)
	check(w.guide.visible and town.zone_modal,"Touch opens Trail map")
	if w.guide.visible: w.guide.toggle()
	await frames(3)
	check(not town.zone_modal and town._touches._touches.is_empty(),"Walking controls released")


func check_skyline() -> void:
	var hills = town.get_node("TownLayout/TownScenery/Hills")
	for id in ["Skyline01", "Skyline02", "Skyline13"]:
		check(not hills.get_node(id).is_visible_in_tree(),"Hidden ridge "+id)


func _run() -> void:
	town = TOWN.instantiate()
	root.add_child(town)
	current_scene = town
	walker = town.player
	trail = town.crossing
	session = root.get_node("WillowbrookSession")
	if trail == null:
		push_error("Pass -- --woods-full after the script.")
		quit(1)
		return
	await frames(12)
	check_skyline()
	var cam = town.camera
	var far: float = cam.far
	var hud = town.get_node("WorldHUD")
	var pets = town.outdoor_pets
	pets.synchronize({"owned":[{"id":"test","species":"fox"}],"activeId":"test"})
	var fox = pets.get_node("OutdoorCompanion")
	check(trail.stage == trail.Step.EMPTY,"Nothing loaded on the Green")
	walker.position = Vector3(55,.09,-12)
	await frames(3)
	check(trail.stage==trail.Step.TREES,"Partial build")
	walker.position = Vector3(0,.09,-12)
	await frames(4)
	check(trail.stage==trail.Step.EMPTY and trail.world==null,"Cancel unfinished approach")
	for pending in ["audio","wheel","publish"]:
		walker.position = Vector3(55,.09,-12)
		for i in 90:
			await frames(1)
			if trail._job == pending: break
		check(trail._job == pending,"Reached setup before "+pending)
		walker.position = Vector3(0,.09,-12)
		await frames(4)
		check(trail.stage==trail.Step.EMPTY and trail.world==null,"Cancel before "+pending)
	town.look_yaw = -PI*.5
	walker.rotation.y = town.look_yaw
	await walk("up",534)
	check(walker.position.x>72 and walker.position.x<75,"East road from the Green")
	check(trail.stage == trail.Step.READY and session.zone=="town","Prepare before arrival without switching zones")
	print(trail.stats())
	await walk("up",110)
	check(trail.inside and absf(walker.position.z+12)>1.,"First bend")
	check(trail._next_band>0,"Progressive reveal")
	await walk("up",273)
	check(trail._next_band==trail.REVEAL.size(),"Fully revealed")
	check(trail._dusk.fog_mode==trail._env.fog_mode,"Shared fog mode")
	check(trail.inside and session.zone=="woods","Walk under arch")
	check_skyline()
	var w = trail.world
	check(w.player == walker and town.camera==cam and cam.far<=far,"Same walker and camera")
	check(hud==town.get_node("WorldHUD") and is_instance_valid(fox),"HUD and pet survive")
	town._request_world_jump()
	await frames(9)
	check(walker.position.y>.5,"Jump inside Woods")
	await frames(55)
	check(w.forest.tiles.size()<30 and w.forest.tiles.size()>0,"Only adjacent terrain loaded")
	check(w.forest.installed==5 and w.bugs!=null and w.camp.host!=null,"Collision and activities prepared")
	check(w.guide != null and not w.guide.visible,"Map starts closed")
	var map_key := InputEventKey.new()
	map_key.pressed=true
	map_key.physical_keycode=KEY_M
	check(not w.guide.handle(map_key),"Multiplayer shortcut is reserved")
	map_key.physical_keycode=KEY_T
	check(w.guide.handle(map_key),"Trail map shortcut")
	check(w.guide.visible and town.zone_modal,"Map suspends movement")
	w.guide.toggle()
	check(not town.zone_modal,"Map releases controls")
	await approach(Vector3(-10,.1,48),0,0)
	await frames(24)
	check(w._town_extra_prompt()=="Take bug net","Net is in the first clearing")
	await check_woods_buttons(w)
	await approach(Vector3(-19,.08,17.7),0,0)
	await frames(12)
	w.camp.act("sit")
	await frames(20)
	check(w.camp.pose()=="sit","Sit at Ember Camp")
	check(w.camp._lamp.text=="Roast" and not w.guide.launch.visible,"Seated camp action")
	await tap(w.camp._lamp)
	await frames(6)
	check(w.camp._lamp.visible and w.camp._lamp.text=="Turn stick","Touch starts roasting")
	town._request_world_jump()
	await frames(8)
	check(w.camp.pose()=="","Stand at Ember Camp")
	await approach(Vector3(-3,.08,7),0,104)
	check(w.local_walker().z < -6,"Cross the bridge")
	await approach(Vector3(-12,.08,7),0,104)
	check(w.local_walker().z < -6,"Wade across both banks")
	await approach(Vector3(-47,-.7,-16),PI*.5,53)
	check(w.local_walker().x < -53,"Reach the grotto")
	for i in [1,0,2,3]:
		var target := preload("res://game/firefly/repair.gd").target(i,true)
		if i==3:
			await approach(Vector3(38,.04,-22),0,26)
			check(town._interaction_text()=="Climb ladder","Ladder prompt")
			town._interact()
			await frames(102)
			check(walker.position.y>3.8 and walker.is_on_floor(),"Land on the deck")
		elif i!=1:
			await approach(target+Vector3(0,.09,4),0,24)
		check(town._interaction_text()=="Take paddle","Paddle %d prompt"%i)
		town._interact()
		await frames(3)
		check(w._held==i,"Lift paddle %d"%i)
		if i==3:
			await approach(Vector3(37,4.02,-27.42),PI*.5,11)
			check(town._interaction_text()=="Ride zipline","Zipline prompt")
			town._interact()
			await frames(163)
			check(w.local_walker().distance_to(w.forest.get_node("Landing").position)<1,"Ride zipline")
			check(w._held==i and walker.is_physics_processing(),"Carry on landing")
		await approach(Vector3(4,.09,10),0,38)
		check(town._interaction_text()=="Fit paddle","Mill prompt")
		town._interact()
		await frames(3)
		check(w._held==-1 and w._slots[i]==-1,"Fit paddle %d"%i)
	await frames(142)
	for point in [Vector3(-49,4.23,32),Vector3(57,7.23,-46),Vector3(50,.1,15)]:
		await approach(point,0,0)
		await frames(65)
		check(w.local_walker().distance_to(point)<.6 and walker.is_on_floor(),"Visit "+str(point))
	check(w._town_extra_prompt()!="Wildwater Rapids","The sign isn't a launch button")
	var village = w.forest.village
	for i in 2:
		var inside: Vector3 = w.VALLEY.CABINS[i]+Vector3(0,.1,-1.8)
		await approach(inside,0,0)
		await frames(42)
		check(village.rooms.has(i) and not village.rooms.has(1-i),"Stream one room")
		check(w._town_extra_prompt()==("Raft shop" if i==0 else "Field guide"),"Inside the cabin")
		town._interact()
		await frames(5)
		check(town.zone_modal and village.screen.display.mode==("shop" if i==0 else "guide"),"Cabin interaction")
		village.screen._command("menu")
		await frames(4)
		check(not town.zone_modal and town.camera.current,"Return to cabin")
	await approach(Vector3(46.2,.1,28.3),0,0)
	await frames(38)
	check(w._town_extra_prompt() in ["Say hello","Rescue mission"],"Reach habitat")
	town._interact()
	await frames(6)
	check(village.screen.display.mode=="visit","Visit animal")
	village.screen._command("mission")
	await frames(4)
	check(not town.zone_modal and village.mission==2,"Reserve rescue at the raft")
	await approach(Vector3(50,.1,11.85),0,0)
	await frames(42)
	check(w._town_extra_prompt()=="Wildwater Rapids","Launch at the river bend")
	town._interact()
	await frames(4)
	village.screen._command("rescue")
	await frames(12)
	check(village.screen.display.mode=="run" and village.screen.game.mission==2,"Launch rescue")
	village.screen._command("pause")
	village.screen._command("menu")
	await frames(6)
	check(not town.zone_modal and town.camera.current and w._town_extra_prompt()=="Wildwater Rapids","Back at the raft")
	check(w.forest.drops>0 and w.forest.loads>w.forest.tiles.size(),"Distant glades unloaded")
	check(w.forest.sights.has("landing") and not w.forest.sights.has("circle"),"Only local sights remain")
	check(w._festival==1. and w.woods_hunt_complete(),"Lantern show and hunt unlocked")
	var net_model = w.bugs.net.prop
	check(is_instance_valid(net_model),"Net attached")
	await approach(Vector3(0,.1,58),PI,303)
	check(not is_instance_valid(net_model),"Net model released at the arch")
	check(not trail.inside and session.zone=="town","Exit through arch")
	check(town._touches.zone_hud==null,"Detach Woods touch controls on return")
	await walk("up",325)
	check(trail.stage==trail.Step.EMPTY and not is_instance_valid(w),"Unload in Town")
	check(cam.environment==null and cam.far==far and trail._town_floor.mesh==trail._old_mesh,"Restore Town")
	check_skyline()
	walker.position=Vector3(63,.09,-12)
	town.look_yaw=-PI*.5
	walker.rotation.y=town.look_yaw
	await walk("up",386)
	check(trail.inside and trail.world.woods_hunt_complete(),"Reentry with progress")
	check(trail.world._slots.count(-1)==4,"Rebuilt wheel")
	await check_woods_buttons(trail.world)
	print(trail.stats())
	await approach(Vector3(0,.1,58),PI,303)
	await walk("up",325)
	town.queue_free()
	# Fixed-FPS physics runs faster than the audio mixer in headless tests.
	var deadline := Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<deadline:
		OS.delay_msec(5)
		await process_frame
	if not failures: print("PASS full Woods, bridge, ford, grotto, deck, zipline, wheel, unload and reentry")
	quit(failures)


func approach(at: Vector3, yaw: float, steps: int) -> void:
	walker.global_position=trail.world.to_global(at)
	walker.velocity=Vector3.ZERO
	town.look_yaw=trail.global_rotation.y+yaw
	walker.rotation.y=town.look_yaw
	await walk("up",steps)
