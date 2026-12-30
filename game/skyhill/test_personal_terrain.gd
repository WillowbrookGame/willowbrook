extends "res://game/skyhill/test_shared_trail.gd"
## Use the same headless flags as test_shared_trail. No persistent profile.
const PROFILE := preload("res://game/progression/profile.gd")

func run() -> void:
	var profile := PROFILE.new("")
	set_meta("willowbrook_profile",profile)
	town = load("res://game/town.tscn").instantiate()
	root.add_child(town)
	current_scene = town
	await wait_frames(10)
	route = town.skyhill_trail
	route._prepare_park(true)
	check(route.park._terrain==null,"Students skip personal collisions")
	route._release_park()
	var saved := profile.snapshot()
	saved.backpack.items.hang_glider = 1
	check(profile.commit(saved),"Fixture owns a glider")
	route._prepare_park(true)
	var park = route.park
	if not park._terrain:
		push_error("Missing pilot terrain")
		quit(1)
		return
	var terrain = park._terrain
	var steps := 0
	while terrain.pending() and steps<180:
		check(terrain.collision_layer==0,"Partial terrain is never active")
		var before: int = terrain.get_child_count()
		park.prepare_ground_step()
		check(terrain.get_child_count()-before<=1,"Only one mesh per step")
		steps += 1
	check(not terrain.pending() and terrain._faces.is_empty(),"Work completed and temporary arrays released")
	check(terrain.collision_layer==0 and terrain.collision_mask==0,"No collisions exposed to Town")
	# Compare the activated shapes against the previous world-to-park
	# conversion, including all nonuniformly scaled instances.
	var count := 0
	var vertices := 0
	var worst := 0.
	for path in terrain.REGIONS:
		for mesh: MeshInstance3D in park.get_node("Scenery/"+path).find_children("*","MeshInstance3D",true,false):
			if not mesh.mesh: continue
			var expected := mesh.mesh.get_faces()
			if expected.is_empty(): continue
			var local: Transform3D = park.global_transform.affine_inverse()*mesh.global_transform
			var actual: PackedVector3Array = terrain.get_child(count).shape.get_faces()
			check(actual.size()==expected.size(),"Face count for "+path)
			for i in mini(actual.size(),expected.size()):
				worst = maxf(worst,actual[i].distance_to(local*expected[i]))
			vertices += actual.size()
			count += 1
	park.finish_personal_ground()
	check(count==terrain.get_child_count() and vertices>0 and worst<.0001,"All triangles preserved without duplicates")
	print("Terrain steps ",steps," meshes ",count," vertices ",vertices," max error ",worst)
	town._visit_skyhill()
	check(terrain.collision_layer==park.PERSONAL_GROUND,"Only expose the prepared pilot ground on entry")
	route._finish_leave(true)
	check(terrain.collision_layer==0,"Remove the ground from queries on exit")
	route._prepare_park(true)
	var partial = route.park._terrain
	route.park.prepare_ground_step()
	route._release_park()
	await wait_frames(3)
	check(not is_instance_valid(partial),"Turning back releases incomplete work")
	town._visit_skyhill()
	park = route.park
	check(park._terrain.pending(),"Shortcut keeps work off deck entry")
	park._launch()
	check(not park._terrain.pending() and park._terrain.collision_layer==park.PERSONAL_GROUND,"Immediate launch has solid terrain")
	if not failures: print("PASS terrain parity, cancellation, shortcut and launch")
	unload_current_scene()
	await wait_frames(5)
	quit(int(failures>0))
