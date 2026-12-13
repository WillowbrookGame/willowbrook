extends "res://game/firefly/test_camping.gd"
## Exercise both the discovery loop and the optional illustrated guide.


func _run() -> void:
	world=SCENE.instantiate()
	root.add_child(world)
	current_scene=world
	await frames(14)
	var camp: RefCounted=world.camp
	var glade: Control=camp.wild
	var route: Node3D=camp.tracks
	await place(-19,17)
	key(KEY_F)
	await frames(5)
	await photo("tracking-menu")
	check(camp._choices.get_children().any(func(b): return b.text=="Track animals"),"Tracking in Camp")
	camp._use("seek_start",-1)
	await frames(12)
	await photo("tracking")
	var start := Vector2i(-19,17)
	for s in camp.view.sites.spots:
		var line: Array=route._grid.get_id_path(start,Vector2i(s.x,s.z))
		check(line.size()>0,"Usable footprints to "+str(s.hint))
		for cell in line:
			check(absi(cell.y)>4 or cell.x==-3,"Route stays dry")
	var previous := []
	var all := []
	for round_no in 4:
		await frames(5)
		var data: Dictionary=camp.state.seek
		check(data.round==round_no+1 and data.mask==0,"Begin fresh search")
		check(SCHEMA._camp(camp.state),"Valid activity")
		var bad: Dictionary=camp.state.duplicate(true)
		bad.seek.paths[2]=[1,8]
		check(not SCHEMA._camp(bad),"Reject invalid path")
		bad=camp.state.duplicate(true)
		bad.seek.animals[0]=bad.seek.animals[1]
		check(not SCHEMA._camp(bad),"Reject duplicate family")
		for s in data.spots: check(not previous.has(s),"Fresh hiding place")
		previous=data.spots.duplicate()
		for id in data.animals:
			check(not all.has(id),"New friend in each deal")
			all.append(id)
		if round_no==0:
			check(route.selected==0,"Initial route")
			key(KEY_R)
			check(route.selected==1,"Switch trail")
			camp.act("seek_leave")
			await frames(2)
			check(not route.visible,"Hide tracks on leave")
			camp.act("seek_join")
			await frames(2)
			check(data.spots==previous,"Resume same search")
		for i in 3:
			var s: Dictionary=camp.view.sites.spots[data.spots[i]]
			var slot := int(data.paths[i].back())
			camp.act("seek_find",3*i+slot)
			check(not int(data.mask)&(1<<i),"No credit before opening")
			await place(s.x,s.z)
			check(camp.seek_index()==i,"At hiding place")
			check(world._interaction_text()=="Look inside","Woods interaction available")
			key(KEY_E)
			await frames(3)
			check(glade.visible and world.zone_modal,"Open glade")
			if not glade.visible:
				quit(1)
				return
			if i==0 and round_no==0:
				key(KEY_ESCAPE)
				await place(s.x,s.z+2.7)
				world.look_pitch=-.26
				await frames(39)
				await photo("visit")
				await place(s.x,s.z)
				check(not world.zone_modal,"Back returns to woods")
				camp.primary()
				await frames(21)
				key(KEY_R)
				check(glade.time<.06,"Replay")
				await frames(30)
				await photo("watch")
			# Advance the flight deterministically through every intermediate bush.
			for j in data.paths[i].size():
				glade.time=glade.INTRO+(j+.41)*glade.HOP
				await frames(2)
				check(glade._last==j,"Hop "+str(j))
			glade.time=glade.INTRO+data.paths[i].size()*glade.HOP
			await frames(3)
			check(glade.stage==glade.Stage.GUESS,"Ready for choice")
			if round_no==0:
				if i==0: await photo("bush")
				key([KEY_1,KEY_2,KEY_3][(slot+1)%3])
				await frames(5)
				check(glade._miss>=0 and not int(data.mask)&(1<<i),"Harmless miss")
				if i==0: await photo("peek")
			if i==0: key([KEY_1,KEY_2,KEY_3][slot])
			elif i==1:
				var pad := InputEventJoypadButton.new()
				pad.button_index=[JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_RIGHT][slot]
				pad.pressed=true
				root.push_input(pad,true)
			else:
				var tap := InputEventScreenTouch.new()
				tap.position=glade.size*.5+Vector2((slot-1)*glade.X,42)*glade._unit
				tap.pressed=true
				root.push_input(tap,true)
			await frames(4)
			check(glade.stage==glade.Stage.FOUND and int(data.mask)&(1<<i),"Found animal")
			if i<2:
				if round_no==0 and i==1:
					await frames(49)
					await photo("found")
				key(KEY_SPACE)
				check(not world.zone_modal,"Back to next trail")
			else:
				glade.time=1.68
				await frames(3)
				check(glade.stage==glade.Stage.PARTY and glade._models.size()==3,"All three dancing")
				check(data.mask==7 and data.team==7 and not data.open,"Round complete")
				check(not route.guiding and route._visitors.size()==3,"Friends remain after the tracks fade")
				key(KEY_1)
				check(glade._selected==0,"Dance on cue")
				if round_no==0:
					await frames(67)
					await photo("party")
				if round_no<3: key(KEY_SPACE)
				else: key(KEY_ESCAPE)
	check(all.size()==12 and camp.state.seek.album==4095,"Complete guide")
	key(KEY_F)
	camp._use("book",-1)
	for i in 3:
		glade.time=1.
		await frames(6)
		check(glade.page==i and glade._models.size()==4,"Guide page")
		await photo("guide"+str(i))
		key(KEY_SPACE)
	key(KEY_ESCAPE)
	camp.act("start")
	check(not camp.state.seek.round and camp.state.round>0,"Switch back to chorus")
	camp.act("seek_start")
	check(not camp.state.round and camp.state.seek.round>0,"Switch back to tracking")
	# Exercise actual movement from the south bank past the bridge rails.
	camp.native._wild.spots=[12,7,28]
	await place(-3,8)
	world.look_pitch=-.3
	world.player.held["up"]=true
	await frames(32)
	await photo("across")
	for step in 180:
		if camp.seek_index()==0: break
		await frames(1)
	world.player.held.clear()
	await frames(5)
	check(world.player.position.z< -2 and camp.seek_index()==0,"Real walk over bridge to north bank")
	print("Wildlight checks: %d errors, %d friends, %d destinations"%[errors,all.size(),camp.view.sites.spots.size()])
	unload_current_scene()
	# Let the driver drain active notes even when using a fixed time step.
	var end := Time.get_ticks_msec()+270
	while Time.get_ticks_msec()<end:
		OS.delay_msec(10)
		await process_frame
	quit(1 if errors else 0)
