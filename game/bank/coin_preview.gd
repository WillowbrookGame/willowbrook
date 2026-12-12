extends Node3D
## Pay once for a completed sort and exact change, locally or on a supporting server.
const COUNTER := preload("res://game/bank/coin_art/counter.glb")
const RECEIPT := preload("res://game/bank/coin_art/transaction-slip.glb")
const AVATARS := preload("res://game/avatars/catalog.gd")
const TRAY := preload("res://game/bank/coin_art/teller-tray.glb")
const CASH := [
	preload("res://game/bank/coin_art/coin-1.glb"),preload("res://game/bank/coin_art/coin-5.glb"),
	preload("res://game/bank/coin_art/coin-10.glb"),preload("res://game/bank/coin_art/coin-25.glb"),
	preload("res://game/bank/coin_art/bill-1.glb"),preload("res://game/bank/coin_art/bill-5.glb")
]
const RULES := preload("res://game/bank/coin_rounds.json")
const WORDS := ["Penny","Nickel","Dime","Quarter","$1 bill","$5 bill"]
const APPROACH := Vector3(-3,.03,4.40)
const TABLE_Y := .65
const SERVE := Vector3(.36,TABLE_Y+.01,.035)
enum Phase {SORT, CHANGE, DONE}

var values: Array = RULES.data.values.map(func(value): return int(value))
var patterns: Array = RULES.data.patterns
var receipts: Array = RULES.data.receipts
var account: Node
var _request := ""
var _awaiting_save := false
var _submitted := false
var _reply_deadline := 0
var _sorted_trays: Array[int] = [-1,-1,-1,-1,-1,-1]
var room: Node3D
var host: Node3D
var player: CharacterBody3D
var camera: Camera3D
var layer: CanvasLayer
var hud_top: MarginContainer
var avatar: Node3D
var avatar_was_visible := false
var heading: Label
var instruction: Label
var message: Label
var controls: Label
var reset_button: Button
var next_button: Button
var back_button: Button
var focused := false
var phase := Phase.SORT
var round := 0
var sorted := 0
var held := -1
var order: Array = []
var change_total := 0
var change_denominations: Array[int] = []
var sort_bins: Array[Node3D] = []
var sort_coins: Array[Node3D] = []
var change_bins: Array[Node3D] = []
var change_cash: Array[Node3D] = []
var saved_coins: Array[Node3D] = []
var sort_group: Node3D
var change_group: Node3D
var payout_tray: Node3D
var customer: Node3D
var customer_rig: Skeleton3D
var customer_animator: AnimationPlayer
var customer_arm := -1
var tender_items: Array[Node3D] = []
var _handoff_clock := 0.0
var controller := false
var cursor := 0
var ring: MeshInstance3D
var achieved := 0
var pointer_id := -1

func setup(owner_room: Node3D, session: Node = null) -> void:
	account = session
	if account != null: account.bank_coins_reply.connect(_account_reply)
	room = owner_room
	host = owner_room.host
	player = owner_room.player
	_board()
	_build_customer()
	sort_group = Node3D.new()
	add_child(sort_group)
	change_group = Node3D.new()
	add_child(change_group)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 50.0
	camera.near = .05
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	add_child(camera)
	for i in 4:
		var tray := _tray(sort_group,Vector3(-.3725+i*.248,TABLE_Y,-.175),_money(values[i]))
		sort_bins.append(tray)
	for i in 6:
		var spot := Vector3(-.41+(i%3)*.202,TABLE_Y,-.173+int(i/3.0)*.254)
		var tray := _tray(change_group,spot,_money(values[i]))
		tray.scale.x = .83
		change_bins.append(tray)
		_cash(i,change_group,spot+Vector3(0,.027,.011))
	payout_tray = _tray(change_group,SERVE,"Give back")
	payout_tray.scale = Vector3(1.30,1.0,2.16)
	var slip := RECEIPT.instantiate() as Node3D
	change_group.add_child(slip)
	slip.position = Vector3(.36,TABLE_Y+.012,-.287)
	slip.rotation.y = -.13
	ring = MeshInstance3D.new()
	var outline := TorusMesh.new()
	outline.inner_radius = .055
	outline.outer_radius = .062
	ring.mesh = outline
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("#ffe9a8")
	ring.material_override = glow
	add_child(ring)
	ring.hide()
	_make_hud()
	get_viewport().size_changed.connect(_fit_camera)
	_fit_camera()
	_reset()

