extends SceneTree
## Exercise the actual loading overlay with a renderer, or check every route
## and its animation assets with --headless. No live users or saved progress.
const TRAVEL := preload("res://game/travel/transition.gd")
const FLIGHT := preload("res://game/travel/flight.gd")
const TOWN := "res://game/town.tscn"
const ROOM := "res://game/room.tscn"
const DASH := "res://game/mail_dash/dash.tscn"
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	var keys := {}
	for path: String in TRAVEL.ROUTES:
		_check(ResourceLoader.exists(path),path)
		keys[TRAVEL.destination(self,path)[0]] = true
	for id: String in TRAVEL.ROOM_NAMES:
		set_meta("room_destination",id)
		var route := TRAVEL.destination(self,ROOM)
		_check(route[1]==TRAVEL.ROOM_NAMES[id],"Wrong destination for "+id)
		keys[route[0]] = true
	remove_meta("room_destination")
	_check(TRAVEL.destination(self,DASH)==["plane","Air Mail Dash"],"Missing Air Mail Dash route")
	_check(keys.size()==20,"Expected all 20 travel shots")
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	root.add_child(viewport)
	for key: String in keys:
		var stage := FLIGHT.new()
		viewport.add_child(stage)
		stage.build(key)
		var bear := stage.bear
		var start := bear.head.global_transform
		var pose := bear.head.transform
		var wrist: Transform3D = bear.hands[1].global_transform
		var grips := {}
		if key=="paint":
			var marker := stage.action.marker
			for side in [-1,1]:
				var paw: MeshInstance3D = bear.hands[side]
				# Contact on the side of the handle and beneath the fore-end.
				var contact := Vector3(-.1,.26,-.23) if side==-1 else Vector3(-.065,.59,.64)
				_check(paw.get_aabb().has_point(paw.to_local(marker.to_global(contact))),"Paw missed marker")
				grips[side] = marker.global_transform.affine_inverse()*paw.global_transform
		stage.pose(.21)
		_check(not start.is_equal_approx(bear.head.global_transform),key+" has no motion")
		_check(not pose.is_equal_approx(bear.head.transform),key+" has a fixed head")
		var closed := false
		var previous := start.origin
		var step := 0.0
		for frame in range(1,121):
			stage.pose(frame/120.)
			closed = closed or bear.eyes.scale.y<.25
			step = maxf(step,previous.distance_to(bear.head.global_position))
			previous = bear.head.global_position
			for side in grips:
				var expected: Transform3D = stage.action.marker.global_transform*grips[side]
				_check(expected.is_equal_approx(bear.hands[side].global_transform),"Paw slipped on marker at frame "+str(frame))
			if key=="skate":
				for s in [-1,1]:
					_check(is_equal_approx(bear.boots[s].position.y,-1.054),"Skater lost board contact")
		_check(closed,key+" missing blink")
		_check(step<.295,key+" sharp jump in head motion "+str(step))
		stage.pose(1.)
		_check(start.is_equal_approx(bear.head.global_transform),key+" head jumps when looping")
		_check(wrist.is_equal_approx(bear.hands[1].global_transform),key+" hand jumps when looping")
		if key=="paint":
			var lane := stage.action
			stage.pose(lane.POP)
			_check(lane.ball.visible and lane.ball.position.is_equal_approx(lane.marker.to_global(lane.BORE)),"Paintball missed the muzzle")
			stage.pose(lane.LAND)
			_check(not lane.ball.visible and lane.splat.visible and lane.ball.position.is_equal_approx(lane.HIT),"Paint missed the bullseye")
			stage.pose(.98)
			_check(not lane.splat.visible,"Paint didn't clear on the spin")
		stage.free()
		_check(FileAccess.file_exists("res://browser-preview/travel/"+key+".webp"),key+" first frame missing")
		_check(FileAccess.file_exists("res://browser-preview/travel/"+key+".mp4"),key+" Web loop missing")
	viewport.free()
	if DisplayServer.get_name()!="headless":
		await _round_trip()
	if failures==0: print("PASS ",keys.size()," travel shots, loops and destinations")
	quit(1 if failures else 0)


func _round_trip() -> void:
	change_scene_to_file(TOWN)
	await scene_changed
	await RenderingServer.frame_post_draw
	await process_frame
	var town := current_scene
	var door: Vector3 = preload("res://game/town_layout.gd").BUSINESS_DOORS["cafe"]
	town.player.position = door + Vector3(0,.05,-1.3)
	town._interact()
	_check(root.has_node(TRAVEL.LAYER) and town.changing,"Missing door cover")
	_check(await TRAVEL.change(self,TOWN)==ERR_BUSY,"Overlapping trip accepted")
	await _arrive(ROOM)
	_check(current_scene.room_id=="cafe","Wrong interior")
	current_scene.go_to_town()
	await _arrive(TOWN)
	_check(current_scene.player.position.distance_to(door)<2.2,"Lost return point")
	var depot: Vector3 = current_scene.get_node("DashDepot/Board").global_position
	var avatar: String = current_scene.arena_avatar.get_meta("avatar_id")
	current_scene.player.global_position = depot+Vector3(0,.12,1)
	_check(current_scene._interaction_text()=="Air Mail Dash","Missing garage prompt")
	current_scene._interact()
	_check(root.has_node(TRAVEL.LAYER) and has_meta("mail_runner"),"Missing garage departure")
	await _arrive(DASH)
	_check(current_scene.rider.avatar_id==avatar and not has_meta("mail_runner"),"Lost Air Mail Dash avatar")
	current_scene.press("exit")
	await _arrive(TOWN)
	_check(current_scene.player.global_position.distance_to(depot)<2.2 and not has_meta("dash_return"),"Lost garage return point")
	unload_current_scene()
	for i in 8: await process_frame


func _arrive(path: String) -> void:
	await scene_changed
	_check(root.has_node(TRAVEL.LAYER),"Cover removed before first draw")
	_check(current_scene.scene_file_path==path,"Expected "+path)
	await RenderingServer.frame_post_draw
	await process_frame
	_check(not root.has_node(TRAVEL.LAYER),"Cover stayed open")
