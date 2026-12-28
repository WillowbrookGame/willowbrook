extends SceneTree

const MESSAGE_SCHEMA := preload("res://game/network/browser/message_schema.gd")

func _initialize() -> void:
	_run.call_deferred()

func expect(ok: bool, detail: String) -> bool:
	if not ok:
		push_error(detail)
		quit(1)
	return ok

func _run() -> void:
	var world := {"type":"world","zone":"private","presence":[],"players":[],"homeScene":{"owner":false,"variant":"starter","decor":[],"visitors":[]}}
	if not expect(MESSAGE_SCHEMA.valid(world),"Old home visit packets must still work"): return
	world.homeScene.petSpecies = ["cat","cat","dog"]
	if not expect(MESSAGE_SCHEMA.valid(world),"Guest pet models should parse"): return
	world.homeScene.petSpecies = [{"species":"cat","id":"private-id"}]
	if not expect(not MESSAGE_SCHEMA.valid(world),"Guest packet accepted private pet row"): return
	world.homeScene.petSpecies = ["unknown-pet"]
	if not expect(not MESSAGE_SCHEMA.valid(world),"Guest packet accepted unknown species"): return

	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	set_meta("room_destination","home")
	set_meta("room_plot",0)
	set_meta("room_guest_variant","starter")
	var err := change_scene_to_file("res://game/room.tscn")
	if not expect(err==OK,"Failed to open real guest entry scene"): return
	await scene_changed
	var map := current_scene
	if not expect(map.room._visiting() and map.room.pets.get_child_count()==0,"Guest room starts without personal pets"): return
	map.room._home_menu()
	if not expect(not map.room.is_modal_open() and map.room._editor==null,"Guest opened owner tools"): return
	for path in map.room.EDITOR_PARTS:
		if not expect(not ResourceLoader.has_cached(path),"Guest loaded owner tools: "+path): return
	var chair := {"kind":"chair","id":"guest-chair","room":0,"x":-2,"z":-2,"rotation":0}
	var snapshot := {"owner":false,"variant":"starter","decor":[chair],"petSpecies":["cat","cat","dog"]}
	map.apply_home_scene(snapshot)
	for step in range(8):
		await physics_frame
		if map.room.pets.get_child_count()==3: break
	if not expect(map.room.pets.get_child_count()==3 and map.room.art.decor.get_child_count()==1,"Pets and furniture render together"): return
	var pets: Node = map.room.pets
	var actor := pets.get_child(0)
	map.apply_home_scene(snapshot)
	await physics_frame
	if not expect(pets.get_child_count()==3 and pets.get_child(0)==actor,"Unchanged packets rebuilt the pet models"): return
	map.apply_home_scene({"owner":false,"variant":"starter","decor":[chair]})
	await process_frame
	await process_frame
	if not expect(pets.get_child_count()==0 and map.room.art.decor.get_child_count()==1,"Omitted pet display did not clear"): return
	map.apply_home_scene(snapshot)
	await physics_frame
	map.visit_ejected()
	if not expect(map.changing and map.guest_pet_species.is_empty(),"Ejection should clear pets and start returning to Town"): return
	await scene_changed
	if not expect(current_scene.scene_file_path.ends_with("/town.tscn"),"Ejected guest did not return to Town"): return
	print("PASS real guest scene renders both cats and dog with furniture, preserves models across updates, and clears pets on lease loss")
	quit()
