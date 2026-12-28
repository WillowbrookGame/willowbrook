extends "res://game/interiors/room.gd"

const STORE_LAYOUT := preload("res://game/store/room_layout.tscn")
const BAG := preload("res://game/inventory/backpack.gd")
const WING := preload("res://game/skyhill/art/hang-glider.glb")
const PACK := preload("res://game/jetpack/art/pilot-jetpack.glb")
const CLERK_PROMPT := "Talk to the shopkeeper"
const PAPER_CATALOG := preload("res://game/network/browser/wallpaper_catalog.json")
const SWATCH := preload("res://game/home/workshop_swatch.gd")
const PAPER_STARTER := {"kit":false,"owned":["linen"],"walls":["linen","linen","linen"]}
var _paper_note: Label

func _room_title(key: String) -> String:
	return "Town Store" if key == "store" else ""

func _new_room_art() -> ART:
	var layout := STORE_LAYOUT.instantiate() as ART
	var display := Node3D.new()
	display.name = "FlightGearDisplay"
	layout.add_child(display)
	for i in BAG.GEAR.size():
		var item: Node3D = (WING if i == 0 else PACK).instantiate()
		display.add_child(item)
		item.position = Vector3(-2.6 if i == 0 else 2.6,2.55,-5.95)
		item.scale = Vector3.ONE * (.32 if i == 0 else .95)
		# The pack rides on the pilot's back; show its badge and jets to shoppers.
		if BAG.GEAR[i] == "jetpack": item.rotation.y = PI
		var tag := Label3D.new()
		display.add_child(tag)
		tag.position = item.position + Vector3(0,-.31,.16)
		tag.text = BAG.CATALOG[BAG.GEAR[i]].name
		tag.pixel_size = .005
		tag.outline_size = 10
	return layout

func _publishes_sitting() -> bool:
	return true

func _uses_furniture_account() -> bool:
	return true

func _desk() -> Vector3:
	return Vector3(0,0,-1.8)

func interaction_prompt() -> String:
	var label := super.interaction_prompt()
	if label != "Collect a parcel": return label
	var presentation := host.get_node_or_null("DeliveryPresentation")
	if presentation == null: return label
	return "Pick up the parcel" if presentation.stage() == "pickup" else "Start a delivery"


func _clerk_prompt() -> String:
	return CLERK_PROMPT

func _interact_room_specific(prompt: String) -> bool:
	if prompt != CLERK_PROMPT: return false
	_store_menu()
	return true

func _refresh_hire_menu() -> void:
	if active_panel == "store": _store_menu(false)
	else: super._refresh_hire_menu()

func _on_furniture_result(ok: bool, message: String) -> void:
	if is_modal_open() and active_panel == "paperStore":
		if ok: _wallpaper_menu()
		_paper_note.text = message
		return
	if ok and is_modal_open() and active_panel == "store":
		_store_menu(false)
	feedback(message)

func _near_clerk() -> bool:
	var actor := art.conversation_actor
	if not is_instance_valid(actor):
		return false
	var at := player.global_position
	var npc_at := actor.global_position
	# Remain on the public side of the desk. Eye-level sight crosses low counters,
	# but not partitions, cabinets, or walls.
	if at.z <= npc_at.z + .45:
		return false
	# The checkout counter has a solid body. At its normal checkout
	# queue, terminate LOS on the customer-side counter, not inside the till.
	if absf(at.x) <= 1.9 and player.position.z >= -2.35 and player.position.z <= -.3:
		return PROX.visible_from(self,at,npc_at,4.75,to_global(Vector3(0,0,-2.35)),[player.get_rid()])
	return PROX.visible_from(self,at,npc_at,4.75,npc_at,[player.get_rid()])

func controller_back() -> void:
	if active_panel == "gear": _store_menu()
	else: super.controller_back()

func _flight_gear_menu(reset := true) -> void:
	var bag := BAG.new(BAG.for_world(get_tree(),_service()))
	var account := _account()
	if account != null and account.has_signal("flight_gear_result") and not account.flight_gear_result.is_connected(_flight_gear_result):
		account.flight_gear_result.connect(_flight_gear_result)
	_open_panel("gear","General Store: Flight Gear","Buy personal flying gear with stars. Equip it from your backpack.",reset)
	_label("Stars: %d" % (account.saved_stars() if account != null else int(_snapshot().get("stars",0))))
	for id: String in BAG.GEAR:
		var spec: Dictionary = BAG.CATALOG[id]
		var reason := bag.purchase_issue(get_tree(),id)
		var button := _button("%s: %d stars" % [spec.name,spec.price],_buy_gear.bind(id))
		button.disabled = not reason.is_empty()
		if not reason.is_empty(): _label(reason)
	_button("Back to General Store",func(): _store_menu())