func _fit_camera() -> void:
	var screen := get_viewport().get_visible_rect().size
	var aspect := screen.x/maxf(1.0,screen.y)
	var dolly := clampf((1.0-aspect)*.97,0.0,.44)
	camera.position = Vector3(-.17,1.61+dolly*.43,1.25+dolly)
	camera.look_at(to_global(Vector3(.015,.950,-.07)))
	var density := clampf(1.3/maxf(.55,aspect),1.0,1.86)
	if heading != null:
		heading.add_theme_font_size_override("font_size",roundi(28*density))
		instruction.add_theme_font_size_override("font_size",roundi(19*density))
		message.add_theme_font_size_override("font_size",roundi(16*density))
		controls.add_theme_font_size_override("font_size",roundi(15*density))
		for b in [back_button,reset_button,next_button]:
			b.add_theme_font_size_override("font_size",roundi(16*density))
			b.custom_minimum_size=Vector2(112,44)*density
		hud_top.offset_top = 12 if aspect>1.0 else 56

func _board() -> void:
	var counter := COUNTER.instantiate() as Node3D
	counter.name = "WalnutCounter"
	add_child(counter)

func _build_customer() -> void:
	customer = AVATARS.instantiate_neighbor("saver","female-c")
	customer.name = "ChangeCustomer"
	customer.position = Vector3(.21,0,-.88)
	customer.scale = Vector3.ONE * 1.80
	add_child(customer)
	customer_animator = AVATARS.animator(customer)
	customer_animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	customer_animator.play("idle")
	var rigs := customer.find_children("*","Skeleton3D",true,false)
	customer_rig = rigs.front() as Skeleton3D if not rigs.is_empty() else null
	customer_arm = customer_rig.find_bone("arm-right") if customer_rig != null else -1
	var lights := OmniLight3D.new()
	lights.position = Vector3(.2,1.9,.77)
	lights.omni_range = 3.3
	lights.light_energy = .40
	lights.light_color = Color("#fff1d7")
	add_child(lights)

func _tender_change() -> void:
	for old in tender_items: old.queue_free()
	tender_items.clear()
	var paid: int = receipts[round%receipts.size()][1]
	var count := 2 if paid==1000 else 1
	for i in count:
		var item := _cash(3 if paid==25 else 5,change_group,Vector3(.15+.06*i,.96,-.44))
		var tween := create_tween()
		tween.tween_property(item,"position",Vector3(.27+.075*i,TABLE_Y+.017,-.284-.009*i),.40).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tender_items.append(item)

func _handoff() -> void:
	_handoff_clock = .82
	var drift := Vector3(-.18,0,-.30)
	var slide := create_tween().set_parallel(true)
	slide.tween_property(payout_tray,"position",SERVE+drift,.50).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	for item in change_cash:
		# Cash may still be gliding in from its denomination when confirmed.
		if item.has_meta("arrival"):
			(item.get_meta("arrival") as Tween).kill()
		slide.tween_property(item,"position",item.position+drift,.50).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	slide.chain().tween_callback(func():
		for item in change_cash: item.hide()
		for item in tender_items: item.hide()
	)

func _tag(words: String, size_: float) -> Label3D:
	var label := Label3D.new()
	label.text = words
	label.font_size = 48
	label.pixel_size = size_
	label.modulate = Color("#fff1bc")
	label.outline_modulate = Color("#352b1e")
	label.outline_size = 7
	label.rotation.x = -PI/3
	return label

func _tray(parent: Node3D, point: Vector3, text: String) -> Node3D:
	var tray: Node3D = TRAY.instantiate()
	parent.add_child(tray)
	tray.position = point
	var label := _tag(text,.00066 if text=="Give back" else .00072)
	tray.add_child(label)
	label.position = Vector3(0,.078,-.081)
	return tray

func _cash(index: int, parent: Node3D, point: Vector3) -> Node3D:
	var item: Node3D = CASH[index].instantiate()
	parent.add_child(item)
	item.position = point
	return item

func _money(amount: int) -> String:
	if amount < 100: return "%d¢" % amount
	return "$%d.%02d" % [int(amount/100.0),amount%100]

func _make_hud() -> void:
	layer = CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	hud_top = MarginContainer.new()
	var top := hud_top
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left=12
	top.offset_right=-12
	top.offset_top=12
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(col)
	heading = _label(col,28,"#fff0c8")
	instruction = _label(col,19,"#ffffff")
	message = _label(col,16,"#fff0ac")
	var bottom := VBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_bottom = -12
	controls = _label(bottom,15,"#ffffff")
	controls.text = "Tap or click • Controller: directions + A"
	var options := HBoxContainer.new()
	options.alignment = BoxContainer.ALIGNMENT_CENTER
	options.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(options)
	back_button = _button(options,"Step back",close)
	reset_button = _button(options,"Undo last",_undo_change)
	next_button = _button(options,"Next round",_next)
	layer.hide()

