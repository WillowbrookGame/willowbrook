extends "res://tools/mainland_m3a/check.gd"

func floor_at(world: World3D, where: Vector3) -> float:
	var ray:=PhysicsRayQueryParameters3D.create(where+Vector3.UP*5.,where-Vector3.UP*5.,1,[body.get_rid()])
	var hit:=world.direct_space_state.intersect_ray(ray)
	return INF if hit.is_empty() else hit.position.y-where.y

func run():
	town=load("res://game/town.tscn").instantiate()
	root.add_child(town)
	current_scene=town
	session=root.get_node("WillowbrookSession")
	body=town.player
	await frames(20)
	var p=town.mainland.park
	var reference:=SubViewport.new()
	reference.own_world_3d=true
	reference.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(reference)
	var original=load("res://game/skatepark/skatepark_layout.tscn").instantiate()
	reference.add_child(original)
	await place(-554,-164)
	var layout=p.courts.get_node("SkateParkLayout")
	var compared:=0
	for node in original.find_children("*","CollisionShape3D",true,false)+original.find_children("*","Marker3D",true,false):
		var path=original.get_path_to(node)
		if str(path).begins_with("Boundary/PreviewPathEnd") or str(path).begins_with("StreetAnnex/Boundary/West/"): continue
		var other=layout.get_node(path)
		check((node.global_position-p.to_local(other.global_position)).length()<.0002 and node.global_basis.is_equal_approx(other.global_basis),"Alignment "+str(path))
		if node is CollisionShape3D:check(other.shape==node.shape,"Same surface "+str(path))
		compared+=1
	var lowest:=0.
	var low:=Vector3.ZERO
	var rays:=0
	var mismatch:=0
	var worst:=0.
	var dipped:=0
	for i in range(112):
		for j in range(144):
			var spot:=Vector3(31.125+i*.25,0,-17.875+j*.25)
			var expect:=floor_at(original.get_world_3d(),spot)
			var seen:=floor_at(body.get_world_3d(),p.to_global(spot))
			rays+=1
			if expect<-.01:dipped+=1
			if seen<lowest:
				lowest=seen
				low=spot
			if not is_finite(seen) or not is_finite(expect) or absf(seen-expect)>.003:
				mismatch+=1
				if mismatch<4:print("Mismatch ",spot," ",expect," ",seen)
			worst=maxf(worst,absf(seen-expect))
	print("Alignment ",compared," rays ",rays," below ",dipped," mismatch ",mismatch," peak error ",worst," minimum ",lowest," at ",low)
	check(mismatch==0 and lowest < -3.64,"Original pool")
	for z in [-14.5,-13.5,-12.5,-11.5,-10.5]:
		var q:=PhysicsRayQueryParameters3D.create(p.to_global(Vector3(-62,1,z)),p.to_global(Vector3(-58,1,z)),1)
		var hit:=body.get_world_3d().direct_space_state.intersect_ray(q)
		check(hit.is_empty()==(absf(z+12.5)<1.5),"Fence "+str(z))
	var bottom: Vector3=p.to_global(low)
	await place(bottom.x,bottom.z,lowest+.2)
	check(body.is_on_floor() and body.position.y < -3.55 and not town.mainland.coast.active,"Dry at deepest point")
	await photo("DeepEnd",PI/2)
	await walk(bottom.x,p.global_position.z+16.,"town")
	check(body.position.y>-.08 and not town.mainland.coast.active,"Walked out of the bowl")
	await place(-49,44)
	check(not p.courts and p.infill.visible and p.infill.collision_layer!=0 and absf(floor_at(body.get_world_3d(),bottom))<.03,"Continuous floor after eviction")
	await place(-554,-164)
	check(p.courts and not p.infill.visible and not p.infill.collision_layer and absf(floor_at(body.get_world_3d(),bottom)-lowest)<.003,"Restored after return")
	reference.queue_free()
	print("Done ",failed)
	quit(int(failed>0))