func _buy_gear(id: String) -> void:
	if not is_modal_open() or active_panel != "gear" or not _near_clerk(): return
	var bag := BAG.new(BAG.for_world(get_tree(),_service()))
	if OS.has_feature("web"):
		var account := _account()
		var issue := bag.purchase_issue(get_tree(),id)
		if not issue.is_empty():
			feedback(issue)
		elif account != null and account.buy_flight_gear(id,BAG.licensed(get_tree(),"hang_glider"),BAG.licensed(get_tree(),"jetpack")):
			feedback("Saving your gear purchase...")
		else:
			feedback("Could not reach the store. Try again.")
		return
	var reason := bag.purchase(get_tree(),id)
	_flight_gear_menu(false)
	feedback(("%s added to your backpack." % BAG.CATALOG[id].name) if reason.is_empty() else reason)

func _flight_gear_result(_ok: bool, message: String) -> void:
	if is_modal_open() and active_panel == "gear":
		_flight_gear_menu(false)
		feedback(message)

func _store_menu(reset := true) -> void:
	var p := _snapshot()
	_open_panel("store","General Store","Try on clothes, shop for wallpaper, or order furniture for delivery.",reset)
	_button("Shop Flight Gear",func(): _flight_gear_menu())
	_button("Clothes",func(): preload("res://game/wearables/wardrobe.gd").open(self))
	_button("Wallpaper",_wallpaper_menu)
	_hire_button("delivery")
	if p.get("home",{}).is_empty():
		_label("For furniture, get a home at Willow Bank first.")
		return
	var account := _account()
	_label("Saved stars: %d" % account.saved_stars() if account != null and account.furniture_available() else "You have %d stars." % int(p.get("stars",0)))
	var selector := OptionButton.new()
	selector.fit_to_longest_item = false
	fields.add_child(selector)
	var kinds: Array[String] = []
	for kind: String in DATA.data.furnitureCatalog:
		var spec: Dictionary = DATA.data.furnitureCatalog[kind]
		if spec.get("rewardOnly",false): continue
		kinds.append(kind)
		selector.add_item("%s · %d stars each" % [spec.name,int(spec.price)])
	var amount := _spinner("Copies",1,10,1)
	var total := _label("")
	var update := func(_value: float): total.text = "Total: %d stars" % (int(DATA.data.furnitureCatalog[kinds[selector.selected]].price)*int(amount.value))
	selector.item_selected.connect(update)
	amount.value_changed.connect(update)
	update.call(0.0)
	_button("Order furniture",func(): _place_order(kinds[selector.selected],int(amount.value)))
	if account != null and account.furniture_available():
		var resale := OptionButton.new()
		resale.fit_to_longest_item = false
		var sell_rows: Array[Dictionary] = []
		for item: Dictionary in p.get("furniture",[]):
			var spec: Dictionary = DATA.data.furnitureCatalog.get(item.get("kind",""),{})
			if item.has("x") or spec.is_empty() or spec.get("rewardOnly",false): continue
			sell_rows.append(item)
			resale.add_item("%s: %d stars each" % [spec.name,int(spec.price)/2])
		if sell_rows.is_empty():
			resale.free()
			_label("No packed furniture to resell. Trophies cannot be sold.")
		else:
			_label("Resell packed furniture")
			fields.add_child(resale)
			var copies := _spinner("Copies to sell",1,mini(10,int(sell_rows[0].quantity)),1)
			resale.item_selected.connect(func(index: int):
				copies.max_value = mini(10,int(sell_rows[index].quantity))
				copies.value = 1
			)
			_button("Sell selected furniture",func(): _send_furniture("sell",{"kind":str(sell_rows[resale.selected].kind),"quantity":int(copies.value)}))