func _label(parent: Control,n: int,color: String) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",n)
	label.add_theme_color_override("font_color",Color(color))
	label.add_theme_color_override("font_outline_color",Color("#29221a"))
	label.add_theme_constant_override("outline_size",7)
	parent.add_child(label)
	return label

func _button(parent: Control, words: String, handler: Callable) -> Button:
	var b := Button.new()
	b.text = words
	b.custom_minimum_size = Vector2(108,43)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(handler)
	parent.add_child(b)
	return b

func _process(delta: float) -> void:
	if _awaiting_save and Time.get_ticks_msec()>=_reply_deadline:
		_awaiting_save = false
		_refresh("No confirmation yet. Give back the same change to retry.")
	# The walking camera updates avatar visibility on each physics frame.
	if focused and is_instance_valid(avatar): avatar.hide()
	if is_instance_valid(customer_animator): customer_animator.advance(delta)
	if _handoff_clock <= 0.0: return
	_handoff_clock = maxf(0.0,_handoff_clock-delta)
	var t := .82-_handoff_clock
	customer.position.y = -.035*sin(t/.82*PI)
	if customer_arm < 0: return
	var parent := customer_rig.get_bone_global_pose(customer_rig.get_bone_parent(customer_arm))
	var aim := (customer_rig.global_transform*parent).affine_inverse()*payout_tray.to_global(Vector3(0,.07,-.07))-customer_rig.get_bone_pose_position(customer_arm)
	if aim.length_squared()>.0001:
		var weight := smoothstep(.14,.46,t)*(1.0-smoothstep(.56,.82,t))
		var a := customer_rig.get_bone_pose_rotation(customer_arm)
		customer_rig.set_bone_pose_rotation(customer_arm,a.slerp(Quaternion(Vector3.LEFT,aim.normalized()),weight))

func near() -> bool:
	return room._memberships().has("bank") and player.position.distance_to(APPROACH) < 1.39 and player.position.z > 3.72

func open() -> void:
	if focused or not near(): return
	focused = true
	host._release_look()
	host.set_zone_modal(true)
	host.get_node("WorldHUD").hide()
	avatar = host.get("arena_avatar") as Node3D
	if is_instance_valid(avatar):
		avatar_was_visible=avatar.visible
		avatar.hide()
	camera.make_current()
	layer.show()
	_refresh()

func close() -> void:
	if not focused: return
	focused = false
	controller = false
	pointer_id = -1
	ring.hide()
	layer.hide()
	host.get_node("WorldHUD").show()
	if is_instance_valid(avatar): avatar.visible=avatar_was_visible
	host.camera.make_current()
	host.set_zone_modal(false)

func _reset() -> void:
	_request = Crypto.new().generate_random_bytes(12).hex_encode() if account != null else ""
	_awaiting_save = false
	_submitted = false
	_sorted_trays.fill(-1)
	for model in sort_coins+saved_coins:
		if is_instance_valid(model): model.queue_free()
	sort_coins.clear()
	saved_coins.clear()
	_clear_change()
	for item in tender_items: item.queue_free()
	tender_items.clear()
	payout_tray.position = SERVE
	order = patterns[round%patterns.size()].map(func(value): return int(value))
	for i in order.size():
		var point := Vector3(-.230+(i%3)*.225,TABLE_Y+.012,.060+int(i/3.0)*.133)
		sort_coins.append(_cash(order[i],sort_group,point))
	sorted = 0
	held = -1
	cursor = 0
	phase = Phase.SORT
	sort_group.show()
	change_group.hide()
	_refresh()

func _need() -> int:
	var receipt: Array = receipts[round%receipts.size()]
	return int(receipt[1])-int(receipt[0])

