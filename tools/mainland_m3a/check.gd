extends SceneTree
var town
var body: CharacterBody3D
var failed := 0
var session
var flags := OS.get_cmdline_user_args()

func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	run.call_deferred()

func check(test: bool, detail: String) -> void:
	if not test:
		push_error(detail)
		failed += 1

func photo(label: String,yaw: float) -> void:
	if DisplayServer.get_name()=="headless": return
	for arg in flags:
		if not arg.begins_with("--mainland-dir="): continue
		var prior: float = town.look_yaw
		town.restore_walking_camera(yaw)
		await frames(10)
		await RenderingServer.frame_post_draw
		var path := arg.trim_prefix("--mainland-dir=")+"/"+label+".png"
		check(root.get_texture().get_image().save_png(path)==OK,"Screenshot "+label)
		town.restore_walking_camera(prior)
		break

func frames(n: int) -> void:
	for i in n: await physics_frame

func place(x: float,z: float,y:=.15) -> void:
	body.global_position = Vector3(x,y,z)
	body.velocity = Vector3.ZERO
	body.rotation.y = 0.
	town.look_yaw = 0.
	body.touch_motion = Vector2.ZERO
	await frames(100)
	print("Placed ",body.position," zone ",session.zone," grounded ",body.is_on_floor())

func walk(x: float,z: float,zone: String) -> void:
	var goal := Vector2(x,z)
	var first := body.position
	var lost := 0
	for i in ceili(Vector2(first.x,first.z).distance_to(goal)*11)+48:
		var shift := goal-Vector2(body.position.x,body.position.z)
		if shift.length()<.2: break
		body.touch_motion = shift.normalized().rotated(body.rotation.y)
		await physics_frame
		if not body.is_on_floor(): lost += 1
		if failed>3: break
	body.touch_motion=Vector2.ZERO
	await frames(6)
	print("Walk ",first," -> ",body.position," zone ",session.zone," unsupported ",lost)
	check(lost==0 and Vector2(body.position.x,body.position.z).distance_to(goal)<.3 and session.zone==zone and body.is_on_floor(),"Walk to "+str(goal)+" expected "+zone)

# Native exploration uses disposable public facades. Exercise real ownership
# and home access separately with the browser server's account fixtures.
class Streets extends Node:
	var zone := "town"
	var account
	var plot := -1
	var door = preload("res://game/interiors/walk_door.gd").new()
	func _ready():
		account = self
		add_child(door)
	func neighborhood_available(): return true
	func home_visits_available(): return true
	func town_vehicle_state(): return {}
	func neighborhood_count(): return 4
	func cross_block(_host): pass
	func cross_cedar(_host,entering): zone="neighborhood" if entering else "town"
	func clear_cedar(_first): pass
	func bind_cedar(_slot,_lot,_model): pass
	func cedar_status(_slot,_lot,_occupied): pass
	func saved_home(): return {}

func streets() -> void:
	var home := Streets.new()
	town.add_child(home)
	var lane = load("res://game/home/neighborhood/cedar_grove.gd").new()
	town.cedar = lane
	town.add_child(lane)
	lane.setup(town,home)
	var rows := []
	for i in 8:
		rows.append({"lot":i,"occupied":false,"variant":"starter","paint":"default","trees":false,"fence":false,"decor":false})
	lane.publish(rows)
	for i in range(1,4): lane.publish_street(i,[])
	for i in 4:
		var x := -152.-134.*i
		var side := 1 if i%2 else -1
		await place(x,-12+side*111)
		if i in [0,3]: await photo("street"+str(i),PI if side<0 else 0.)
		var front = lane._street(i).roads.get_node("Frontages").mesh
		check(front.get_surface_count()>0 and front.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()>0,"Keep street details")
		await walk(x,-12+side*88,"town")
		check(lane.current==i and lane.inside() and lane._ready_at(i),"Rear of loop "+str(i))
		await walk(x,-12+side*109,"town")
		check(not lane.inside(),"Leaving loop "+str(i))
	await place(-723,-98)
	var before := body.position
	lane.publish_street(4,[])
	await frames(35)
	check(body.position.distance_to(before)<.12,"Empty street displaced walker")
	lane.publish_street(4,rows)
	await frames(35)
	var after := body.position
	print("Growth ",before," -> ",after)
	check(after.distance_to(before)>.5 and after.distance_to(before)<9 and body.is_on_floor(),"Move only out of the new house")
	lane.publish_street(4,rows)
	await frames(15)
	check(body.position.distance_to(after)<.12,"Repeated street displaced walker")

