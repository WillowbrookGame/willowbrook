extends SceneTree
const PROFILE:=preload("res://game/progression/profile.gd")
const TOWN:=preload("res://game/town_layout.gd")
const BOOK:=preload("res://game/home/aquarium_collection.gd")
var path:="user://tank-%s-%s.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
var failed:=false

func _initialize() -> void:
	run.call_deferred()

func check(value: bool,detail: String) -> void:
	if not value:
		failed=true
		push_error(detail)

func frames(n:=5) -> void:
	for i in n: await physics_frame

func snap(label: String) -> void:
	var folder:=OS.get_environment("SCUBA_SHOTS")
	await frames()
	if folder=="" or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join("home-tank-"+label+".png"))

func tap(button: Button) -> void:
	for pressed in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.pressed=pressed
		event.position=button.get_global_rect().get_center()
		root.push_input(event,true)

func run() -> void:
	var profile:=PROFILE.new(path)
	var data:=profile.snapshot()
	data.home={"plot":0,"variant":"starter"}
	data.reef_survey={"done":7,"shots":-1}
	data.storm_log=15
	data.gear_log=65535
	var wire: Dictionary=JSON.parse_string('{"fish":[1,2,1,1,1],"decor":[3,7,15,11,26],"light":1}')
	check(BOOK.valid(wire,BOOK.for_owner(data)),"Browser numbers match the owner's collection")
	check(BOOK.from_wire(wire).decor==[3,7,15,11,26],"Normalize wire IDs for cycling")
	check(profile.commit(data),"Seed collection")
	set_meta("willowbrook_profile",profile)
	set_meta("willowbrook_save_override",path)
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	current_scene.player.position=TOWN.HOME_DOORS[0]+Vector3(0,.04,1.3)
	current_scene._interact()
	await scene_changed
	var map:=current_scene
	var room: Node=map.room
	await frames(8)
	room._home_menu()
	var editor: Node=room._editor
	editor._workshop_action("unpack")
	await frames()
	var index: int=editor._edit_indices.find_custom(func(i): return editor._edit_pieces[i].kind=="aquarium")
	check(index>=0,"Free kit includes aquarium")
	editor._choose_furniture(index)
	editor._edit_at=Vector2(0,-3.75)
	editor._refresh_furniture_preview()
	await snap("place")
	editor._apply_furniture_edit()
	room.close_modal()
	await frames()
	map.player.position=Vector3(0,.04,-.52)
	map.look_yaw=0.
	map.look_pitch=-.18
	map._update_camera()
	await snap("room")
	map.player.position=Vector3(0,.04,-2.1)
	check(room.interaction_prompt()=="View reef aquarium" and room.interact(),"Approach and view")
	var board: Control=room._tank_panel
	if board==null:
		quit(1)
		return
	check(board.tank.fish.size()==7 and board.tank.layout.fish==[2,2,1,1,1],"Photo fish")
	await snap("fish")
	board._steps[0].pressed.emit()
	board._lights.pressed.emit()
	board._feed.pressed.emit()
	check(board.tank._food>0 and board.tank.fish.size()==6,"Feed and choose fish")
	board._tabs[1].pressed.emit()
	board._steps[1].pressed.emit()
	check(board.tank.layout.decor[0]==3,"Move to first unlocked relic")
	check(room.art.aquarium.layout.light==0 and not profile.snapshot().has("homeAquarium"),"Preview is private")
	board._close.pressed.emit()
	await frames()
	room.interact()
	board=room._tank_panel
	check(board.tank.layout.light==0,"Cancel reverts")
	board._tabs[1].pressed.emit()
	for id in 28:
		var sample: Dictionary=board.tank.layout.duplicate(true)
		sample.decor=[-1,-1,id,-1,-1]
		board.tank.arrange(sample)
		check(board.tank.ornaments[2]!=null,"Build ornament "+str(id))
	var layout: Dictionary={"fish":[2,1,1,1,1],"light":1,"decor":[3,7,15,11,26]}
	board.tank.arrange(layout)
	board._refresh()
	await snap("decor")
	for window in [Vector2i(360,640),Vector2i(768,432),Vector2i(1080,664)]:
		root.size=window
		await frames()
		tap(board._lights)
		await snap(str(window.x))
		for w in board.get_children():
			if w is Button: check(root.get_visible_rect().grow(1).encloses(w.get_global_rect()),"Button fits "+w.text)
	check(board.tank.layout==layout,"Touch cycles all three lights")
	tap(board._save)
	await frames()
	var persisted:=PROFILE.new(path).snapshot()
	check(persisted.get("homeAquarium")==layout and room.art.aquarium.layout==layout,"Saved layout and physical tank")
	room.close_modal()
	await frames()
	map.player.position=Vector3(-1,.04,-.52)
	map._update_camera()
	await snap("finished")
	map.player.position=Vector3(0,.04,-2.1)
	map.guest_variant="starter"
	var row: Dictionary={"kind":"aquarium","id":"decor-0","room":0,"rotation":0,"x":0,"z":-3.75,"aquarium":layout.duplicate(true)}
	var scene: Dictionary={"variant":"starter","owner":false,"decor":[row]}
	map.apply_home_scene(scene)
	check(room.interact(),"Guest can inspect")
	board=room._tank_panel
	check(board._guest and board.tank.layout==layout and board._save==null,"Read-only view")
	await snap("visitor")
	var update:=scene.duplicate(true)
	update.decor[0].aquarium.light=4
	map.apply_home_scene(update)
	check(board.tank.layout.light==4 and profile.snapshot().homeAquarium.light==1,"Visitor sees the owner’s Starry lagoon without unlocking it")
	map.apply_home_scene({"variant":"starter","owner":false,"decor":[]})
	check(not room.is_modal_open(),"Packing closes the visitor view")
	unload_current_scene()
	await frames()
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(path+suffix)
	if not failed: print("PASS home aquarium placement, 28 ornaments, touch, editing, feeding, saves and visiting")
	quit(int(failed))