func _layout_room_panel() -> void:
	super._layout_room_panel()
	if active_panel=="paperStore":
		var view := get_viewport().get_visible_rect().size
		_room_scroll.custom_minimum_size = Vector2(minf(420.,view.x-56.),minf(324.,maxf(210.,view.y-250.)))


func _wallpaper_menu() -> void:
	if not _near_clerk(): return
	_open_panel("paperStore","General Store · Wallpaper","Buy a design once. Use it on the walls of any room you own.")
	var account := _account()
	var p: Dictionary = host.profile_snapshot()
	var state: Dictionary = account.room_workshop() if account!=null else p.get("roomWorkshop",PAPER_STARTER)
	var ready: bool = account!=null and not state.is_empty() if OS.has_feature("web") else true
	var stars := int(account.saved_stars()) if account!=null else int(p.get("stars",0))
	var owned: Array = state.get("owned",["linen"])
	body.text += "\n%d Stars" % stars if ready else "\nReconnect to buy saved wallpaper."
	_paper_note = _edit_feedback
	_paper_note.text = "Apply owned designs from Wallpaper in your home editor."
	_paper_note.show()
	for key: String in PAPER_CATALOG.data:
		var design: Array = PAPER_CATALOG.data[key]
		var price := int(design[1])
		var row := HBoxContainer.new()
		row.name = "Wallpaper_"+key
		row.add_theme_constant_override("separation",10)
		fields.add_child(row)
		var sample := SWATCH.new()
		sample.kind = key
		sample.custom_minimum_size = Vector2(44,46)
		sample.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(sample)
		var caption := Label.new()
		caption.text = design[0]
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(caption)
		var unlocked := key=="linen" or key in owned
		var buy := Button.new()
		buy.name = "Buy"
		buy.text = "Included" if key=="linen" else "Owned" if unlocked else "Buy for %d Stars" % price
		buy.custom_minimum_size = Vector2(144,46)
		buy.disabled = not ready or unlocked or stars<price
		if ready and not unlocked and stars<price: buy.text = "%d Stars" % price
		buy.pressed.connect(_buy_paper.bind(key))
		row.add_child(buy)
	var back := Button.new()
	back.text = "Back to shopkeeper"
	back.custom_minimum_size.y = 44
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(_store_menu)
	_edit_commands.add_child(back)
	_edit_commands.show()


func _buy_paper(key: String) -> void:
	if active_panel!="paperStore" or not is_modal_open() or not _near_clerk() or not PAPER_CATALOG.data.has(key): return
	var account := _account()
	if account!=null:
		if account.furniture_waiting():
			_paper_note.text = "Waiting for your wallpaper purchase."
		elif account.furniture_command("paperBuy",{"paper":key}):
			_paper_note.text = "Saving your wallpaper. If there is no reply, try again."
		else:
			_paper_note.text = "Reconnect to buy saved wallpaper."
		return
	if OS.has_feature("web"): return
	var p: Dictionary = host.profile_snapshot()
	var state: Dictionary = p.get("roomWorkshop",PAPER_STARTER).duplicate(true)
	var price := int(PAPER_CATALOG.data[key][1])
	if key in state.owned or price<=0 or int(p.stars)<price: return
	p.stars -= price
	state.owned.append(key)
	p.roomWorkshop = state
	if _commit(p,"Wallpaper unlocked."):
		_wallpaper_menu()
		_paper_note.text = "Unlocked! Apply it to any room at home."
	else:
		_paper_note.text = "Could not save. Nothing changed."


func _place_order(kind: String, quantity: int) -> void:
	var p := _snapshot()
	var spec: Dictionary = DATA.data.furnitureCatalog.get(kind,{})
	if quantity<1 or quantity>10 or p.get("home",{}).is_empty() or spec.is_empty() or spec.get("rewardOnly",false): return
	var account := _account()
	if account != null:
		if not account.furniture_available():
			feedback("Reconnect to order saved furniture.")
			return
		_send_furniture("buy",{"kind":kind,"quantity":quantity})
		return
	var cost := quantity*int(spec.price)
	if cost>int(p.get("stars",0)):
		feedback("You need %d stars for this order." % cost)
		return
	p.stars -= cost
	var deliveries: Array = p.get("deliveries",[])
	deliveries.append({"kind":kind,"quantity":quantity})
	p.deliveries = deliveries
	if _commit(p,"Order placed. Collect it outside your front door."): _store_menu(false)