func run() -> void:
	session = root.get_node("WillowbrookSession")
	town = load("res://game/town.tscn").instantiate()
	root.add_child(town)
	current_scene = town
	body = town.player
	await frames(20)
	if not town.mainland:
		push_error("Missing terrain")
		quit(1)
		return
	print("Ready ",body.position," bounds ",body.world_bounds," zone ",session.zone)
	for arg in flags:
		if not arg.begins_with("--mainland-dir="): continue
		var file := arg.trim_prefix("--mainland-dir=")+"/packets.json"
		if FileAccess.file_exists(file):
			var messages = JSON.parse_string(FileAccess.get_file_as_string(file))
			for m in messages:
				check(preload("res://game/network/browser/message_schema.gd").valid(m),"Decode "+m.zone)
			print("World packets ",messages.size())
	await place(-70,-12)
	await walk(-95,-12,"town")
	await streets()
	await place(-1312,-639)
	check(town.cedar._street(4).block==null,"Retire the last street")
	await walk(-1312,-620,"town")
	await place(-1794,-315)
	await walk(-1777,-315,"town")
	await place(-19.96,-183)
	body.touch_motion = Vector2.DOWN
	await frames(65)
	body.touch_motion = Vector2.ZERO
	print("North fence stop ",body.position)
	check(body.position.z< -176.5 and body.position.z> -178. and body.is_on_floor(),"Visible Airfield fence")
	await place(-26.8,-186)
	await photo("apron",PI)
	await walk(-26.8,-165,"airfield")
	var field = town.air_link.field
	check(not field.get_node("FlightBackdrop").visible and not field.get_node("Ferry").visible,"Apron backdrop")
	field.show_flight_backdrop(true)
	check(field.get_node("FlightBackdrop").visible and field.get_node("Ferry").visible,"Flight scenery")
	field.show_flight_backdrop(false)
	await walk(-26.8,-185,"town")
	await place(242,-12)
	await photo("east",PI/2.)
	check(town._forest() and town._forest().forest.open_banks,"Eastern Woods approaches must be clear")
	await walk(224,-12,"woods")
	await walk(240,-12,"town")
	await walk(224,-12,"woods")
	check(town.crossing.stats().loads==1,"Reentry should reuse the active Woods")
	await place(168,-15)
	await walk(181,-15,"woods")
	await walk(168,-15,"woods")
	await photo("bridge",-PI/2.)
	await place(168,12)
	await photo("ford",-PI/2.)
	await walk(181,12,"woods")
	await walk(168,12,"woods")
	await place(164.7,38)
	await photo("raft",-PI/2.)
	var woods = town._forest()
	var village = woods.forest.village
	var at: Vector3 = body.position
	print("Wildwater ",woods.local_walker()," ",village.prompt(woods.local_walker()))
	check(not village.screen and village.interact("Wildwater Rapids"),"Opt-in raft")
	await frames(15)
	if village.screen:
		village.screen._dismiss()
		await frames(12)
		check(not village.screen and body.position.distance_to(at)<.1 and town.camera.current,"Dock return")
	else: check(false,"Open Wildwater")
	await place(78,51)
	await walk(85,54,"town")
	await photo("trail",-PI/2.)
	for pt in town.skyhill_trail.ridge.PATH.slice(3,18):
		await walk(pt.x,pt.z,"town" if pt.x<200 else "skyhill")
	await walk(354,62,"skyhill")
	await photo("skyhill",0.)
	print("Deck ",town.skyhill_trail.park," campus ",town.skyhill_trail.campus)
	var link = town.skyhill_trail
	check(link.park!=null and link.campus!=null and not link.academy,"Academy requires the cable")
	await walk(354,56.88,"skyhill")
	if link.park and link._visiting:
		link.park.walker.global_position = link.park.walker.get_parent().to_global(link.park.ACADEMY_STOP+Vector3(.2,.04,0))
		await frames(12)
		link.park._visit_academy()
		check(link.park._instructor.panel.visible,"License check")
		link.park._leave_instructor()
		link.park._license.licensed = true
		link.park._visit_academy()
		await frames(520)
		check(link.academy!=null,"Cable arrival")
		if link.academy:
			link.academy._go_back()
			await frames(520)
			check(not link.academy,"Cable return")
			print("License, round trip ",link.park)
			link.park.walker.global_position = link.DOOR-Vector3(0,0,.22)
			link.leave(false)
			await frames(45)
			print("Exit ",body.position," grounded ",body.is_on_floor()," camera ",town.camera.current)
			check(body.is_on_floor() and town.camera.current,"Walk off deck")
			await walk(354,63,"skyhill")
	else: check(false,"Deck entry")
	await place(-95,-12)
	await walk(-70,-12,"town")
	check(not town._forest() and not town.air_link.field and not town.skyhill_trail.park,"Retire distant districts")
	print("Failures ",failed)
	town.queue_free()
	await frames(2)
	quit(mini(failed,1))