func _refresh(words := "") -> void:
	if heading == null: return
	message.text = words
	reset_button.visible = phase==Phase.CHANGE and not _submitted
	next_button.visible = phase==Phase.DONE
	match phase:
		Phase.SORT:
			heading.text = "Sort the coins  •  %d / 6" % sorted
			instruction.text = "Select a coin, then its matching tray." if held<0 else "Find the tray for the %s (%s)." % [WORDS[order[held]].to_lower(),_money(values[order[held]])]
		Phase.CHANGE:
			var receipt: Array = receipts[round%receipts.size()]
			heading.text = "Make change  •  Play cash"
			instruction.text = "Price: %s  •  Paid: %s\nIn tray: %s" % [_money(receipt[0]),_money(receipt[1]),_money(change_total)]
			if words.is_empty(): message.text = "Choose coins or bills, then tap Give back."
		Phase.DONE:
			heading.text = "Great work!"
			instruction.text = "Change returned. +%d Stars saved." % achieved
	ring.visible = focused and controller and phase!=Phase.DONE
	if ring.visible:
		var targets := _choices()
		if not targets.is_empty():
			cursor = posmod(cursor,targets.size())
			ring.global_position = targets[cursor].global_position+Vector3.UP*.060

func _select_coin(index: int) -> void:
	if not is_instance_valid(sort_coins[index]): return
	if held>=0:
		sort_coins[held].position.y = TABLE_Y+.012
		if held==index:
			held=-1
			_refresh()
			return
	held=index
	sort_coins[held].position.y = TABLE_Y+.044
	cursor=0
	_refresh()

