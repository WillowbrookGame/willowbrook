extends SceneTree
const BAG := preload("res://game/inventory/backpack.gd")
const LIC := preload("res://game/skyhill/license_progress.gd")
const LAYOUT := preload("res://game/town_layout.gd")
const PROFILE := preload("res://game/progression/profile.gd")
const WING_MESH := "res://game/skyhill/art/hang-glider.glb"
const PACK_MESH := "res://game/jetpack/art/pilot-jetpack.glb"
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		errors += 1
		push_error(why)

func frames(n: int) -> void:
	for i in n: await physics_frame

func award(license: LIC, n: int) -> void:
	for i in n: check(license.record_pass(i),"record test")
	check(license.award_license(),"award license")

func buy_button(room: Node3D, name: String) -> Button:
	for b: Button in room.fields.find_children("*","Button",true,false):
		if b.text.begins_with(name): return b
	return null

func at(map: Node3D, p: Vector3, yaw := 0.0) -> void:
	map.player.global_position = p
	map.player.velocity = Vector3.ZERO
	map.look_yaw = yaw
	map.player.rotation.y = yaw
	await frames(10)

func pad(down: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = 42
	ev.button_index = JOY_BUTTON_A
	ev.pressed = down
	root.push_input(ev)

func menu_button(button: JoyButton, down := true) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = 42
	ev.button_index = button
	ev.pressed = down
	root.push_input(ev)

func tap_menu(button: JoyButton) -> void:
	menu_button(button)
	menu_button(button,false)

func menu_axis(value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = 42
	ev.axis = JOY_AXIS_LEFT_Y
	ev.axis_value = value
	root.push_input(ev)

func lateral(value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = 42
	ev.axis = JOY_AXIS_LEFT_X
	ev.axis_value = value
	root.push_input(ev)

func ray(world: Node3D,p: Vector3) -> Dictionary:
	return world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*35.0,p-Vector3.UP,1,[world.player.get_rid()]))

func run() -> void:
	if not OS.get_user_data_dir().contains("flight-gear-fixture"):
		quit(1)
		return
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	await frames(4)
	var progress: RefCounted = town.profile
	var seeded: Dictionary = progress.snapshot()
	seeded.stars = 300
	check(progress.commit(seeded),"seed Stars")
	check(town.town_flight._spot.get_child_count() == 0,"Bank deck does not have a parked loaner")
	var door: Vector3 = LAYOUT.BUSINESS_DOORS.store
	await at(town,door+Vector3(0,.03,-1.3))
	town._interact()
	await scene_changed
	var indoors := current_scene
	await at(indoors,Vector3(0,.03,-1.55))
	tap_menu(JOY_BUTTON_X)
	await frames(3)
	var room: Node3D = indoors.room
	var gear_shop := buy_button(room,"Shop Flight Gear")
	check(gear_shop != null,"Shop opens in real shopkeeper UI")
	if gear_shop == null:
		quit(1)
		return
	check(root.gui_get_focus_owner() == gear_shop,"Controller X opens Store and focuses Flight Gear")
	tap_menu(JOY_BUTTON_A)
	await frames(3)
	check(room.active_panel == "gear","A activates the highlighted menu item")
	check(room.art.get_node("FlightGearDisplay").get_child_count() == 4,"Both models and shelf labels visible")
	var display: Node3D = room.art.get_node("FlightGearDisplay")
	check(display.get_child(0).scene_file_path == WING_MESH,"Shop displays the same glider mesh as flight")
	var shop_pack := display.get_child(2) as Node3D
	check(shop_pack.scene_file_path == PACK_MESH and (shop_pack.basis * Vector3.FORWARD).dot(Vector3.BACK) > .9,"Shop shows the jetpack badge toward the counter")
	check(buy_button(room,"Hang Glider").disabled and buy_button(room,"Jetpack").disabled,"Both products have independent license gates")
	check(root.gui_get_focus_owner().text == "Back to General Store","Both locked products are skipped")
	tap_menu(JOY_BUTTON_B)
	await frames(3)
	check(room.active_panel == "store","B backs out one level")
	tap_menu(JOY_BUTTON_A)
	await frames(2)
	room._buy_gear("jetpack")
	check(progress.snapshot().stars == 300,"Rejected action does not debit Stars")
	award(LIC.new("local"),3)
	room._flight_gear_menu(false)
	await frames(3)
	check(not buy_button(room,"Hang Glider").disabled and buy_button(room,"Jetpack").disabled,"Glider license unlocks only the glider")
	menu_axis(1.0)
	check(root.gui_get_focus_owner().text == "Back to General Store","Stick moves one item and skips locked Jetpack")
	menu_axis(.8)
	check(root.gui_get_focus_owner().text == "Back to General Store" and indoors.player.gamepad_motion.is_zero_approx(),"A held stick neither repeats nor moves the character")
	menu_axis(0.0)
	tap_menu(JOY_BUTTON_DPAD_UP)
	check(root.gui_get_focus_owner() == buy_button(room,"Hang Glider"),"D-pad highlights the available glider")
	menu_button(JOY_BUTTON_A)
	await frames(3)
	menu_button(JOY_BUTTON_A)
	check(room.active_panel == "gear","Held A does not also activate the next panel")
	menu_button(JOY_BUTTON_A,false)
	check(progress.snapshot().stars == 240 and progress.snapshot().backpack.items.has("hang_glider"),"Actual glider checkout buys and persists")
	award(LIC.new("local","","jetpack",6),6)
	room._flight_gear_menu(false)
	await frames(3)
	check(not buy_button(room,"Jetpack").disabled,"Jetpack license unlocks pack")
	tap_menu(JOY_BUTTON_A)
	room._buy_gear("jetpack")
	var reloaded := PROFILE.new()
	check(reloaded.snapshot().stars == 120 and reloaded.snapshot().backpack.items.size() == 2,"Both gear and correct debit survive reload and duplicate call")
	tap_menu(JOY_BUTTON_B)
	await frames(3)
	tap_menu(JOY_BUTTON_B)
	check(not room.is_modal_open() and not indoors.player.movement_locked and indoors.player.jump_buffer == 0.0,"B closes and restores walking without jumping")
	await at(indoors,Vector3(0,.04,6.6))
	indoors._interact()
	await scene_changed
	town = current_scene
	var glider = town.town_flight
	var pack = town.flight_gear
	var bag = town.backpack.model
	bag.choose("hang_glider")
	await at(town,Vector3(0,.04,2.5))
	check(glider.prompt().is_empty(),"Flat ground cannot launch a glider")
	var scenery: Node3D = town.get_node("TownLayout/TownScenery")
	for name: String in ["WillowLibrary","SunnyCafe","TownStore","WillowBank","PetVet","BeautySalon","../PaintballExterior/PaintballWarehouseExterior","../StarterHomes/HouseExterior_1"]:
		var shop: Node3D = scenery.get_node("ShopsAndLots/"+name)
		check(shop.has_node("RoofSurface"),"Missing mesh roof collision: "+name)
		var point := shop.global_position if not name.contains("StarterHomes") else LAYOUT.HOME_DOORS[0]+Vector3(0,0,-3.0)
		var hit := ray(town,point)
		check(not hit.is_empty() and hit.position.y > 2.5,"Roof ray hit a building: "+name)
		print(name," roof ray at ",hit.get("position"))
	for i in range(1,LAYOUT.HOME_DOORS.size()):
		var p: Vector3 = LAYOUT.HOME_DOORS[i]+Vector3(0,0,-3.0)
		var hit := ray(town,p)
		check(not hit.is_empty() and hit.position.y>2.5,"Starter home %d has a usable roof" % (i+1))
	for style in ["cottage","family"]:
		var state: Dictionary = progress.snapshot()
		state.home = {"plot":0,"variant":style}
		check(town.profile_commit(state),"Fixture selected "+style)
		await frames(4)
		var upgraded := ray(town,LAYOUT.HOME_DOORS[0]+Vector3(0,0,-3.0))
		check(not upgraded.is_empty() and upgraded.position.y>4.0 and upgraded.collider.name=="RoofSurface",style+" upgrade roof hits visible art")
	var arcade := ray(town,Vector3(0,0,-51))
	check(not arcade.is_empty() and arcade.position.y > 3.3,"The Arcade roof itself is solid")
	bag.choose("jetpack")
	await frames(3)
	var start_y: float = town.player.global_position.y
	check(is_instance_valid(pack.own_pack) and pack.own_pack.visible and pack.own_pack.get_child(0).scene_file_path == PACK_MESH,"Purchased jetpack equips the shop mesh")
	lateral(.65)
	await frames(12)
	check(town.arena_animation.current_animation in [&"walk", &"sprint"],"Pilot is mid-stride before boost")
	pad(true)
	await frames(3)
	var flight_start_view: float = pack._view_heading
	var boot_rig: Skeleton3D = pack._air._rig
	for label in pack._air.BONES:
		var boot := boot_rig.find_bone(label)
		var down := (boot_rig.global_basis*boot_rig.get_bone_global_pose(boot).basis*Vector3.DOWN).normalized()
		check(down.dot(Vector3.DOWN)>.97,"Takeoff drops the boot below the pilot instead of holding its walk angle")
	lateral(0.0)
	await frames(132)
	check(absf(angle_difference(flight_start_view,pack._view_heading))>.12,"Town camera eases behind the pilot instead of holding the takeoff heading")
	check(pack.flying and town.player.global_position.y > start_y + 6.0,"Controller boost climbs from ordinary ground")
	pad(false)
	for i in 240:
		await physics_frame
		if pack.falling: break
	print("Crash check: height=",town.player.global_position.y," velocity=",town.player.velocity," flying=",pack.flying," falling=",pack.falling)
	check(not pack.flying and pack.falling,"Hard landing falls and retains the jetpack")
	await frames(140)
	check(not pack.falling and town.player.is_on_floor() and bag.snapshot().items.has("jetpack"),"Walking and ownership intact after crash")
	# Fly beyond the ground collider at the southern waterfront, still inside Town bounds.
	pad(true)
	await frames(38)
	check(pack.flying,"Can take off after a hard landing")
	town.player.global_position = Vector3(30,4,61.5)
	pad(false)
	await frames(180)
	check(town.player.is_on_floor() and town.player.global_position.y >= -.1 and not pack.flying and not pack.falling,"Landing past the shore returns to solid ground")
	check(not town.player.movement_locked and pack.enabled() and town.backpack.launcher.is_visible_in_tree(),"Water recovery restores controls and keeps equipped gear")
	town.backpack.launcher.pressed.emit()
	check(town.backpack.is_open(),"Backpack opens immediately after recovery")
	town.backpack.close()
	await frames(3) # Let the controls see neutral input after closing the menu.
	pad(true)
	await frames(45)
	check(pack.flying and town.player.global_position.y > 1.0,"Jetpack boosts again after recovery")
	pad(false)
	await frames(180)
	var shop := scenery.get_node("ShopsAndLots/SunnyCafe") as Node3D
	var top := ray(town,shop.global_position)
	if not top.is_empty():
		await at(town,Vector3(top.position.x-5.5,.04,top.position.z))
		pad(true)
		for i in 220:
			await physics_frame
			if town.player.global_position.y > top.position.y+1.6: break
		lateral(1.0)
		for i in 80:
			await physics_frame
			if town.player.global_position.x >= top.position.x-.35: break
		lateral(0.0)
		pad(false)
		var brake := false
		for i in 310:
			await physics_frame
			if not pack.flying: break
			var vy: float = town.player.velocity.y
			if not brake and vy < -3.8:
				brake = true
				pad(true)
			elif brake and vy > -2.0:
				brake = false
				pad(false)
		pad(false)
		check(town.player.is_on_floor() and town.player.global_position.y > 8 and not pack.falling,"Fly from the street, brake, and land safely on the cafe roof")
		bag.choose("hang_glider")
		# Find a valid edge on this roof and launch using the same action as players.
		var edge := false
		for yaw: float in [0.0,PI/2,PI,PI*1.5]:
			for distance: float in [1.25,1.65,1.95,2.25,2.55,2.8]:
				var p: Vector3 = top.position+Vector3.FORWARD.rotated(Vector3.UP,yaw)*distance
				var h := ray(town,p)
				if h.is_empty() or h.position.y < 8: continue
				await at(town,h.position+Vector3.UP*.05,yaw)
				if not glider.prompt().is_empty():
					town._interact()
					edge = glider.active()
					if edge: break
			if edge: break
		check(edge,"Equipping owned glider allows takeoff at a non-bank roof edge")
		await frames(12)
		check(glider.state == glider.State.FLYING,"Personal wing clears the non-bank roof")
		check(glider._glider.get_node("Sail").scene_file_path == WING_MESH,"Purchased glider flies with the shop sail")
	change_scene_to_file("res://game/beach.tscn")
	await scene_changed
	await frames(10)
	var island := current_scene
	check(island.backpack.model.snapshot().items.size() == 2 and island.flight_gear.has_jetpack,"Both items transfer to the island")
	var island_roofs := island.get_node("BeachLayout").find_children("RoofSurface","StaticBody3D",true,false)
	check(island_roofs.size() == 4,"Four island buildings have roof geometry")
	island.backpack.model.choose("jetpack")
	await frames(4)
	pad(true)
	await frames(55)
	pad(false)
	check(island.flight_gear.flying and island.player.global_position.y > 1.7,"Owned jetpack flies on the island")
	change_scene_to_file("res://game/skyhill/skyhill.tscn")
	await scene_changed
	await frames(12)
	var park := current_scene
	var park_ground: float = park.walker.global_position.y
	pad(true)
	await frames(60)
	pad(false)
	check(park._pack_flying and park.walker.global_position.y > park_ground+2.0,"Personal pack flies in Skyhill too")
	park._reset_personal_pack(true)
	await frames(12)
	park._swap_pack()
	check(not park._pack_selected,"Switch from pack to glider while grounded in Skyhill")
	park.walker.global_position = park.walker.mount.global_position
	await frames(8)
	park._action()
	check(park.state == park.State.FLYING and park.goals.active_route == -2 and not park.landing_target.visible,"Personal Skyhill flight starts without rings or the landing test")
	set_meta("jetpack_academy_visit", {"avatar":"male-beau","style":"---3-1"})
	change_scene_to_file("res://game/jetpack/academy.tscn")
	await scene_changed
	await frames(10)
	var academy := current_scene
	check(academy._own_pack and academy._own_wing,"Academy recognizes both purchases")
	academy.walker.global_position = Vector3(-11,3.78,7.65)
	academy.walker.body.rotation.y = 0.0
	await frames(10)
	check(not academy._wing_option.is_empty(),"Academy hangar roof can be used as a glider launch")
	academy._interact()
	check(academy.mode == academy.Mode.GLIDE and academy.markers.get_child_count() == 0,"Academy glider flight doesn't activate training")
	var pilot: Node3D = academy._wing_view.get_node("RiderAnchor").get_child(0)
	check(pilot.get_meta("player_look","") == "Beau" and pilot.get_meta("style","") == "---3-1", "The Academy wing uses the visiting pilot's outfit")
	if errors == 0: print("PASS personal flight gear: store, ownership, controller boost, roofs and non-bank launch")
	quit(errors)
