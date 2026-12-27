extends SceneTree
## Exercise the real room, shutter and collectibles with a disposable diver.
const PROFILE := preload("res://game/progression/profile.gd")
const MISSION := preload("res://game/scuba/photo_missions.gd")
const PHOTOS := preload("res://game/scuba/reef_photos.gd")
var failures := 0
var path := "user://aquarium-check-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
var profile: RefCounted
var screens := OS.get_environment("SCUBA_SHOTS")

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool,label: String) -> void:
	if value: return
	push_error(label)
	failures+=1

func snap(label: String) -> void:
	if screens.is_empty() or DisplayServer.get_name()=="headless": return
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(screens.path_join("tank-"+label+".png"))==OK,label)

func _shop() -> void:
	set_meta("room_destination","dive_shop")
	change_scene_to_file("res://game/room.tscn")
	await scene_changed
	for i in 8: await physics_frame
	var room: Node = current_scene.room
	current_scene.player.position=room._tank.to_global(Vector3(0,.04,1.84))
	current_scene.look_yaw=PI
	current_scene.look_pitch=-.22
	current_scene._update_camera()
	check(room.interaction_prompt()=="View reef aquarium","Aquarium prompt at the glass")

func _run() -> void:
	profile=PROFILE.new(path,42)
	set_meta("willowbrook_profile",profile)
	set_meta("willowbrook_save_override",path)
	set_meta("fishing_save_override","")
	check(PHOTOS.record_photo("clownfish",profile).ok,"Old album with Clownfish")
	await _shop()
	var room: Node = current_scene.room
	check(room._tank.fish.is_empty(),"Existing photos do not skip the mission")
	current_scene.player.position=Vector3(-1.5,.04,0)
	check(room.interact(),"Dive Master dialogue")
	await snap("master")
	var missions: Button
	for button in room._panel.find_children("*","Button",true,false):
		if button.text=="Photo missions & aquarium": missions=button
	if missions==null:
		push_error("Dive Master is missing the photo missions button")
		quit(1)
		return
	missions.pressed.emit()
	var board: Control = room._panel
	await snap("first")
	board.action.pressed.emit()
	check(profile.snapshot().reef_survey=={"done":0,"shots":0},"Accept through Dive Master")
	check(not MISSION.submit(profile,null,"claim",0),"No early payout")
	board.action.pressed.emit()
	check(is_instance_valid(room._trip),"Start dive from an accepted mission")
	room.close_modal()
	await process_frame
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	for i in 5: await physics_frame
	var reef := current_scene
	reef.set_physics_process(false)
	reef.art.set_process(false)
	for round_id in 5:
		if round_id>0:
			check(MISSION.submit(profile,null,"start",round_id),"Start mission "+str(round_id))
			reef.finder.refresh()
		var targets := MISSION.pair(round_id)
		for index in ([0,1] if round_id%2==0 else [1,0]):
			var target: Dictionary = targets[index]
			var at := MISSION.point(target)
			if index==0:
				for fish in reef.art._fish:
					if fish.species==PHOTOS.entry_for_id(target.id).species:
						at=fish.node.global_position
						break
			var direction := Vector3.FORWARD if target.id in ["peach","crystal"] else Vector3.BACK
			var diver_pos := at+direction*3.4-Vector3.UP*1.2
			diver_pos.y=maxf(diver_pos.y,reef.art.floor_at(diver_pos)+.91)
			reef.diver.position=diver_pos
			reef._pitch=.26+(diver_pos.y-at.y+1.2)*.26
			reef._yaw=PI if direction==Vector3.FORWARD else 0.0
			reef.avatar.rotation.y=reef._yaw+PI
			reef._update_camera(0.0)
			reef.finder.update(.03,false)
			check(not reef.finder._ready_shot,"No instant focus")
			if round_id==0 and index==0:
				check(not reef.take_photo().ok,"A rushed shutter cannot complete the mission")
				reef.treasure_banner.hide()
			for i in 35: reef.finder.update(1./60.,false)
			check(reef.finder._ready_shot and reef.finder.subject==target.id,"Frame "+target.name)
			if round_id==0:
				reef._flash.hide()
				reef.treasure_banner.hide()
				await snap(target.id)
			var result: Dictionary = reef.take_photo()
			check(result.get("subject")==target.id,"Shutter records "+target.name)
			check(PROFILE.new(path).snapshot().reef_survey==profile.snapshot().reef_survey,"Reload after each photo")
			if failures>0:
				quit(1)
				return
		check(profile.snapshot().reef_survey.shots==3,"Both pictures ready")
		if round_id<4:
			check(MISSION.submit(profile,null,"claim",round_id),"Turn in at counter")
			check(not MISSION.submit(profile,null,"claim",round_id),"Prevent repeat claim")
	profile=PROFILE.new(path)
	set_meta("willowbrook_profile",profile)
	await _shop()
	room=current_scene.room
	check(room._tank.fish.size()==4,"Four prior fish visible on arrival")
	await snap("shop")
	check(room.interact(),"Open from room")
	board=room._panel
	await snap("ready")
	board.action.pressed.emit()
	check(profile.get_stars()==25 and profile.snapshot().reef_photos.size()==5,"Five payouts, keep species IDs unique")
	check(room._tank.count==5 and board.tank.fish.size()==5 and board.tank._haul.mesh!=null,"Fish and relics in both tanks")
	check(MISSION.pair(5)[1]!=MISSION.pair(0)[1],"New pair after a circuit")
	board.feed.pressed.emit()
	check(board.tank._food>0,"Feed aquarium inhabitants")
	for i in 320: await process_frame
	await snap("full")
	if not screens.is_empty() and DisplayServer.get_name()!="headless":
		root.size=Vector2i(390,760)
		await snap("portrait")
		root.size=Vector2i(640,360)
		await snap("compact")
		check(not board.feed.get_global_rect().intersects(board._sheet.get_global_rect()),"Compact controls stay beside the assignment")
	board.back.pressed.emit()
	check(not room.is_modal_open(),"Close from glass")
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	if failures==0: print("PASS five reef photo missions, both orders, album, save recovery, tank, payout and repeat rotation")
	quit(1 if failures else 0)
