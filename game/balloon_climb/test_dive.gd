extends SceneTree
## Run with --headless --fixed-fps 60. Only the summit setup moves the
## character directly. Fly the full course using the same stick as a tablet.
const Course := preload("res://game/balloon_climb/course.gd")
const Schema := preload("res://game/network/browser/message_schema.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, why: String) -> void:
	if not value:
		failures+=1
		push_error(why)

func frames(n: int) -> void:
	for i in n: await physics_frame

func _button(key: JoyButton, down: bool) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = key
	event.pressed = down
	return event

func _press(key: JoyButton) -> void:
	current_scene._input(_button(key,true))
	current_scene._input(_button(key,false))

func _tap_sound(flight: Node,cancel:=false) -> void:
	for down in [true,false]:
		var tap := InputEventScreenTouch.new()
		tap.position = flight.sound.button.get_global_rect().get_center()
		tap.pressed = down
		tap.canceled = cancel and not down
		current_scene._input(tap)

func _steer(axis: Vector2) -> void:
	# Undo the controller dead zone so this pilot follows the same targets
	# as the touch pilot. Always send both axes, including the neutral return.
	var pad = current_scene._gamepad
	var input := axis.normalized()*lerpf(pad.DEADZONE,1.0,axis.length())
	for i in 2:
		var event := InputEventJoypadMotion.new()
		event.device = 0
		event.axis = JOY_AXIS_LEFT_X if i==0 else JOY_AXIS_LEFT_Y
		event.axis_value = input[i]
		current_scene._input(event)

func _check_lan_presence() -> void:
	var host := preload("res://game/network/session.gd").new()
	var pilot := {"zone":"balloon_climb","pose_at":-100}
	host._entries[2] = pilot
	var bay := Vector3(0,900,30)
	host._apply_pose(2,"town",bay,0,true,false,{"dive":"chute"})
	host._apply_pose(2,"town",bay,0,true,false)
	check(pilot.zone=="balloon_climb","normal Town and open chutes cannot use orbital height")
	host._apply_pose(2,"town",bay,0,true,false,{"dive":"fall"})
	check(pilot.get("appearance",{}).get("dive")=="fall","LAN freefall")
	pilot.pose_at = -100
	host._apply_pose(2,"town",Vector3(0,42,24),0,true,false,{"dive":"chute"})
	check(pilot.get("appearance",{}).get("dive")=="chute","LAN canopy")
	pilot.pose_at = -100
	host._apply_pose(2,"town",Vector3(0,0,12),0,false,true)
	check(not pilot.get("appearance",{}).has("dive"),"LAN landing clears the canopy")
	host.free()

func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	_check_lan_presence()
	var scale_before := root.scaling_3d_scale
	var row := {"id":2,"alias":"test","zone":"town","x":1,"y":900,"z":23,"yaw":0,"moving":true,"grounded":false,"dive":"fall"}
	var world := {"type":"world","zone":"town","players":[row],"presence":[{"alias":"test","place":"In Town"}]}
	check(Schema.valid(world),"orbital dive accepted")
	row.dive = "chute"
	check(not Schema.valid(world),"no canopy in orbit")
	row.y = 75
	check(Schema.valid(world),"parachute accepted")
	row.jetpack = "boost"
	check(not Schema.valid(world),"no mixed equipment")
	var rules := preload("res://game/balloon_climb/stars.gd")
	for pair in [[0,50],[1.35,50],[1.36,49],[3.25,25],[5.15,1],[5.16,0]]:
		check(rules.landing(pair[0])==pair[1],"landing gradient %s"%pair[0])
	check(Schema.valid({"type":"balloonStars","ok":true,"earned":50,"stars":255}),"Star receipt")
	check(not Schema.valid({"type":"balloonStars","ok":true,"earned":51,"stars":256}),"oversized receipt")
	for trial in 4:
		# A 64-pixel dummy window stacks otherwise independent touch targets.
		if DisplayServer.get_name()=="headless":
			root.size = [Vector2i(1280,720),Vector2i(568,320),Vector2i(360,780),Vector2i(2560,1210)][trial]
		set_meta("balloon_arrival",{"character":"female-a","style":"-----"})
		change_scene_to_file("res://game/balloon_climb/climb.tscn")
		await scene_changed
		var zone := current_scene
		# Exercise the real players on the dummy driver for one full flight.
		zone.stick.show()
		zone.jump.show()
		zone._fit()
		if trial==0: zone.sound.playback_enabled = true
		await frames(10)
		if trial==0:
			check(zone.sound.wind.playing,"Wind plays on the first deck")
			zone._blur()
			check(not zone.sound.wind.playing and not zone.sound.voices.any(func(v):return v.playing),"Blur stops ambience and accents")
			zone._focus()
			await frames(6)
			check(zone.sound.wind.playing,"Wind resumes with focus")
		var row_buttons := [zone.leave,zone.reset,zone.retry,zone.sound.button]
		var nearby := [zone.jump,zone.stick,zone.look,zone.race,zone.lower,zone.resume,zone.higher,zone.dive,zone.session.zone_menu_button()]
		for button: Button in row_buttons:
			var rect := button.get_global_rect()
			check(root.get_visible_rect().encloses(rect),button.text+" stays on screen")
			for other: Control in nearby:
				check(not rect.intersects(other.get_global_rect()),button.text+" clears "+other.name)
			nearby.append(button)
		check(not is_instance_valid(zone.course.airlock),"no summit kit at the starting flag")
		zone._dive()
		check(not zone.exiting,"summit required")
		zone._reset_at(Course.TOP)
		zone._land(Course.TOP)
		await frames(44)
		check(zone.dive.visible,"reward available")
		if trial==0:
			for stream in [zone.sound.WIND,zone.sound.RUSH,zone.sound.STATION,zone.sound.SILK]:
				check(stream.loop,"Flight ambience loops")
			var mute := InputEventKey.new()
			mute.physical_keycode = KEY_U
			mute.pressed = true
			zone._input(mute)
			check(zone.sound.muted and zone.sound.button.text=="Sound off","Climb sound shortcut")
		check(zone.course.airlock.unlocked and zone.course.airlock.aperture>0,"summit opens the launch bay")
		var controller := trial<2
		if controller: zone._input(_button(JOY_BUTTON_X,true))
		else: zone._dive()
		check(zone.exiting,"summit controller selection")
		await scene_changed
		var town := current_scene
		var flight: Node = town.skydive
		if trial==0: flight.sound.playback_enabled = true
		if controller:
			# Held at scene creation, released while the briefing still owns input.
			town._gamepad.update(_button(JOY_BUTTON_X,true),true)
			town._input(_button(JOY_BUTTON_X,false))
			town._input(_button(JOY_BUTTON_A,true))
			check(not flight.launched,"buttons ignored during warmup")
		await frames(25)
		var flight_control: Rect2 = flight.sound.button.get_global_rect()
		check(root.get_visible_rect().encloses(flight_control),"Skydive sound stays on screen")
		for other in [flight.leap,flight.stick,flight.pull,flight.brake]:
			check(not flight_control.intersects(other.get_global_rect()),"Flight sound clears leap, steering and canopy controls")
		check(town.arena_avatar.get_meta("avatar_id")=="female-a","same character in Town")
		check(town.player.position.y==900 and flight.leap.visible,"wait at the edge")
		if trial==0:
			check(flight.sound.muted and flight.sound.button.visible,"Carry mute from the summit")
			_press(JOY_BUTTON_RIGHT_STICK)
			check(not flight.sound.muted and not flight.launched,"Controller sound switch never launches")
			_tap_sound(flight,true)
			check(not flight.sound.muted,"Canceled touch leaves the sound setting alone")
			_tap_sound(flight)
			check(flight.sound.muted,"Tap flight sound off")
			_tap_sound(flight)
			town._on_window_blur()
			check(flight.sound.suspended,"Mute immediately when the window loses focus")
			town._on_window_focus()
			await frames(6)
			check(not flight.sound.suspended and not flight.sound.muted and flight.sound.layer.playing,"Restore station ambience on focus")
			var art: Node = flight.art
			check(art.bay.unlocked and art.rig.visible,"orbital deck and rig")
			check(art.gates.size()==flight.GATES.size() and art.extras.size()==flight.FORKS.size(),"every ring has a mesh")
			for n in art.gates.size():
				var ring: MeshInstance3D = art.gates[n]
				var gate: Vector4 = flight.GATES[n]
				check(ring.position==Vector3(gate.x,gate.y,gate.z) and is_equal_approx(ring.scale.x,gate.w),"visible ring follows the scoring circle")
				check(ring.visible==(n<2) and ring.mesh==art.gates[0].mesh,"two visible gates sharing one mesh")
				if art.extras.has(n):
					var bonus: MeshInstance3D = art.extras[n]
					check(is_equal_approx(bonus.scale.x,flight.Stars.RULES.data.goldRadius) and is_equal_approx(bonus.position.x,gate.x+flight.FORKS[n]),"gold fork matches the rules")
			var session := root.get_node("WillowbrookSession")
			row.erase("jetpack")
			row.position=Vector3(1,75,24)
			session.rows={2:row}
			session._draw_ghosts(.017)
			check(session._ghosts[2].chute.visible,"friends see the parachute")
			row.erase("dive")
			row.grounded=true
			session._draw_ghosts(.017)
			check(not session._ghosts[2].chute.visible,"pack the parachute after landing")
			session.rows={}
		# Headless runs skip the hidden warm-up draws. Exercise the actual
		# renderer's culling and restoration path on the first approach.
		var saved := {}
		if trial==0:
			flight._limit_details()
			saved = flight.ranges.duplicate()
			check(not saved.is_empty(),"Town detail distance limits installed")
		var checked_clips := false
		var before: int = town.profile.get_stars()
		if controller:
			town._input(_button(JOY_BUTTON_A,false))
			_press(JOY_BUTTON_A)
			check(flight.launched and not flight._pad,"A leaps without braking")
			if trial==0: _press(JOY_BUTTON_X)
		else:
			flight.launch()
			flight.deploy()
		check(not flight.chute,"early pull locked")
		for i in 4200:
			if town.skydive==null: break
			var p: Vector3 = town.player.position
			if flight.inflation>=1.0 and not checked_clips and absf(flight.speed.x)>.7:
				checked_clips = true
				if trial==0:
					check(flight.sound.layer.playing and flight.sound.layer.stream==flight.sound.SILK,"Canopy rustles while steering")
				for side in [-1,1]:
					var clip := Vector3(side*.22,.75,.43)
					var mount: Vector3 = (clip-flight.Art.PACK)/flight.Art.PACK_SCALE
					check(flight.wing.to_global(clip).distance_to(flight.art.rig.to_global(mount))<.001,"both buckles stay on the pack when banking")
			if i==130:
				if trial==0:
					check(flight.sound.wind.playing and flight.sound.wind.stream==flight.sound.RUSH,"Freefall replaces the station sound")
				if controller: town._input(_button(JOY_BUTTON_A,true))
				town.set_zone_modal(true)
				check(flight.sound.suspended and not flight.sound.wind.playing,"Pause the flight mix with Town menus")
				if controller:
					# Return the stick to neutral under the menu, before resuming.
					_steer(Vector2.ZERO)
					town._input(_button(JOY_BUTTON_A,false))
					check(not town._gamepad.jump_held(),"brake released while paused")
				await frames(15)
				check(town.player.position==p,"pause during menu")
				town.set_zone_modal(false)
			var dest: Vector3 = flight.FIELD
			if trial==3: dest=Vector3(17,0,22)
			elif trial==2: dest=Vector3(12,0,36)
			elif flight.next<flight.GATES.size():
				var gate: Vector4 = flight.GATES[flight.next]
				dest=Vector3(gate.x,gate.y,gate.z)
				if trial==1: dest.x+=flight.FORKS.get(flight.next,0)
			if controller:
				if i==55: town._input(_button(JOY_BUTTON_A,true))
				if i==92:
					check(flight.braking and flight.down<=18.1,"A slows freefall")
					town._input(_button(JOY_BUTTON_A,false))
				if i==110: check(not flight.braking,"release the air brake")
				if trial==1 and p.y<106 and not flight.chute:
					_press(JOY_BUTTON_X)
					check(flight.chute and p.y>flight.AUTO_OPEN,"first X after briefing opens early")
				if trial==0 and p.y>flight.AUTO_OPEN: check(not flight.chute,"auto chute waits")
				if p.y<2.45 and not flight._pad: town._input(_button(JOY_BUTTON_A,true))
			var steer: Vector2 = (Vector2(dest.x-p.x,dest.z-p.z)*.55-flight.speed*.06).limit_length()
			if controller: _steer(steer)
			else: town.player.touch_motion = steer
			await physics_frame
		var touchdown: Vector3 = town.player.position
		print("FLIGHT ",trial," for ",snappedf(flight.elapsed,.01),"s with ",flight.hits," hits, ",flight.perfect," centres, ",flight.gold," gold. ",flight.result," at ",touchdown)
		check(town.skydive==null and flight.landed and flight.chute,"landed under canopy")
		check(not flight.sound.button.visible and not flight.sound.wind.playing and not flight.sound.layer.playing,"No flight controls or looping audio in Town")
		check(town.player.is_physics_processing() and town.get_node("WorldHUD").visible,"walking and HUD restored")
		check(root.scaling_3d_scale==scale_before,"render settings restored")
		if controller: check(checked_clips,"banked under canopy")
		for item in saved:
			if is_instance_valid(item):
				check(is_equal_approx(item.visibility_range_end,saved[item]),"Town distance restored")
		check(town.profile.get_stars()==before+flight.ring_stars+flight.landing_stars,"credit real Stars")
		check(flight.landing_stars==(50 if trial<2 else 0),"landing credit")
		if trial<2:
			check(flight.ring_stars==(84 if trial==0 else 100),"standard or gold path")
			check(not flight.save_failed,"save flight Stars")
			check(flight.hits==17 and flight.gold==trial*3,"complete full route")
			check(touchdown.distance_to(flight.FIELD)<1.35,"controlled bullseye")
		elif trial==3:
			check(touchdown.y>2 and touchdown.x>16,"roof collision")
		else:
			check(flight.hits<5 and touchdown.distance_to(Vector3(12,0,36))<.3,"misses leave you where you flew")
		if controller:
			check(flight.result.contains("Soft landing"),"A flares before touchdown")
			_steer(Vector2.ZERO)
			await frames(8)
			check(town.player.is_on_floor() and town.player.jump_buffer==0,"holding flare never jumps in Town")
			town._input(_button(JOY_BUTTON_A,false))
			_steer(Vector2.RIGHT)
		else:
			town.player.touch_motion=Vector2.RIGHT
		await frames(20)
		check(town.player.position.x>touchdown.x+1,"walk away")
		if controller:
			_steer(Vector2.ZERO)
			_press(JOY_BUTTON_A)
			await frames(14)
			check(town.player.position.y>touchdown.y+.25,"new A press jumps in Town")
		else:
			town.player.touch_motion=Vector2.ZERO
		await frames(360)
		check(not is_instance_valid(flight),"clean up flight")
	unload_current_scene()
	await process_frame
	print("PASS skydive" if failures==0 else "FAILURES %d"%failures)
	quit(0 if failures==0 else 1)
