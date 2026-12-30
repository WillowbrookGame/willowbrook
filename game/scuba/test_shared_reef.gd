extends SceneTree
## Native regression for the opt-in shared Reef. No login or save required.
const SharedWorld := preload("res://game/shared_world.gd")
const Reef := preload("res://game/scuba/shared_reef.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func run() -> void:
	var town := SharedWorld.new()
	root.add_child(town)
	var camera := Camera3D.new()
	town.mount_camera(camera)
	var frame := Transform3D(Basis(Vector3.UP,deg_to_rad(140.)),Vector3(-48.5,-.16,287.23))
	var patch := town.mount_region(&"BeachWater",frame)
	var reef := Reef.new(load("res://game/scuba/reef_layout.tscn"))
	patch.add_child(reef)
	var swimmer := frame * Vector3(0,-3,55)
	var far := frame * Vector3(0,-2,325)
	check(reef.get_world_3d() == camera.get_world_3d(), "Reef must use Town's World3D")
	for kind in ["Camera3D","WorldEnvironment","DirectionalLight3D","SubViewport"]:
		check(reef.find_children("*",kind,true,false).is_empty(),"Extra "+kind)
	check(reef.get_node("ReefLayout/Seabed/Slope/Model").global_position.distance_to(frame.origin)<.001,"Sand origin")
	check(reef.sand.shader == reef.coral.shader and reef.sand.shader == load("res://game/scuba/shared_floor.gdshader"), "Shared program")
	check(reef.sand.get_shader_parameter("surface_kind")==1 and reef.coral.get_shader_parameter("surface_kind")==2,"Surface modes")
	check(reef.layout == null,"Retained unused layout assets")
	var original := preload("res://game/scuba/night_reef.gdshader")
	var uniforms := original.get_shader_uniform_list().map(func(u): return u.name)
	for key in ["moonlight","tide","diver","celebration","radius"]:
		check(uniforms.has(key), "Missing standalone coral uniform "+key)
	check(reef._fish.size()==33 and reef._visitors.size()==2, "Original wildlife roster")
	check(reef._swimming.is_empty(), "Rigs loaded before approach")
	await check_wildlife(reef,frame,far)
	var home_count := reef.get_child_count()
	for lap in 2:
		reef.follow(swimmer,float(lap),.016)
		await physics_frame
		await process_frame
		check(reef.stream.active("reef-sanctuary.glb"),"Sanctuary not active at its chart position")
		check(reef.coral.get_shader_parameter("diver").distance_to(swimmer)<.001,"Diver light in Town space")
		check(is_equal_approx(reef.sand.get_shader_parameter("night"),float(lap)),"Sand clock")
		var bodies := reef.find_children("*","StaticBody3D",true,false)
		check(not bodies.is_empty(),"Missing rocks")
		for body in bodies: check(body.collision_layer==Reef.ROCK_MASK,"Wrong collision layer")
		print("Lap ",lap+1," near ",reef.stream.stats()," bodies ",bodies.size())
		reef.follow(far,0.,.016)
		await process_frame
		await process_frame
		check(not reef.stream.active("reef-sanctuary.glb"),"Stale geometry")
		check(reef.find_children("*","StaticBody3D",true,false).is_empty(),"Stale collision")
		check(reef.get_child_count()==home_count,"Duplicated anchors")
		print("Lap ",lap+1," far ",reef.stream.stats())
	var rock := StaticBody3D.new()
	rock.collision_layer = Reef.ROCK_MASK
	var wall := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1,5,8)
	wall.shape = box
	rock.add_child(wall)
	town.add_child(rock)
	rock.global_position = swimmer+Vector3.RIGHT*2.
	await physics_frame
	await physics_frame
	var stop := reef.limit(swimmer,swimmer+Vector3.RIGHT*4.)
	check(stop.x>swimmer.x and stop.x<swimmer.x+1.5,"Tunneled through rock")
	check(reef.limit(swimmer,swimmer+Vector3.LEFT).is_equal_approx(swimmer+Vector3.LEFT),"Blocked clear water")
	patch.queue_free()
	await process_frame
	await process_frame
	check(root.get_camera_3d()==camera,"Camera lost on release")
	town.free()
	if failures==0: print("PASS shared Reef transforms, light, collision, two evictions and release")
	quit(failures)

func check_wildlife(reef: Reef, frame: Transform3D, far: Vector3) -> void:
	var near := frame * Vector3(-4,-3,82)
	var collision := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = .51
	collision.shape = ball
	collision.collision_mask = Reef.ROCK_MASK
	for lap in 2:
		for i in 45:
			reef.follow(near,float(lap),.016)
			await process_frame
		check(reef._swimming.size()==4, "Expected one outer school")
		if reef._swimming.size()!=4: return
		var first := reef._swimming[0].node as Node3D
		var before := first.position
		var clip := first.get_node("AnimationPlayer") as AnimationPlayer
		var stamp := clip.current_animation_position
		var blocked := 0
		for i in 96:
			reef.follow(near,float(lap),.125)
			for item in reef._swimming:
				collision.transform = Transform3D(Basis.IDENTITY,item.node.global_position)
				if not reef.get_world_3d().direct_space_state.intersect_shape(collision,1).is_empty():
					blocked += 1
			await process_frame
		print("School lap ",lap+1," blocked ",blocked," / 384")
		check(blocked==0, "Fish path intersects the rocks")
		check(first.position.distance_to(before)>.1 and clip.current_animation==&"Swim" and clip.current_animation_position!=stamp, "Frozen fish")
		var weak: WeakRef = weakref(first)
		reef.follow(far,0.,.016)
		await process_frame
		await process_frame
		check(reef._swimming.is_empty() and not weak.get_ref(), "Fish left behind on eviction")
	for place in [Vector3(0,-4,10), Vector3(89,-7,-30), Vector3(-83,-6,62)]:
		# Use the stream's spawn path for these instantaneous long jumps.
		reef.stream.update(place,true)
		reef.follow(frame*place,0.,.016)
		await process_frame
		if place.x==0:
			check(reef.stream.active("Fish/Clownfish") and reef.stream.active("Fish/Sunfish"), "Original lanes missing")
		elif place.x>0:
			check(reef.stream.active("Fish/ValleyBlue") and not reef.stream.active("Fish/Clownfish"), "Valley handoff")
		else:
			check(reef.stream.active("ShelfFish") and reef._swimming.size()==3, "Shelf school")
		print(place," swimming ",reef._swimming.size())
	reef.follow(far,0.,.016)
	await process_frame
	await process_frame
	check(reef._swimming.is_empty(), "Wildlife leaked")
