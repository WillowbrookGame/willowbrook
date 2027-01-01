extends SceneTree
## Run on a disposable imported checkout with -- <survey --geometry JSON>.
## Only inspects existing scenes. Does not alter collision, travel or saves.

const Ridge = preload("res://game/skyhill/ridge.gd")
const Street = preload("res://game/home/neighborhood/street_layout.gd")
const Sight = preload("res://game/skatepark/skate_camera.gd")
const Shore = preload("res://game/ferry_shore.gd")

var errors := 0
var coast := PackedVector2Array()

func check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var survey = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var plan = survey.source
	for v in survey.rim:
		coast.append(Vector2(v[0],v[1]))
	check(not Geometry2D.triangulate_polygon(coast).is_empty(), "Coast triangulation")
	for p in [Shore.TOWN_BERTH.position, Vector2(Shore.TOWN_BERTH.end.x,Shore.TOWN_BERTH.position.y)]:
		check(Array(coast).any(func(v): return v.is_equal_approx(p)), "Original quay corner changed")
	check(not Geometry2D.is_point_in_polygon(Shore.TOWN_BERTH.get_center(),coast),"Berth filled")
	check(Street.COUNT == survey.streets.size(),"Street count")
	for i in Street.COUNT:
		var p := Street.ORIGIN+Street.STEP*i
		var j = survey.streets[i].junction
		check(is_equal_approx(p.x-8.,j[0]) and is_equal_approx(p.z+(8.5 if i%2==0 else -8.5),j[1]),"Junction %d moved"%i)
	var ridge = Ridge.new()
	var min_gap := INF
	for i in ridge.line.size():
		for side in [-1.,1.]:
			var edge: Vector3 = ridge._edge(i,side*Ridge.HALF)
			var p := Vector2(edge.x,edge.z)
			check(Geometry2D.is_point_in_polygon(p,coast),"Skyhill over water at %s"%p)
			for j in coast.size():
				min_gap=minf(min_gap,p.distance_to(Geometry2D.get_closest_point_to_segment(p,coast[j-1],coast[j])))
	print("Skyhill path edges ",ridge.line.size()*2," minimum land margin ",min_gap)
	ridge.free()
	var park := load("res://game/skatepark/skatepark_layout.tscn").instantiate() as Node3D
	park.position=Vector3(plan.park.origin[0],0.,plan.park.origin[1])
	root.add_child(park)
	await physics_frame
	await physics_frame
	var r=plan.park.reserve
	var site := Rect2(r[0],r[1],r[2]-r[0],r[3]-r[1])
	var limits := site.grow(-Sight.DISTANCE-Sight.CLEARANCE)
	var bounds := AABB(park.position,Vector3.ZERO)
	var pieces := 0
	var backdrops := 0
	for n in park.find_children("*","MeshInstance3D",true,false):
		if n.mesh==null: continue
		var b: AABB = n.global_transform*n.get_aabb()
		# The four unplayable grass sheets are replaced by continuous ground in M4.
		if n.get_parent()==park.get_node("Landscape") and n.name in [&"BackdropGrass",&"EastBackdropGrass",&"NorthBackdropGrass",&"SouthBackdropGrass"]:
			print("Retire in M4 ",park.get_path_to(n)," ",b)
			backdrops+=1
			continue
		bounds=bounds.merge(b)
		pieces+=1
	check(backdrops==4,"Recheck standalone grass before integrating")
	print("Authored park ",pieces," meshes, world bounds ",bounds)
	check(pieces>100 and limits.encloses(Rect2(bounds.position.x,bounds.position.z,bounds.size.x,bounds.size.z)),"Camera clearance outside site")
	var pool := park.get_node("PoolCourt/DrainedPool") as Node3D
	var space := root.world_3d.direct_space_state
	var deep := park.to_global(Vector3(45,0,-9))
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(deep+Vector3.UP*5,deep+Vector3.DOWN*6))
	check(not hit.is_empty() and hit.collider==pool.get_node("Basin") and hit.position.y < -2.5,"Pool depth")
	print("Pool floor ",hit.get("position")," preserve excavation")
	var fence := park.get_node("StreetAnnex/Boundary/West")
	for i in range(-6,7):
		var p := park.to_global(Vector3(-62,0,plan.park.annex[1]+i*.25))
		for h in [.25,.95,1.5]:
			var a: Vector3 = p+Vector3.UP*h
			var q := PhysicsRayQueryParameters3D.create(a,a+Vector3.RIGHT*8.)
			var first := space.intersect_ray(q)
			check(not first.is_empty() and first.collider==fence,"Expected existing fence at annex")
			q.exclude=[fence.get_rid()]
			check(space.intersect_ray(q).is_empty(),"Annex approach behind fence blocked at %s"%a)
	print("Annex approach tested with existing fence included and excluded. Fence still closed until M4.")
	park.queue_free()
	await process_frame
	print("M1 scene errors ",errors)
	quit(1 if errors else 0)
