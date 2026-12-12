extends SceneTree
const TOWN = preload("res://game/town_layout.gd")
const TASK_DATA := preload("res://game/progression/web_tasks.json")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(test: bool, message: String) -> bool:
	if not test:
		failures+=1
		push_error(message)
	return test

func _key_e() -> void:
	var event := InputEventKey.new()
	event.keycode=KEY_E
	event.physical_keycode=KEY_E
	event.pressed=true
	root.push_input(event,true)

func _find_button(container: Node, name_: String) -> Button:
	for candidate in container.find_children("*","Button",true,false):
		if candidate.text==name_: return candidate
	return null

func _clear_position(zone: String, where: Dictionary, map: Node3D) -> Vector3:
	var b: Dictionary = TASK_DATA.data.businessDefinitions[zone]
	var centered := Vector3(float(where.x)-float(b.x),.04,float(where.z)-float(b.z))
	var shape := CapsuleShape3D.new()
	shape.radius=.26
	shape.height=1.33
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask=1
	query.exclude=[map.player.get_rid()]
	query.shape=shape
	var state := map.player.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	for r: float in [0.0,.45,.75,1.0,1.30,1.54]:
		for i in range(16 if r>0 else 1):
			var candidate := centered+Vector3(sin(i*TAU/16)*r,0,cos(i*TAU/16)*r)
			query.transform=Transform3D(Basis.IDENTITY,candidate+Vector3.UP*.76)
			if state.intersect_shape(query,1).is_empty(): return candidate
	check(false,"No capsule clearance for %s/%s" % [zone,str(where.get("id","employer"))])
	return centered