func _sort(index: int) -> void:
	if held<0:
		_refresh("Pick a coin first.")
		return
	if order[held]!=index:
		_refresh("Not that tray. Match the number stamped on your coin.")
		return
	_sorted_trays[held] = index
	var coin := sort_coins[held]
	sort_coins[held]=null
	saved_coins.append(coin)
	var landing := sort_bins[index].position+Vector3((sorted%3-1)*.044,.028,float(sorted%2)*.049-.019)
	var glide := create_tween()
	glide.tween_property(coin,"position",landing,.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	held=-1
	sorted+=1
	cursor=0
	if sorted==6:
		phase=Phase.CHANGE
		sort_group.hide()
		change_group.show()
		_tender_change()
		_refresh()
	else:
		_refresh("Matched!")

func _add_change(index: int) -> void:
	if _submitted: return
	var value: int = values[index]
	change_denominations.append(index)
	change_total+=value
	var i := change_cash.size()
	var at := SERVE+Vector3(((i%3)-1)*.073,.03+int(i/9.0)*.009,(int(i/3.0)%3-1)*.073)
	var item := _cash(index,change_group,change_bins[index].position+Vector3.UP*.04)
	change_cash.append(item)
	var slide := create_tween()
	item.set_meta("arrival",slide)
	slide.tween_property(item,"position",at,.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_refresh()

func _undo_change() -> void:
	if phase!=Phase.CHANGE or _submitted or change_cash.is_empty(): return
	var last: int = change_denominations.pop_back()
	var moved: Node3D = change_cash.pop_back()
	moved.queue_free()
	change_total-=int(values[last])
	_refresh()

func _clear_change() -> void:
	for item in change_cash: item.queue_free()
	change_cash.clear()
	change_denominations.clear()
	change_total = 0
	_refresh()

func _give_back() -> void:
	if phase!=Phase.CHANGE or _awaiting_save: return
	if change_total!=_need():
		_refresh("That’s not enough. Try again." if change_total<_need() else "That’s too much. Try again.")
		return
	if account != null:
		var cash := [0,0,0,0,0,0]
		for denomination in change_denominations: cash[denomination] += 1
		_awaiting_save = true
		_reply_deadline = Time.get_ticks_msec()+4500
		if account.bank_coins_finish({"request":_request,"round":round%receipts.size(),"sort":_sorted_trays,"cash":cash}):
			_submitted = true
			_refresh("Saving your Stars…")
		else:
			_awaiting_save = false
			_refresh("Reconnect, then give back the same change.")
		return
	var next: Dictionary = host.profile.snapshot()
	var actual: int = mini(host.profile.work_reward("bank"),host.profile.MAX_STARS-int(next.stars))
	next.stars+=actual
	next.work_completed["bank"] = float(Time.get_unix_time_from_system())
	if not host.profile.commit(next):
		_refresh("Could not save. Give back the same change to retry.")
		return
	_finish_paid(actual)

func _account_reply(reply: Dictionary) -> void:
	if phase!=Phase.CHANGE or not _submitted or reply.get("request")!=_request or reply.get("operation")!="finish": return
	_awaiting_save = false
	if reply.get("ok")!=true:
		_submitted = false
		_refresh(str(reply.get("error","Could not confirm the payment.")))
		return
	_finish_paid(int(reply.get("earned",0)))

func _finish_paid(actual: int) -> void:
	achieved=actual
	phase=Phase.DONE
	_handoff()
	_refresh()

func _next() -> void:
	if phase!=Phase.DONE or _handoff_clock>0.0: return
	round+=1
	_reset()

func _screen(model: Node3D) -> Vector2:
	return camera.unproject_position(model.global_position)

func _choices() -> Array[Node3D]:
	var result: Array[Node3D] = []
	if phase==Phase.SORT:
		if held >= 0: result.assign(sort_bins)
		else:
			for obj in sort_coins:
				if is_instance_valid(obj): result.append(obj)
	elif phase==Phase.CHANGE:
		result.assign(change_bins)
		result.append(payout_tray)
	return result

func _press(at: Vector2) -> void:
	var ray := Plane(Vector3.UP,to_global(Vector3(0,TABLE_Y+.026,0)).y)
	var intersection: Variant = ray.intersects_ray(camera.project_ray_origin(at),camera.project_ray_normal(at))
	if intersection==null: return
	var point := to_local(intersection)
	if phase==Phase.SORT:
		var coin := _pick(point,sort_coins,.082)
		if coin>=0:
			_select_coin(coin)
			return
		var tray := _pick(point,sort_bins,.115)
		if tray>=0: _sort(tray)
	elif phase==Phase.CHANGE:
		if absf(point.x-SERVE.x)<.153 and absf(point.z-SERVE.z)<.176:
			_give_back()
			return
		var tray := _pick(point,change_bins,.104)
		if tray>=0: _add_change(tray)

func _pick(point: Vector3,list: Array[Node3D],radius: float) -> int:
	var best: float = radius
	var found := -1
	for i in list.size():
		if not is_instance_valid(list[i]): continue
		var anchor := to_local(list[i].global_position)
		var d := Vector2(point.x-anchor.x,point.z-anchor.z).length()
		if d<best:
			best=d
			found=i
	return found

func _on_hud(at: Vector2) -> bool:
	for button in [back_button,reset_button,next_button]:
		if button.visible and button.get_global_rect().has_point(at): return true
	return false

func handle(event: InputEvent) -> bool:
	if not focused: return false
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE: close()
			KEY_LEFT,KEY_UP: _controller_move(-1)
			KEY_RIGHT,KEY_DOWN: _controller_move(1)
			KEY_ENTER,KEY_SPACE: _controller_press()
			KEY_BACKSPACE: if phase==Phase.CHANGE: _undo_change()
		return true
	if event is InputEventJoypadButton:
		if not event.pressed: return true
		match event.button_index:
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP: _controller_move(-1)
			JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN: _controller_move(1)
			JOY_BUTTON_A: _controller_press()
			JOY_BUTTON_B: close()
			JOY_BUTTON_X: if phase==Phase.SORT and held>=0: _select_coin(held)
			JOY_BUTTON_LEFT_SHOULDER: if phase==Phase.CHANGE: _undo_change()
		return true
	if event is InputEventJoypadMotion:
		if (event.axis==JOY_AXIS_LEFT_X or event.axis==JOY_AXIS_LEFT_Y):
			if absf(event.axis_value)>.68 and not _stick_latch:
				_stick_latch=true
				_controller_move(-1 if event.axis_value<0 else 1)
			elif absf(event.axis_value)<.26: _stick_latch=false
		return true
	if event is InputEventScreenTouch:
		if _on_hud(event.position): return false
		if event.pressed and pointer_id<0:
			pointer_id=event.index
			controller=false
			ring.hide()
			_press(event.position)
		elif not event.pressed and pointer_id==event.index: pointer_id=-1
		return true
	if event is InputEventScreenDrag: return true
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if _on_hud(event.position): return false
		if event.device==-1: return true # Touch already handled above.
		if event.pressed:
			controller=false
			ring.hide()
			_press(event.position)
		return true
	return false

var _stick_latch := false

func _controller_move(by: int) -> void:
	var choices := _choices()
	if choices.is_empty(): return
	if controller: cursor=posmod(cursor+by,choices.size())
	controller=true
	_refresh()

func _controller_press() -> void:
	if phase==Phase.DONE:
		_next()
		return
	var choices := _choices()
	if choices.is_empty(): return
	controller=true
	cursor=posmod(cursor,choices.size())
	var choice := choices[cursor]
	if phase==Phase.SORT:
		if held>=0: _sort(sort_bins.find(choice))
		else: _select_coin(sort_coins.find(choice))
	elif choice==payout_tray: _give_back()
	else: _add_change(change_bins.find(choice))
