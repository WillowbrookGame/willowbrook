extends SceneTree
## Never use a saved profile here. The real home controller performs the same
## placed-piece check as this fixture before it calls the fitting mirror.
const TOWN := preload("res://game/town_layout.gd")
const WARDROBE := preload("res://game/wearables/wardrobe.gd")

class TestHome extends Node:
	var id := "home"
	var host: Node
	var hud: CanvasLayer
	var player: Node3D
	var visiting := false
	var furniture := []
	func _account(): return null
	func is_modal_open() -> bool: return false
	func _visiting() -> bool: return visiting
	func _snapshot() -> Dictionary:
		var p: Dictionary = host.profile_snapshot()
		p.furniture = furniture
		return p

func _initialize() -> void:
	_run.call_deferred()

func _expect(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok

func _interact() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	current_scene._unhandled_key_input(event)

func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var profile: Dictionary = current_scene.profile_snapshot()
	profile.stars = 10
	if not _expect(current_scene.profile_commit(profile),"Could not seed shopper"): return
	current_scene.player.position = TOWN.BUSINESS_DOORS["store"] + Vector3(0,.04,-1.3)
	_interact()
	await scene_changed
	var map := current_scene
	var room: Node = map.room
	await physics_frame
	await physics_frame
	map.player.position = Vector3(0,.04,-1.55)
	_interact()
	var buttons: Array = room.fields.find_children("*","Button",true,false).filter(func(b): return b.text=="Clothes")
	if not _expect(buttons.size()==1,"Clothes missing for a player without a home"): return
	buttons.front().pressed.emit()
	await process_frame
	var ui := room.hud.get_node_or_null("FittingMirror") as WARDROBE
	if not _expect(ui and ui.shop and map.zone_modal and not room.is_modal_open(),"Shop didn't take the modal"): return
	ui.tabs.get_child(3).pressed.emit()
	ui.rack.get_node("Piece33").pressed.emit()
	if not _expect(ui.mirror.model.get_meta("style")=="---3-" and map.profile_snapshot().stars==10,"Preview must be free"): return
	ui.submit.pressed.emit()
	ui.submit.pressed.emit()
	var p: Dictionary = map.profile_snapshot()
	if not _expect(p.stars==4 and p.wardrobe.owned==["33"] and p.wardrobe.style=="-----","Buy spent the wrong Stars or equipped the bag"): return
	ui.tabs.get_child(0).pressed.emit()
	if not _expect(ui.submit.disabled,"Unaffordable outfit must not be purchasable"): return
	ui._close()
	await process_frame
	if not _expect(room.is_modal_open(),"Back didn't return to the shopkeeper"): return
	room.close_modal()
	var home := TestHome.new()
	home.host = map
	home.hud = room.hud
	home.player = map.player
	room.add_child(home)
	home.furniture = [{"kind":"wardrobe","quantity":1}]
	WARDROBE.open(home)
	if not _expect(not map.zone_modal,"Packed wardrobe must not open"): return
	home.furniture = [{"kind":"wardrobe","room":0,"x":0,"z":-2.5,"rotation":0}]
	home.visiting = true
	WARDROBE.open(home)
	if not _expect(not map.zone_modal,"Guest wardrobe must not open"): return
	home.visiting = false
	WARDROBE.open(home)
	await process_frame
	ui = home.hud.get_node_or_null("FittingMirror")
	if not _expect(ui and not ui.shop and ui.rack.has_node("Piece01") and not ui.rack.has_node("Piece03"),"Wardrobe showed unpaid items"): return
	ui.tabs.get_child(3).pressed.emit()
	if not _expect(ui.rack.has_node("Piece30") and ui.rack.has_node("Piece32") and ui.rack.has_node("Piece33") and not ui.rack.has_node("Piece31"),"Expected no bag, original, and purchase"): return
	ui.rack.get_node("Piece33").pressed.emit()
	ui.submit.pressed.emit()
	if not _expect(map.profile_snapshot().wardrobe.style=="---3-" and map.arena_avatar.get_meta("style","")=="---3-","Wear didn't update world avatar"): return
	ui.reset.pressed.emit()
	ui.submit.pressed.emit()
	if not _expect(map.profile_snapshot().wardrobe.style=="-----" and map.profile_snapshot().stars==4,"Reset should cost nothing"): return
	ui._close()
	await process_frame
	if not _expect(not map.zone_modal,"Wardrobe left movement locked"): return
	print("PASS: Store clothes without a house, preview, pay once, insufficient Stars, placed owner only, wear and restore.")
	quit(0)
