extends "res://game/interiors/room.gd"

const ROUTE := preload("res://game/network/browser/city_hall_route.json")
const HALL_ART := preload("res://game/city_hall/room_art.gd")
const PARK := preload("res://game/park/mow_rules.json")
const CHANGER := "res://game/city_hall/character_changer.gd"
var _tuition_until := 0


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
	_label(guide if hired else "Looking for a park job? Complete the starter checklist, then apply here.")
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
		_button("Park mowing classes",_park_classes)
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


func _park_classes(reset := true) -> void:
	var account := _account()
	var p := _snapshot()
	_open_panel("mayor_classes","Park mowing classes","Build your mowing skills and earn more Stars per shift.",reset)
	_button("Back to the Mayor",_mayor_menu)
	if account!=null and not account.classes_available():
		_label("Saved-Star classes are unavailable right now.")
		return
	if account!=null:
		var pending: Dictionary = account.pending_class_payment()
		if not pending.is_empty():
			if pending.course!="park":
				_label("Resolve your other tuition payment at the Library first.")
			elif _tuition_until > Time.get_ticks_msec():
				_label("Saving your tuition payment.")
			else:
				_button("Retry the same payment",_pay_park.bind(int(pending.amount)))
			return
	var classes: Dictionary = account.class_state() if account!=null else p.get("classes",{})
	var state: Dictionary = classes.get("park",{})
	var tier := clampi(int(state.get("tier",0)),0,3)
	var paid := int(state.get("paid",0))
	var stars: int = account.saved_stars() if account!=null else p.get("stars",0)
	_label("Mowing pay: %d Stars per shift" % int(PARK.data.rewards[tier]))
	if tier>=3:
		_label("You completed all three tiers.")
		return
	var remain := maxi(1,[50,120,200][tier]-paid)
	_label("Tier %d • %d Stars left • You have %d Stars" % [tier+1,remain,stars])
	_button("Pay 1 Star",_pay_park.bind(1)).disabled = stars<1
	_button("Pay remaining %d Stars" % remain,_pay_park.bind(remain)).disabled = stars<remain
	var partial := _spinner("Partial tuition",1,mini(remain,maxi(1,stars)),mini(10,mini(remain,maxi(1,stars))))
	_button("Make partial payment",func(): _pay_park(int(partial.value))).disabled = stars<1


func _pay_park(amount: int) -> void:
	if not _near_mayor(): return
	var account := _account()
	if account!=null:
		if _tuition_until>Time.get_ticks_msec(): return
		if account.class_command("park",amount):
			_tuition_until=Time.get_ticks_msec()+8000
			_park_classes(false)
		else: feedback("Could not send payment. Check your connection and try again.")
	elif _service()!=null:
		_show_result(_service().take_class("park",amount))
		_park_classes(false)


func setup(room_id: String, room_host: Node3D, body_player: CharacterBody3D, room_hud: CanvasLayer) -> void:
	super.setup(room_id,room_host,body_player,room_hud)
	var account := _account()
	if account!=null:
		account.class_result.connect(_hall_class_result)


func _hall_class_result(_ok: bool, text: String) -> void:
	_tuition_until = 0
	if is_modal_open() and active_panel=="mayor_classes":
		feedback(text)
		_park_classes(false)


func _refresh_hire_menu() -> void:
	if is_modal_open() and active_panel=="mayor": _mayor_menu(false)


func _process(delta: float) -> void:
	if _tuition_until>0 and _tuition_until<=Time.get_ticks_msec():
		_tuition_until=0
		if is_modal_open() and active_panel=="mayor_classes": _park_classes(false)
	super._process(delta)
