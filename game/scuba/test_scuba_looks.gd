extends SceneTree
const PROFILE:=preload("res://game/progression/profile.gd")
const LOGBOOK:=preload("res://game/scuba/dive_log.gd")
const COLLECTION:=preload("res://game/home/aquarium_collection.gd")
var failed:=0
var shots:=OS.get_environment("SCUBA_SHOTS")

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,reason: String) -> void:
	if not ok:
		push_error(reason)
		failed+=1

func frames(n: int) -> void:
	for i in n: await physics_frame

func snap(label: String) -> void:
	if shots.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join("locker-"+label+".png"))

func run() -> void:
	var file:="user://looks-%d-%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
	var profile:=PROFILE.new(file)
	set_meta("willowbrook_save_override",file)
	set_meta("willowbrook_profile",profile)
	set_meta("fishing_save_override","")
	check(not LOGBOOK.save(profile,"10000"),"No unearned gear")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	var reef:=current_scene
	await frames(6)
	check(reef._distance<1 and reef.avatar.get_meta("dive_look")=="00000","New diver")
	check(await reef._log_return() and profile.snapshot().dive_style.dives==0,"Short swims don't count")
	reef.diver.touch_motion=Vector2(0,-1)
	for i in 1100:
		await physics_frame
		if reef._distance>=60: break
		if i%200==199: reef.diver.touch_motion*=-1
	reef.diver.touch_motion=Vector2.ZERO
	check(reef.back.active and reef._distance==60,"Travel fills log")
	await snap("earned")
	reef.return_to_shop()
	await scene_changed
	await frames(8)
	var shop: Node=current_scene.room
	check(profile.snapshot().dive_style.dives==1 and is_instance_valid(shop._reward),"One return, one reward")
	await snap("unlock")
	shop._reward.pressed.emit()
	await frames(12)
	var locker: Node=shop._panel
	check(locker._tier==1 and not locker._equip.disabled,"Preview new gear")
	await snap("tiger")
	locker._equip.pressed.emit()
	locker._options[2].pressed.emit()
	check(locker._equip.disabled and profile.snapshot().dive_style.look=="10000","Locked preview only")
	await snap("locked")
	var old_size:=root.size
	root.size=Vector2i(360,640)
	await frames(5)
	await snap("portrait")
	for b in locker._tabs+locker._options+[locker._equip,locker._close]:
		check(root.get_visible_rect().grow(1).encloses(b.get_global_rect()),"Portrait fit "+b.text)
	root.size=old_size
	await frames(4)
	shop.close_modal()
	await frames(3)
	for i in range(2,13):
		check(LOGBOOK.save(profile) and not LOGBOOK.reward(i).is_empty(),"Reward %d"%i)
		check(COLLECTION.for_owner(profile.snapshot()).light==2+floori(i/6.),"Lamp tier")
	shop._open_dialogue()
	await frames(4)
	await snap("menu")
	shop.open_locker()
	locker=shop._panel
	var preview: Node3D=locker._diver
	var patterned: Mesh=locker._pattern
	for i in 6:
		locker._tabs[i].pressed.emit()
		for tier in [1,2]:
			locker._options[tier].pressed.emit()
			check(locker._diver==preview and locker._pattern==patterned,"Reuse diver and suit geometry")
			check(preview.visible==(i!=5),"Show only the selected subject")
			if i<5: check(preview.get_meta("dive_look")[i]==str(tier),"Apply preview tier")
			await frames(32 if i!=2 else 90)
			check(root.get_visible_rect().encloses(locker._equip.get_global_rect()),"Equip visible")
			await snap("%d-%d"%[i,tier])
		if i<5: locker._equip.pressed.emit()
		else: check(locker._equip.disabled,"Aquarium kept separate")
	var saved: Dictionary=PROFILE.new(file).snapshot().dive_style
	check(saved=={"dives":12,"look":"22222"},"All five choices persist after reload")
	for i in 5:
		locker._tabs[i].pressed.emit()
		locker._options[0].pressed.emit()
		check(locker._subject==preview and preview.get_meta("dive_look")[i]=="0","Preview stock without saving")
		if i==0 and locker._body: check(locker._body.mesh==locker._stock,"Restore original mesh")
		if i==4: check(not preview.find_child("DiveMask",true,false).visible,"Remove preview mask")
	check(PROFILE.new(file).snapshot().dive_style==saved,"Discard stock previews")
	shop.close_modal()
	await frames(3)
	shop._open_dialogue()
	shop._start_trip()
	await frames(40)
	check(shop._trip.look=="22222","Boat uses suit")
	await snap("outbound")
	shop._trip.request_skip()
	await scene_changed
	reef=current_scene
	await frames(65)
	check(reef.avatar.get_meta("dive_look")=="22222" and reef.avatar.find_child("DiveMask",true,false)!=null,"Reef gear")
	await snap("swim")
	reef.set_dive_distance(60)
	check(await reef._log_return() and await reef._log_return() and profile.snapshot().dive_style.dives==13,"Idempotent return beyond the last reward")
	unload_current_scene()
	# Fixed-fps tests can exit before the mixer releases the reef's audio.
	var release_at:=Time.get_ticks_msec()+200
	while Time.get_ticks_msec()<release_at:
		if DisplayServer.get_name()=="headless": OS.delay_msec(10)
		await process_frame
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(file+suffix): DirAccess.remove_absolute(file+suffix)
	print("PASS dive log, preview, equipment, return and persistence" if failed==0 else "FAILED %d checks"%failed)
	quit(1 if failed else 0)
