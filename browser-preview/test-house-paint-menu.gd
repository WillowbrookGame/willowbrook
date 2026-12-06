extends SceneTree

const Profile := preload("res://game/progression/profile.gd")
const Lot := preload("res://game/progression/home_lot.gd")

class Host extends Node3D:
	var profile := Profile.new("")
	var modal := false
	func set_zone_modal(value: bool) -> void: modal = value

class Account extends Node:
	signal furniture_snapshot_changed
	signal furniture_result(ok: bool,message: String)
	signal pet_snapshot_changed
	signal yard_public_changed
	signal yard_result(ok: bool,message: String)
	signal house_paint_result(ok: bool,message: String)

	var home: Dictionary = {}
	var parcels: Array = []
	var pending := false
	var last_paint := ""
	var last_yard := ""
	var last_delivery := ""
	func furniture_deliveries() -> Array: return parcels
	func furniture_waiting() -> bool: return false
	func furniture_command(action: String,body: Dictionary) -> bool:
		if action!="pickup": return false
		last_delivery = body.deliveryId
		parcels.clear()
		furniture_snapshot_changed.emit()
		return true
	func saved_home() -> Dictionary: return home
	func saved_stars() -> int: return 45
	func yard_eligible() -> bool: return not home.is_empty()
	func yard_flags() -> Dictionary: return {"fence":false,"trees":false,"decor":false}
	func yard_exterior() -> Array: return []
	func buy_yard(kind: String) -> bool:
		last_yard = kind
		return true
	func yard_waiting() -> bool: return false
	func request_house_paint(id: String) -> bool:
		last_paint = id
		pending = true
		return true
	func house_paint_waiting() -> bool: return pending
	func complete(ok: bool) -> void:
		pending = false
		if ok: home.paint = last_paint
		house_paint_result.emit(ok,"Paint saved." if ok else "Could not save this color.")

var failures := 0
func ck(condition: bool,why: String) -> void:
	if not condition:
		failures += 1
		push_error(why)

func _initialize() -> void:
	_run.call_deferred()

func pad(key: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = key
	event.pressed = true
	root.push_input(event,true)

func click(button: Button) -> void:
	var center := button.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = center
	move.global_position = center
	root.push_input(move,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = center
		event.global_position = center
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)

func _run() -> void:
	var host := Host.new()
	root.add_child(host)
	var player := CharacterBody3D.new()
	host.add_child(player)
	var hud := CanvasLayer.new()
	host.add_child(hud)
	var account := Account.new()
	host.add_child(account)
	var lot := Lot.new()
	host.add_child(lot)
	var markers := {6:{"door":Vector3(0,0,-1),"mailbox":Vector3.ZERO,"yard":Vector3.ZERO},7:{"door":Vector3(12,0,-1),"mailbox":Vector3(12,0,0),"yard":Vector3(12,0,0)}}
	lot.setup(host,player,hud,[],markers,account)
	ck(not lot.interact() and not host.modal,"Guests must not open painting or yard interactions.")
	account.home = {"plot":6,"variant":"starter"}
	account.furniture_snapshot_changed.emit()
	ck(lot.interaction_prompt()=="Improve your yard" and lot.interact(),"Older server users retain the yard menu.")
	ck(not lot._yard_buttons.has("paint_sage"),"Don't offer paint to users on an older server.")
	pad(JOY_BUTTON_B)
	account.home.paint = "default"
	account.parcels = [{"id":"parcel123","homeId":6,"kind":"chair","quantity":1}]
	account.furniture_snapshot_changed.emit()
	ck(lot.interaction_prompt().begins_with("Pick up") and lot.interact() and account.last_delivery=="parcel123" and not host.modal,"Package collection must stay ahead of painting.")
	ck(lot.interaction_prompt()=="Home and yard" and lot.interact() and host.modal,"Owner opens paint from the normal yard entry.")
	await process_frame
	await process_frame
	ck(lot._yard_buttons.size()==10 and lot._yard_buttons.paint_default.text.ends_with("✓"),"Six named swatches, three legacy upgrades, Done; committed color is marked.")
	ck(root.gui_get_focus_owner()==lot._yard_buttons.paint_default,"Current color receives focus.")
	pad(JOY_BUTTON_DPAD_RIGHT)
	ck(root.gui_get_focus_owner()==lot._yard_buttons.paint_sage,"Controller can navigate between swatches.")
	pad(JOY_BUTTON_A)
	ck(account.last_paint=="sage" and lot._paint_pending and lot._yard_buttons.paint_default.text.ends_with("✓"),"Request leaves old current mark until save succeeds.")
	account.complete(false)
	ck(lot._yard_message=="Could not save this color." and lot._yard_buttons.paint_default.text.ends_with("✓"),"Rejected paint remains unchanged.")
	await process_frame
	await process_frame
	click(lot._yard_buttons.paint_sage)
	ck(lot._paint_pending and account.last_paint=="sage","Point/click on swatch can retry.")
	account.complete(true)
	ck(lot._yard_buttons.paint_sage.text.ends_with("✓") and lot._yard_message=="Paint saved.","Confirmed new paint has the mark and success state.")
	await process_frame
	lot._yard_buttons.paint_sky.pressed.emit()
	account.pending = false
	lot.tick(.1)
	ck(lot._yard_buttons.paint_sage.text.ends_with("✓") and not lot._paint_pending and "try again" in lot._yard_message,"Timeout permits safe retry without claiming success.")
	lot._yard_buttons.fence.pressed.emit()
	ck(account.last_yard=="fence","Existing fence purchase remains accessible.")
	pad(JOY_BUTTON_B)
	ck(not host.modal,"Controller can close and restore normal walking.")
	player.position = Vector3(12,0,0)
	ck(lot.interaction_prompt().is_empty() and not lot.interact(),"Neighbor's lot cannot be painted.")
	if failures==0: print("PASS House paint: owner gate and parcel priority, old server, touch-sized palette, controller nav, pointer retry, saved/failed/timeout statuses, yard purchase, and neighbor denied.")
	quit(1 if failures else 0)
