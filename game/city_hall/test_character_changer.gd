extends SceneTree
const CHANGER := preload("res://game/city_hall/character_changer.gd")

class MayorFixture extends Node:
	var host: Node3D
	var hud: CanvasLayer
	var near := false
	func _near_mayor() -> bool: return near
	func _account(): return null
	func close_modal() -> void: host.set_zone_modal(false)

func _initialize() -> void:
	_run.call_deferred()

func _expect(test: bool, reason: String) -> bool:
	if not test:
		push_error(reason)
		quit(1)
	return test

func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var world := current_scene as Node3D
	var p: Dictionary = world.profile_snapshot()
	p.stars = 50
	p.character = "robot"
	p.wardrobe = {"owned":["33"],"style":"---3-","revision":2}
	world.profile_commit(p)
	var mayor := MayorFixture.new()
	mayor.host = world
	mayor.hud = world.get_node("WorldHUD")
	world.add_child(mayor)
	CHANGER.open(mayor)
	if not _expect(not mayor.hud.has_node("CharacterChanger"),"Opened from across the room"): return
	mayor.near = true
	CHANGER.open(mayor)
	await process_frame
	var ui := mayor.hud.get_node("CharacterChanger") as CHANGER
	if not _expect(ui.confirm.disabled and ui.cards.get_child_count()==6,"Current legacy alias should be disabled on the first page"): return
	if CHANGER.BOOK.data.characters.size()>6:
		ui.following.pressed.emit()
		var new_id: String = CHANGER.BOOK.data.characters.slice(6).front()
		if not _expect(ui.cards.has_node("Choice_"+new_id) and ui.cards.get_child_count()==6,"Expanded portraits did not fit a separate page"): return
		ui.cards.get_node("Choice_"+new_id).pressed.emit()
		if not _expect(ui.mirror.model.get_meta("avatar_id")==new_id and not ui.confirm.disabled,"Distinct kid sharing the old rig must be selectable"): return
		ui.previous.pressed.emit()
	ui.cards.get_node("Choice_female-a").pressed.emit()
	if not _expect(ui.mirror.model.get_meta("style")=="---3-" and ui.confirm.text=="Confirm free change","Preview did not keep the worn bag or show free choice"): return
	ui.back.pressed.emit()
	await process_frame
	if not _expect(world.profile_snapshot()==p and not world.zone_modal,"Closing consumed something or left movement locked"): return
	CHANGER.open(mayor)
	await process_frame
	ui = mayor.hud.get_node("CharacterChanger")
	ui.cards.get_node("Choice_female-a").pressed.emit()
	ui.confirm.pressed.emit()
	if not _expect(world.profile_snapshot().character=="female-a" and world.profile_snapshot().stars==50,"First different choice was not free"): return
	if not _expect(world.arena_avatar.get_meta("avatar_id")=="female-a" and world.arena_avatar.get_meta("style")=="---3-","Saved world avatar didn't retain the outfit"): return
	ui.cards.get_node("Choice_female-d").pressed.emit()
	if not _expect(ui.confirm.text=="Change for 50 Stars","Missing explicit later price"): return
	ui.confirm.pressed.emit()
	if not _expect(world.profile_snapshot().character=="female-d" and world.profile_snapshot().stars==0 and ui.confirm.disabled,"Paid switch failed or can consume a duplicate"): return
	ui.cards.get_node("Choice_male-e").pressed.emit()
	if not _expect(ui.confirm.disabled and ui.mirror.model.get_meta("avatar_id")=="male-e","Unfunded player must be allowed to preview but not buy"): return
	ui.back.pressed.emit()
	world.get_tree().reload_current_scene()
	await scene_changed
	world = current_scene
	if not _expect(world.arena_avatar.get_meta("avatar_id")=="female-d" and world.arena_avatar.get_meta("style")=="---3-","Character or outfit failed to reload"): return
	print("PASS: City Hall portraits, same alias no-op, free preview/cancel, paid confirm, no-funds preview, outfit and reload.")
	quit(0)