func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var initial: Dictionary=current_scene.profile_snapshot()
	for key: String in ["store","garden","park"]: initial.starter.completed[key]=Time.get_unix_time_from_system()
	check(current_scene.profile_commit(initial),"Couldn't initialize disposable profile")
	var zones: Array[String] = ["bank","vet","salon","store","library"]
	var selected := OS.get_cmdline_user_args()
	if not selected.is_empty():
		if not check(selected.size()==1 and selected[0] in zones,"Choose one known business"):
			quit(failures); return
		zones = [selected[0]]
	for zone: String in zones:
		var town := current_scene
		var front := -1.0 if zone in ["store","cafe"] else 1.0
		var entry: Vector3 = TOWN.BUSINESS_DOORS[zone]
		town.player.position=entry+Vector3(0,.05,front*1.3)
		_key_e()
		if not check(town.changing,"Press E didn't open "+zone):
			quit(failures); return
		await scene_changed
		var room_map := current_scene
		await physics_frame
		await physics_frame
		if zone == "salon":
			room_map.player.position=Vector3(0,.04,-6.3)
			check(not room_map.room._near_clerk(),"Salon clerk must not interact from behind reception")
		# Clinic visits and delivery pickups now use their own stations.
		# Their dedicated playtests cover the full treatment and handoff.
		if zone in ["vet","store"]:
			room_map.player.position=room_map.room._desk()+Vector3.UP*.04
			_key_e()
			if not check(room_map.room.active_panel==zone,"Talk to the "+zone+" clerk"):
				quit(failures); return
			var caption := "Start clinic shift" if zone=="vet" else "Get hired: Delivery"
			var button := _find_button(room_map.room.fields,caption)
			if not check(button!=null and not button.disabled,caption+" unavailable"):
				quit(failures); return
			button.pressed.emit()
			if zone=="vet":
				check(is_instance_valid(room_map.room._visit.owner_actor),"Vet did not receive a customer")
			else:
				check(room_map.profile.memberships().has("delivery"),"Store did not hire for deliveries")
			room_map.room.close_modal()
			room_map.player.position=Vector3(0,.05,6.55)
			_key_e()
			if not check(room_map.changing,"Press E did not exit "+zone):
				quit(failures); return
			await scene_changed
			continue
		var employer: Dictionary=TASK_DATA.data.employerSites[zone]
		room_map.player.position=_clear_position(zone,employer,room_map)
		_key_e()
		if not check(room_map.room.is_modal_open(),"Employer talk not accessible for "+zone):
			quit(failures); return
		var hire := _find_button(room_map.room.fields,"Get hired: "+zone.capitalize())
		if not check(hire!=null,"Employer did not offer "+zone):
			quit(failures); return
		hire.pressed.emit()
		check(room_map.profile.memberships().has(zone),"Hire did not persist for "+zone)
		room_map.room.close_modal()
		if zone == "salon":
			var shift := room_map.room.get_node("SalonStyling") as Node3D
			room_map.player.position = shift.APPROACH+Vector3.UP*.05
			_key_e()
			check(shift.focused,"Hired Salon worker could not start at the chair")
			room_map.room.close_modal()
			room_map.player.position=Vector3(0,.05,6.55)
			_key_e()
			if not check(room_map.changing,"Press E didn't exit Salon"):
				quit(failures); return
			await scene_changed
			check(current_scene.profile.memberships().has(zone),"Salon employment did not survive the exit")
			continue
		if zone == "bank":
			var coins := room_map.room.coins as Node3D
			room_map.player.position = coins.APPROACH
			_key_e()
			check(coins.focused,"Hired Bank worker could not open the coin counter")
			room_map.room.close_modal()
			room_map.player.position = Vector3(0,.05,6.55)
			_key_e()
			if not check(room_map.changing,"Press E didn't exit Bank"):
				quit(failures); return
			await scene_changed
			check(current_scene.profile.memberships().has(zone),"Bank employment did not survive the exit")
			continue
		if zone == "library":
			var library := room_map.room.get_node("LibraryShelvingPreview") as Node3D
			room_map.player.position = library.CART+Vector3(0,.05,1.10)
			_key_e()
			check(library.category>=0,"Hired Library worker could not start at the return cart")
			await create_timer(.75).timeout
			room_map.player.position=Vector3(0,.05,6.55)
			_key_e()
			if not check(room_map.changing,"Press E didn't exit Library"):
				quit(failures); return
			await scene_changed
			check(current_scene.profile.memberships().has(zone),"Library employment did not survive the exit")
			continue
		var job: Dictionary=TASK_DATA.data.workTaskDefinitions[zone]
		room_map.player.position=_clear_position(zone,job.station,room_map)
		var stars: int=room_map.profile_snapshot().stars
		_key_e()
		check(room_map.profile_snapshot().work.get("name","")==zone,"Failed to start "+zone+" shift with E")
		for step: Dictionary in job.tasks:
			var position := _clear_position(zone,step,room_map)
			room_map.player.position=position
			_key_e()
			var active: Dictionary=room_map.profile_snapshot()
			if not check(active.work.has("started"),"Could not do "+zone+"/"+step.id): break
			room_map.room._process(.2)
			check(room_map.room.job_art.panel.visible and room_map.room.job_art.progress.visible,"Checklist not shown for "+zone)
			var started: float=active.work.started
			var completed: Dictionary=room_map.profile.advance(zone,position,started+float(step.durationMs)*.001+.015)
			check(completed.get("ok",false),"Progression could not advance "+zone+"/"+step.id)
		check(room_map.profile_snapshot().stars==stars+3 and room_map.profile_snapshot().work.is_empty(),"Shift didn't persist stars: "+zone)
		room_map.player.position=Vector3(0,.05,6.55)
		_key_e()
		if not check(room_map.changing,"Press E didn't exit "+zone):
			quit(failures); return
		await scene_changed
		check(current_scene.profile.memberships().has(zone) and current_scene.profile_snapshot().stars==stars+3,"Lost profile on door from "+zone)
	print("ROOM SHIFTS: enter, hire, open the job station, verify job-specific progression, and return to Town for %s." % ", ".join(zones))
	quit(failures)
