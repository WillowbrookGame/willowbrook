extends SceneTree
## Both ways in and out, including touch, scale restoration, and saved unlocks.
const Ray := preload("ray.gd")
var failed := false

func _initialize() -> void: run.call_deferred()

func expect(ok: bool,msg: String) -> void:
	if not ok:
		push_error(msg)
		failed=true
	else: print("OK ",msg)

func wait_steps(n: int) -> void:
	for i in n: await physics_frame

func press(b: Button) -> void:
	for down: bool in [true,false]:
		var event := InputEventScreenTouch.new()
		event.index=3
		event.pressed=down
		event.position=b.get_global_rect().get_center()
		root.push_input(event,true)

func run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/firefly/bugs/lobby.tscn")
	await scene_changed
	await wait_steps(12)
	var lobby := current_scene
	lobby.player.position=Ray.AT+Vector3(0,.12,1.67)
	await wait_steps(7)
	expect(lobby._interaction_text()=="Shrink to ant size","Machine prompt")
	var appearance: String=lobby.arena_avatar.get_meta("avatar_id")
	var old := root.scaling_3d_scale
	lobby._interact()
	await wait_steps(98)
	if current_scene.scene_file_path!=Ray.PATH:
		push_error("Machine interaction did not enter adventure")
		quit(1)
		return
	var tiny := current_scene
	expect(tiny.avatar.get_meta("avatar_id")==appearance,"Museum carries the correct avatar")
	press(tiny.hud.choices[0])
	await wait_steps(4)
	expect(tiny.hud.page=="","Tap to play")
	press(tiny.hud.book)
	await wait_steps(4)
	expect(tiny.hud.page=="map" and not tiny.player.is_physics_processing(),"Open map on touch")
	press(tiny.hud.choices[4])
	await wait_steps(5)
	expect(tiny.area==4 and tiny.player.is_physics_processing(),"Tap a new area")
	tiny.set_zone_modal(true)
	expect(not tiny.player.is_physics_processing(),"Family menu suspends motion")
	tiny.set_zone_modal(false)
	tiny.leave()
	await wait_steps(26)
	expect(current_scene.current_zone_id()=="museum" and is_equal_approx(root.scaling_3d_scale,old),"Return to museum and restore rendering")
	var local=get_meta("willowbrook_profile")
	var saved: Dictionary=local.snapshot()
	saved.tiny={"bits":4127,"home":0,"paint":0}
	expect(local.commit(saved),"Seed finished profile")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	await wait_steps(16)
	var town := current_scene
	var pos: Vector3=town.player.position
	town.backpack.toggle()
	expect(town.backpack.shrink_button.is_visible_in_tree(),"Portable ray in Town backpack")
	var key := InputEventKey.new()
	key.physical_keycode=KEY_X
	key.pressed=true
	root.push_input(key,true)
	key.pressed=false
	root.push_input(key,true)
	await wait_steps(96)
	if current_scene.scene_file_path!=Ray.PATH:
		push_error("Backpack interaction did not enter adventure")
		quit(1)
		return
	expect(current_scene.hud.page=="" and current_scene.bits==4127,"Permanent access skips first visit story")
	current_scene.leave()
	await wait_steps(28)
	expect(current_scene.current_zone_id()=="town" and current_scene.player.position.distance_to(pos)<.5,"Portable return to same Town spot")
	quit(1 if failed else 0)
