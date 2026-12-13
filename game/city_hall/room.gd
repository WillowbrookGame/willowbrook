extends "res://game/interiors/room.gd"

const ROUTE := preload("res://game/network/browser/city_hall_route.json")
const HALL_ART := preload("res://game/city_hall/room_art.gd")
const PARK := preload("res://game/park/mow_rules.json")
const CHANGER := "res://game/city_hall/character_changer.gd"


func _room_title(key: String) -> String:
	return "City Hall" if key=="city_hall" else super._room_title(key)


func _new_room_art() -> ART:
	return HALL_ART.new()


func spawn_position() -> Vector3:
	return Vector3(0,.04,5.5)


func bounds() -> Vector2:
	return Vector2(6.5,6.45)


func _near_exit() -> bool:
	return absf(player.position.x)<=1.35 and player.position.z>=5.9


func _near_mayor() -> bool:
	if not is_instance_valid(player) or not player.is_on_floor(): return false
	var point := player.position
	var counter := Vector2(ROUTE.data.counter[0],ROUTE.data.counter[1])
	return absf(point.y)<1.25 and point.z>=float(ROUTE.data.counterFront) and Vector2(point.x,point.z).distance_to(counter)<=float(ROUTE.data.counterRadius)


func _clerk_prompt() -> String:
	return "Talk to the Mayor" if _near_mayor() else ""


func _near_clerk() -> bool:
	return _near_mayor()


func _interact_room_specific(prompt: String) -> bool:
	if prompt != "Talk to the Mayor" or not _near_mayor(): return false
	_mayor_menu()
	return true


func _mayor_menu(reset := true) -> void:
	var account := _account()
	var service := _service()
	var hired: bool = _memberships(_snapshot()).has("park")
	var guide := "The mower starts and returns at the bay on the south side of the Village Green."
	_open_panel("mayor","Welcome to City Hall","I'm the Mayor. How can I help?",reset)
	_label(guide if hired else "Looking for a park job? Apply here to help mow the Village Green.")
	if not hired:
		_button("Apply for park mowing",func():
			if not _near_mayor(): return
			if account != null:
				_pending_hire = "park"
				_hire_timeout = Time.get_ticks_msec()+5000
				account.job_action("hire","park")
			elif service != null:
				_show_result(service.hire("park","city_hall",player.position))
				_mayor_menu(false))
	else:
		var rates: Dictionary = account.class_state() if account!=null else _snapshot().get("classes",{})
		var tier := clampi(int(rates.get("park",{}).get("tier",0)),0,3)
		_label("Your mowing pay: %d Stars per shift." % int(PARK.data.rewards[tier]))
	if account!=null:
		_button("Treasure hunt",func():
			if not _near_mayor(): return
			close_modal()
			account.open_mayor_hunt())
	if ResourceLoader.exists(CHANGER):
		_button("Change character",func():
			if not _near_mayor(): return
			var chooser = load(CHANGER)
			chooser.open(self))
	_room_scroll.custom_minimum_size.x = minf(496,get_viewport().get_visible_rect().size.x-52)


func _refresh_hire_menu() -> void:
	if is_modal_open() and active_panel=="mayor": _mayor_menu(false)
