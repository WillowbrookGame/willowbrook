extends SceneTree
## Isolated native playground. No browser account, server connection or exported flags.
var town
var field
var body: CharacterBody3D
var dir: String
var failures := 0
var started := Time.get_ticks_usec()
var previous := 0
var gaps := []
var flags := OS.get_cmdline_user_args()
var info: Dictionary

func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	dir = flags[0]
	info = JSON.parse_string(FileAccess.get_file_as_string(dir+"/index.json"))
	boot.call_deferred()

func check(ok: bool, msg: String) -> void:
	if not ok:
		push_error(msg)
		failures += 1

func stamp() -> void:
	var t := Time.get_ticks_usec()
	if previous: gaps.append((t-previous)/1000.)
	previous = t

func stats(label: String) -> void:
	if gaps.is_empty(): return
	gaps.sort()
	print(label," frames ",gaps.size()," p95 ms ",gaps[floori(.95*gaps.size())]," max ms ",gaps.back())
	gaps.clear()

func boot() -> void:
	process_frame.connect(stamp)
	town = load("res://game/town.tscn").instantiate()
	root.add_child(town)
	current_scene = town
	body = town.player
	if not town.shared_world:
		push_error("Run with --town-stream --shared-world and the native Town bakes")
		quit(1)
		return
	print("Town ready ms ",(Time.get_ticks_usec()-started)/1000.)
	var baseline := "--baseline" in flags
	if not baseline:
		var at := Time.get_ticks_usec()
		field = load("res://tools/mainland_m2/mainland.gd").new()
		town.shared_world.add_child(field)
		field.install(town,dir)
		print("Mainland attach ms ",(Time.get_ticks_usec()-at)/1000.)
	if DisplayServer.get_name()=="headless":
		await physics_frame
		await process_frame
	else:
		await RenderingServer.frame_post_draw
	print("Town first frame ms ",(Time.get_ticks_usec()-started)/1000.)
	for i in 48: await process_frame
	print("Town 48 frames ms ",(Time.get_ticks_usec()-started)/1000.)
	stats("Town")
	if not baseline:
		streets()
		for i in 10: await physics_frame
		stats("Street fixture")
		if "--play" in flags:
			await place(Vector2(-554,-12))
			return
		if "--views" in flags:
			await views()
		else:
			await exercise()
		print("Detail loads ",field.loads," drops ",field.drops," peak ",field.peak)
	print("M2 failures ",failures)
	town.queue_free()
	await process_frame
	quit(mini(1,failures))

func streets() -> void:
	# Same four authored road kits as Cedar Grove. No fabricated home records.
	var kit = load("res://game/home/neighborhood/cedar_grove.gd")
	var first = kit.new()
	first.town = town
	first.lane = town.get_node("NeighborhoodLane")
	first.position = kit.ORIGIN
	town.shared_world.add_child(first)
	first.set_process(false)
	first._roads(true)
	for i in range(1,4):
		var street = kit.new()
		street.town = town
		street.lane = first.lane
		street.offset = i*8
		street.art = kit.ART[i]
		street.grove = first
		street.position = kit.STEP*i
		first.add_child(street)
		street.set_process(false)
		first.extensions.append(street)
	for i in 4:
		var street = first._street(i)
		street.imports.append(load(kit.ROOT+"neighborhood_block.tscn"))
		if i:
			street.imports.append(load("res://game/town_assets/town-road-art/%s-road-art.glb"%street.art))
		street._build()
		street._lawn(i<3)
		street.block.get_node("Ground").free()
		street.block.show()
		street.roads.show()
		if i: street.bend.show()
		if i==1: street._maples()
		else: street._common()

func hit(p: Vector2) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(Vector3(p.x,100,p.y),Vector3(p.x,-8,p.y),1)
	query.exclude = [body.get_rid()]
	return body.get_world_3d().direct_space_state.intersect_ray(query)

func flat() -> Vector2:
	return Vector2(body.position.x,body.position.z)

