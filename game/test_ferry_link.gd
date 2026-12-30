extends SceneTree
## --headless --fixed-fps 60 --script res://game/test_ferry_link.gd -- --ferry-stream --woods-full --town-stream [--shared-world]
const POSTCARD := "TownLayout/TownScenery/Waterfront/DistantBeachSnapshot"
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
	check(not town.has_node(POSTCARD) and link.distant.visible,"Island visible from Town")
	check(link.distant.mesh.get_surface_count()==1 and link.distant.get_child_count()==0,"One visual surface")
	check(link.distant.mesh.get_faces().size()<=7500,"Distant triangle budget")
	var net = root.get_node("WillowbrookSession")
	var player = town.player
	var camera = town.camera
	var shared := "--shared-world" in OS.get_cmdline_user_args()
	var shuttle = town._ferry_landing()._boat.get_node("ShuttleArt")
	if shared: check(link.get_parent()==town.shared_world,"Island mounted under the outdoor world")
	for i in 6:
		var home := i%2==1
		player.global_position = town._ferry_landing().to_global(Vector3(0,.1,.7))
		await frames(8)
		check(town._interaction_text()==("Ferry to Town" if home else "Ferry to Island"),"Boarding prompt")
		town._interact()
		town._interact()
		check(town.changing and player.movement_locked,"Repeated tap")
		for frame in 1050:
			await physics_frame
			var full_shore: bool = link.strip!=null and link.strip.visible
			check(link.distant.visible!=full_shore,"Exactly one Island during boarding or sailing")
			check(not root.has_node("WillowbrookTravel"),"Unexpected card")
			if not town.changing: break
		await frames(8)
		print(i," ",net.zone," ",player.global_position," ",link.costs," hold ",link._hold)
		check(not town.changing and link.on_island!=home and player.is_on_floor(),"Crossing and ground")
		check(town.camera==camera and player==town.player and not player.movement_locked,"Release")
		if shared:
			var vessel = town._ferry_landing()._boat.get_node_or_null("ShuttleArt")
			check(is_instance_valid(shuttle) and vessel==shuttle and shuttle.is_visible_in_tree(),"Original shuttle at arrival")
			check(town.find_children("ShuttleArt","Node3D",true,false).size()==1,"No duplicate ferry")
		check(net.zone==("town" if home else "beach"),"Network zone")
		var pos: Vector3 = net._presence_sample().position
		check(pos.distance_to(Vector3(-5,0,55) if home else link.SPAWN)<.25,"Arrival coordinates")
		player.held["up"]=true
		await frames(18)
		player.held.clear()
		check(net._presence_sample().position.z<pos.z-1.,"Walk inland")
		if home:
			check(link.distant.visible and not link.strip and not town.has_node(POSTCARD),"Release Island")
			check(not town.beach and town.fishing_ui==null and not town.has_node("BeachFishing"),"Release fishing controls")
		elif i==0:
			await activities()
		if errors: break
	if not errors:
		player.global_position=Vector3(-5,.1,58.5)
		await frames(5)
		town._interact()
		link._failed=true
		await frames(6)
		check(link.distant.visible and not town.changing and not player.movement_locked and net.zone=="town" and not town.has_node(POSTCARD),"Abort and restore")
		# Even if the player boards at the lip, missing ground must not
		# commit the zone or leave the gangway up. Force a late readiness signal.
		var dock = town._ferry_landing()
		player.global_position = dock.to_global(Vector3(3.04,.61,2.78))
		await frames(5)
		town._interact()
		check(town.changing,"Board directly from the ramp")
		await frames(295)
		link._ready_frame = Engine.get_process_frames()+700
		await frames(650)
		check(link._hold>=1. and not town.changing and not link.on_island,"Timeout restores origin")
		check(not player.movement_locked and player.is_on_floor() and not town.has_node(POSTCARD) and dock._boat.visible,"Safe recovery at ramp")
		check(link.distant.visible and not link.strip and net.zone=="town","No partial Island after timeout")
	print("Ferry errors ",errors)
	quit(1 if errors else 0)


func activities() -> void:
	var player = town.player
	var shore = link.coast
	var sand = link.strip.get_node("IslandSand/Sand").material_override
	check(sand is ShaderMaterial and sand.get_shader_parameter("grain") is Texture2D,"Island sand grain")
	var space = player.get_world_3d().direct_space_state
	for point in [Vector3(-52,0,24),Vector3(40,0,36),Vector3(46,0,31),Vector3(-7,0,2),Vector3(18,0,29),Vector3(-42,0,31)]:
		var at = link.to_global(point)
		check(not space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP,at-Vector3.UP,1)).is_empty(),"Missing sand under "+str(point))
	for point in [Vector3(-55,0,39),Vector3(55,0,40),Vector3(25,0,38),Vector3(53,0,7),Vector3(5,0,41)]:
		var at = link.to_global(point)
		check(space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP,at-Vector3.UP,1)).is_empty(),"Invisible floor over cove or berth "+str(point))
	var inlet_ray := PhysicsRayQueryParameters3D.create(link.to_global(Vector3(25,.55,28)),link.to_global(Vector3(25,.55,37)),2)
	var rail: Dictionary = space.intersect_ray(inlet_ray)
	check(not rail.is_empty() and rail.collider.name=="ShoreGuard","Guard follows the inlet")
	const Beach = preload("res://game/beach_runtime.gd")
	for local in [shore.POLE,Vector3(32,.9,-7),shore.SHOP_NPC,shore.SLIDE_ENTRY]:
		player.global_position = link.to_global(local+Vector3.UP*.1)
		player.velocity = Vector3.ZERO
		await frames(24)
		check(player.is_on_floor(),"Walkable activity at "+str(local))
		match local:
			Beach.POLE:
				check(town._interaction_text()=="Pick up fishing pole","Pole in Island coordinates")
				town._interact()
				check(town.fishing_ui.game.equipped,"Equip pole")
				town.fishing_ui.put_away()
			Beach.SHOP_NPC:
				check(town._interaction_text()=="Talk to Marina","Kiosk prompt")
				check(shore._boats.is_empty(),"Distant boats retire")
			Beach.SLIDE_ENTRY:
				check(town._interaction_text()=="Ride the slide","Slide prompt")
				town._interact()
				await frames(295)
				check(link.to_local(player.global_position).distance_to(Vector3(-46.05,0,14.35))<.5 and player.is_on_floor(),"Slide landing")
			_:
				check(shore._boats.size()==2,"Charter hulls active")
