extends SceneTree

const TOWN := preload("res://game/town_layout.gd")
const PROFILE := preload("res://game/progression/profile.gd")

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool,text: String) -> bool:
	if not ok:
		push_error(text)
		quit(1)
	return ok

func button(room: Node,text: String) -> Button:
	for b: Button in room.fields.find_children("*","Button",true,false):
		if b.text==text: return b
	return null

func run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	var profile := PROFILE.new("")
	var p := profile.snapshot()
	p.starter.completed = {"park":true,"garden":true}
	p.stars=57
	profile.commit(p)
	set_meta("willowbrook_profile",profile)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	if not expect(not town.get_node("TownLayout/TownNpcs").actors.has("park"),"Old Mayor left at park"): return
	if not expect(town.has_node("TownLayout/CityHall"),"Hall exterior missing"): return
	if not expect(not profile.hire("park","town",Vector3(24,.04,-26)).ok,"Old outdoor hire still accepted"): return
	var door := TOWN.CITY_HALL_DOOR
	town.player.position = door + Vector3(0,.04,1.85)
	if not expect(town._interaction_text()=="Enter City Hall","Normal Hall door route blocked"): return
	town._interact()
	await scene_changed
	var hall := current_scene
	if not expect(hall.current_zone_id()=="city_hall" and hall.room.art.conversation_actor!=null,"Mayor room didn't load"): return
	if not expect(not hall.room._near_mayor(),"Counter usable from the door"): return
	hall.player.position = Vector3(0,.04,-2.95)
	for i in 20: await physics_frame
	if not expect(hall._interaction_text()=="Talk to the Mayor","Mayor prompt missing"): return
	hall._interact()
	var hire := button(hall.room,"Apply for park mowing")
	if not expect(hire!=null,"Mayor missing hiring"): return
	hire.pressed.emit()
	if not expect(profile.memberships().has("park") and button(hall.room,"Apply for park mowing")==null,"Park hire did not persist once"): return
	button(hall.room,"Park mowing classes").pressed.emit()
	button(hall.room,"Pay remaining 50 Stars").pressed.emit()
	if not expect(profile.get_stars()==7 and profile.work_reward("park")==10,"Hall class did not preserve park tier pay"): return
	hall.room.close_modal()
	hall.player.position = Vector3(0,.04,6.1)
	if not expect(hall._interaction_text()=="Return to town","Hall exit prompt missing"): return
	hall._interact()
	await scene_changed
	town = current_scene
	if not expect(town.player.position.distance_to(door+Vector3(0,.04,2.0))<.01,"Hall did not return to its plaza"): return
	town.player.position = Vector3(16,.14,-17.55)
	for i in 20: await physics_frame
	if not expect(town._interaction_text()=="Take the mower","Hired shift no longer starts at park bay"): return
	print("PASS City Hall physical Town/Room/exit routes, Mayor placement, one hire, existing tuition and park bay.")
	quit()