func place(p: Vector2, lift:=.08) -> void:
	var h := hit(p)
	check(not h.is_empty(),"Missing support "+str(p))
	if h.is_empty(): return
	body.position = h.position+Vector3.UP*lift
	body.velocity = Vector3.ZERO
	body.touch_motion = Vector2.ZERO
	body.rotation.y = 0
	town.look_yaw = 0.
	for i in 18: await physics_frame

func walk(goal: Vector2) -> void:
	var start := flat()
	var missed := 0
	var max_error := 0.
	for i in ceili(start.distance_to(goal)*10)+80:
		if flat().distance_to(goal)<.18: break
		var wish := (goal-flat()).normalized()
		body.touch_motion = wish.rotated(body.rotation.y)
		await physics_frame
		if not body.is_on_floor(): missed+=1
		var floor_hit := hit(flat())
		if floor_hit.is_empty():
			check(false,"Hole at "+str(body.position))
			break
		max_error = maxf(max_error,absf(body.position.y-floor_hit.position.y))
	body.touch_motion = Vector2.ZERO
	for i in 8: await physics_frame
	print("Walk ",start," to ",goal," ended ",body.position," airborne ",missed," error ",max_error)
	check(flat().distance_to(goal)<.26 and body.is_on_floor() and missed==0 and max_error<.08,"Traversal "+str(goal))

func exercise() -> void:
	await place(Vector2(-554,-12))
	await walk(Vector2(-554,-149))
	await walk(Vector2(-612,-192))
	await walk(Vector2(-627,-207.5))
	await walk(Vector2(-612,-192))
	await walk(Vector2(-554,-149))
	stats("Diagonal")
	await walk(Vector2(-627,-207.5))
	await walk(Vector2(-691,-172))
	await walk(Vector2(-636,-44))
	await walk(Vector2(-638,69))
	await walk(Vector2(-604,86))
	await walk(Vector2(-652,144))
	await walk(Vector2(-604,86))
	stats("Coast")
	# Short landings, seam stops and reversals on the other three coasts.
	for point in [Vector2(-1980,0),Vector2(-752,-1200),Vector2(564,-144)]:
		await place(point,5.)
		for i in 60: await physics_frame
		check(body.is_on_floor(),"Vertical approach "+str(point))
		await walk(point+Vector2(13,-7))
		await walk(point)
	stats("Other shores")
	await place(Vector2(-716,-173))
	await walk(Vector2(-756,-178))
	await walk(Vector2(-716,-173))
	stats("Meadow")

	await place(Vector2(-846,-153))
	# Pause on a mesh boundary, walk away from the loop and reverse.
	await walk(Vector2(-852,-156))
	for i in 45: await physics_frame
	check(body.is_on_floor(),"Stopped on cell seam")
	await walk(Vector2(-846,-153))
	# A high crossing. Use the real trail control points on a climb.
	await place(Vector2(-913,-994))
	await walk(Vector2(-831,-1040))
	await walk(Vector2(-913,-994))
	stats("Ridge")
	await board()
	await glide()
	await jet()
	await probes()

func board() -> void:
	await place(Vector2(-554,-35))
	var board = load("res://game/skatepark/skate_motion.gd").new()
	body.set_physics_process(false)
	board.begin(0.)
	var misses := 0
	for i in 530:
		board.step(body,1./60.,Vector2.UP)
		if not body.is_on_floor(): misses += 1
		await physics_frame
	body.set_physics_process(true)
	print("Skate motion ",body.position," misses ",misses)
	check(misses==0 and body.position.z< -130,"Board to park")
	stats("Board")

func glide() -> void:
	# Use a real Bank launch, then seed the approach over a high meadow.
	var pilot = town.town_flight
	var origin: Vector3 = pilot._spot.to_global(Vector3(0,.02,1.35))
	body.position = origin
	body.velocity = Vector3.ZERO
	for i in 18: await physics_frame
	check(pilot._at_bank(),"Launch fixture")
	pilot._start()
	pilot.state = pilot.State.FLYING
	field.freeze_detail = true
	var target := hit(Vector2(-840,-1040))
	pilot.flight.reset(target.position+Vector3(0,7,32),0.)
	pilot._place()
	var landed := false
	for i in 550:
		await physics_frame
		if pilot.state == pilot.State.LANDING: landed = true
		if not pilot.active(): break
	field.freeze_detail = false
	for i in 12: await physics_frame
	print("Glider ",body.position," runout ",landed)
	check(landed and body.is_on_floor() and body.position.y>25 and body.position.x< -800,"Glider touchdown with detail stalled")
	stats("Glider")

