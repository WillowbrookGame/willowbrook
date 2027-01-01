extends "res://tools/mainland_m3a/check.gd"
## Run like road.gd. Interrupt an approach both before and after tree attachment.

func run():
	town = load("res://game/town.tscn").instantiate()
	root.add_child(town)
	current_scene = town
	body = town.player
	await frames(20)
	var park = town.mainland.park
	for stop in [4, 8]:
		body.position = Vector3(-410,.18,-8)
		await frames(stop)
		check(park._pending != null and not park.courts and not park.visit, "Unpublished courts")
		check(park.infill.visible and park.infill.collision_layer != 0, "Infill during construction")
		var pending = park._pending
		if pending:
			check(pending.is_inside_tree() == (stop == 8) and not pending.visible, "Hidden staging")
		body.position = Vector3(-72,.18,26)
		await frames(2)
		check(not is_instance_valid(pending) and park.prepared.is_empty(), "Cancelled approach")
	body.position = Vector3(-410,.18,-8)
	var ticks := 0
	while not park.courts and ticks < 40:
		await physics_frame
		ticks += 1
		if not park.courts: check(park.infill.visible and not park.visit, "No partial publish")
	check(ticks > 8 and park.courts and park.courts.visible and park.visit and not park.infill.visible, "Staged opening")
	body.position = Vector3(-72,.18,26)
	await frames(2)
	check(not park.courts and not park.visit and park.infill.visible, "Retired")
	body.position = Vector3(-554,.18,-174)
	await physics_frame
	check(park.courts and park.visit and not park.infill.visible, "Direct spawn opens immediately")
	print("Done ",failed," approach ticks ",ticks)
	quit(int(failed > 0))