func jet() -> void:
	var gear = town.flight_gear
	var data: Dictionary = town.profile.snapshot()
	data.backpack.items.jetpack = 1
	data.backpack.selected = "jetpack"
	check(town.profile.commit(data),"Temporary backpack")
	gear.has_jetpack = true
	await place(Vector2(-797,-1040))
	var base := body.position.y
	var height := base
	gear._mouse_boost = true
	for i in 230:
		await physics_frame
		height = maxf(height,body.position.y)
		var above := body.position.y-base
		gear._mouse_boost = i<51 or (body.velocity.y< -3.7 and above<2.4)
		if i>54 and not gear.flying: break
	gear._mouse_boost = false
	print("Jetpack ",body.position," climb ",height-base," hard landing ",gear.falling)
	check(height>base+3. and body.is_on_floor() and not gear.flying and not gear.falling,"Jetpack soft landing")
	stats("Jetpack")

func probes() -> void:
	var count := 0
	for row in info.paths:
		for i in range(1,row.size()):
			var a := Vector2(row[i-1][0],row[i-1][1])
			var b := Vector2(row[i][0],row[i][1])
			var n := ceili(a.distance_to(b)/2)
			for j in n:
				var p := a.lerp(b,float(j)/n)
				var h := hit(p)
				check(not h.is_empty() and h.position.y>-.16 and h.normal.y>.71,"Trail support "+str(p))
				count+=1
	print("Path rays ",count)
	# Query only the field here so a waterfront prop cannot mask a seam.
	var rows = JSON.parse_string(FileAccess.get_file_as_string(dir+"/probes.json"))
	var floor_body: StaticBody3D = field.get_node("Mainland/Relief")
	var space := floor_body.get_world_3d().direct_space_state
	var max_delta := 0.
	var misses := 0
	for row in rows:
		var at := Vector3(row[0],100,row[1])
		var q := PhysicsRayQueryParameters3D.create(at,at-Vector3.UP*110,1)
		var excluded := [body.get_rid()]
		var contact: Dictionary
		for j in 8:
			q.exclude = excluded
			contact = space.intersect_ray(q)
			if contact.is_empty() or contact.collider==floor_body: break
			excluded.append(contact.rid)
		if contact.is_empty() or contact.collider!=floor_body:
			if misses<4: print("Missing at ",at)
			misses+=1
		else:
			max_delta = maxf(max_delta,absf(contact.position.y-row[2]))
	print("Coast rays ",rows.size()," misses ",misses," max delta ",max_delta)
	check(not misses and max_delta<.01,"Shore and host agreement")

func views() -> void:
	for overlay in town.find_children("*","CanvasLayer",true,false): overlay.hide()
	var lens := Camera3D.new()
	town.shared_world.add_child(lens)
	lens.far = 3500
	lens.fov = 62
	lens.make_current()
	var photos := {
		"birch":[Vector3(-522,57,69),Vector3(-554,0,-60)],
		"trail":[Vector3(-702,24,-136),Vector3(-799,3,-234)],
		"coast":[Vector3(-682,27,207),Vector3(-608,1,97)],
		"lookout":[Vector3(-817,81,-1062),Vector3(-1070,4,-632)],
		"meadow":[Vector3(-720,6,-176),Vector3(-854,1,-155)],
		"ridge":[Vector3(-988,109,-803),Vector3(-800,44,-1022)]}
	for tag in photos:
		var p: Vector3 = photos[tag][0]
		await place(Vector2(-652,144) if tag=="coast" else Vector2(p.x,p.z))
		lens.global_position = p
		lens.look_at(photos[tag][1])
		for step in 24: await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		check(image.save_png(dir+"/../"+tag+".png")==OK, "Screenshot "+tag)
		stats(tag)
