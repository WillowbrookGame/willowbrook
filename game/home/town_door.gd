extends Node
## Each lot has a physical door. Only the selected lot can hold a grant or room.
var doors: Array[Node3D] = []
var signs := {}
var occupied := {}
var plot := 0
# Leave a margin before the server's 5 s owner / 5.5 s visitor windows.
const ENTRY_MS := 4500
var link
var town
var account
var door
var guest := false
var variant := ""
var pending := ""
var deadline := 0
var tank_ready := false


func setup(rooms, session) -> void:
	link = rooms
	town = link.town
	account = session
	doors.resize(town.TOWN_LAYOUT.HOME_DOORS.size())
	bind_facades()
	_select(0)
	account.door_reply.connect(_reply)
	account.town_plots_changed.connect(_plots)
	if account.town_plots_known(): _plots(account.town_home_exteriors())


# Upgrades replace a facade. A starter can be shown again after a sale,
# so keep its hinge, gate and collision recess with that specific shell.
func bind_facades() -> void:
	for index in town.TOWN_LAYOUT.HOME_DOORS.size():
		var shell: Node3D = town.get_node("TownLayout").home_facade(index)
		var frame = shell.get_node_or_null("WalkDoor")
		if not frame:
			frame = link.DOOR.new()
			frame.name = "WalkDoor"
			shell.add_child(frame)
			frame.position = town.TOWN_LAYOUT.HOME_DOORS[index]
			frame.setup_home(shell.get_child(0),true)
		if doors[index]==frame: continue
		if is_instance_valid(doors[index]) and doors[index].is_inside_tree():
			doors[index].unlatch(0.)
			doors[index].hinge.show()
		doors[index] = frame
		if index==plot:
			door = frame
			link.frames.home = frame
			if deadline or (link.id=="home" and link.inside): cancel("This home changed. Try again.")


func _select(index: int) -> void:
	# Release the previous request while its latch and address are still selected.
	if deadline: cancel()
	plot = index
	door = doors[index]
	link.frames.home = door


func select_nearest(at: Vector3) -> void:
	var best := plot
	var distance: float = door.global_position.distance_squared_to(at)
	for index in doors.size():
		if not is_instance_valid(doors[index]): continue
		var d := doors[index].global_position.distance_squared_to(at)
		if d < distance:
			best = index
			distance = d
	if best!=plot: _select(best)


func _plots(rows: Array) -> void:
	for index in 6: occupied.erase(index)
	for row: Dictionary in rows:
		occupied[int(row.plot)] = true
	for index in 6:
		if not occupied.has(index) and not signs.has(index):
			signs[index] = _sale_sign(index)
		if signs.has(index): signs[index].visible = not occupied.has(index)
	if deadline and not occupied.has(plot): cancel()


func bind_cedar(slot: int, lot: Node3D, model: Node3D) -> void:
	var index := 6+slot
	if doors.size()<=index: doors.resize(6+8*((slot>>3)+1))
	var frame = link.DOOR.new()
	lot.add_child(frame)
	frame.position = lot.get_node("Door").position
	frame.setup_home(model,true)
	doors[index] = frame
	if plot==index: _select(index)


func clear_cedar(first: int = 6) -> void:
	if doors.size()<=first: return
	# Earlier streets can now leave memory while later doors stay bound.
	var end := mini(first+8,doors.size())
	if plot>=first and plot<end: _select(0)
	for index in range(first,end):
		occupied.erase(index)
		signs.erase(index)
		doors[index] = null
	while doors.size()>6 and doors.back()==null: doors.pop_back()


func cedar_status(slot: int, lot: Node3D, claimed: bool) -> void:
	var index := 6+slot
	if claimed:
		occupied[index] = true
	else:
		occupied.erase(index)
		if not is_instance_valid(signs.get(index)):
			var sign := _sale_sign(slot%8,lot)
			signs[index] = sign
		if plot==index and deadline: cancel()
	if is_instance_valid(signs.get(index)): signs[index].visible = not claimed


func _sale_sign(index: int, lot: Node3D = null) -> Node3D:
	var sale := Node3D.new()
	if lot:
		lot.add_child(sale)
		sale.position = Vector3(-2.4,0,6.8)
	else:
		link.add_child(sale)
		sale.position = town.TOWN_LAYOUT.HOME_DOORS[index]+Vector3(-2.25,0,.90)
	sale.rotation.y = .16
	door._block(sale,Vector3(0,.77,0),Vector3(.11,1.54,.11),Color("ffebc6"))
	door._block(sale,Vector3(0,1.28,0),Vector3(1.76,.82,.14),Color("ffebc6"))
	door._block(sale,Vector3(0,1.40,.08),Vector3(1.65,.47,.03),Color("a03930"))
	for top in [true,false]:
		var words := Label3D.new()
		words.text = "FOR SALE" if top else "Lot %d  •  Ask at the Bank" % (index+1)
		words.font_size = 64 if top else 32
		words.pixel_size = .0046 if top else .004
		words.modulate = Color.WHITE if top else Color("183d36")
		words.outline_size = 0
		words.position = Vector3(0,1.41 if top else 1.03,.105)
		words.visibility_range_end = 28.
		sale.add_child(words)
	return sale


func prompt() -> String:
	if not pending.is_empty(): return "Checking front door…"
	if not occupied.has(plot): return "For sale · Ask at the Bank"
	return "Open front door"


func begin(index: int, visitor: bool) -> void:
	if index!=plot: return
	if link.id!="home" or link.opening or link.swing>0. or not pending.is_empty() or not occupied.has(plot): return
	guest = visitor
	town._home_entry_message = ""
	pending = Crypto.new().generate_random_bytes(16).hex_encode()
	deadline = Time.get_ticks_msec()+ENTRY_MS
	if not account.request_home_door(plot,guest,pending):
		cancel("Could not check the front door. Try again.")


func _reply(message: Dictionary) -> void:
	if pending.is_empty() or message.get("requestId")!=pending: return
	pending = ""
	door.handle(0.)
	if not message.ok:
		deadline = 0
		cancel(str(message.get("error","This home is closed.")))
		return
	var data: Dictionary = message if guest else account.saved_home()
	if not _at_door() or int(data.get("plot",-1))!=plot or expired():
		cancel("Stand at the door and try again.")
		return
	variant = str(data.variant)
	link.open("home")
	if not link.opening: cancel()


func _at_door() -> bool:
	var player = town.player
	var street := "town" if plot<6 else "neighborhood"
	var anchor: Vector3 = town.TOWN_LAYOUT.HOME_DOORS[plot] if plot<6 else door.get_parent().get_node("Door").global_position
	return link.id=="home" and not town.indoor and not town.changing and account.zone==street and account.home_visits_available() and player.is_on_floor() and player.global_position.distance_to(anchor)<=3.


func expired() -> bool:
	return deadline>0 and Time.get_ticks_msec()>=deadline


func _physics_process(_delta: float) -> void:
	if deadline:
		if expired(): cancel("Entry timed out. Tap Open to try again.")
		elif not _at_door(): cancel()
		elif not pending.is_empty(): door.handle(.11)
	elif link.id=="home" and link.inside and not account.home_visits_available():
		cancel("Connection lost. Please rejoin.")


func _leave() -> void:
	if not account.admitted: return
	if guest: account.home_visit_command("leave")
	else: account.pet_command("housing","leave")


func cancel(reason := "") -> void:
	if deadline: _leave()
	deadline = 0
	pending = ""
	if link.id=="home":
		if link.inside:
			if link.room.is_modal_open(): link.room.close_modal()
			link._cross(Vector3.ZERO)
			town.player.global_position = door.to_global(Vector3(0,.05,1.65))
			town.player.velocity = Vector3.ZERO
			town.player.reset_physics_interpolation()
			link.camera_across = false
			town.restore_walking_camera(door.global_rotation.y)
		link.close_home()
	variant = ""
	guest = false
	if reason!="":
		town._home_entry_message = reason
		town._home_wait_until = Time.get_ticks_msec()+2400


func cross() -> void:
	deadline = 0
	town.home_locked = null
	town.guest_decor = []
	town.guest_pet_species = []
	if link.inside:
		town.room_plot = plot
		town.guest_variant = variant if guest else ""
		town._guest_scene_deadline = Time.get_ticks_msec()+3500
		link.room.setup("home",town,town.player,link.hud)
		link.room.balance.hide()
		if not guest:
			var snapshot: Dictionary = link.room._snapshot()
			link.room.art.finish_walls(snapshot.get("roomWorkshop",{}).get("walls",[]))
			link.room.art.redraw_decor(snapshot)
		account.cross_home_door(town,link.space,plot)
	else:
		account.cross_home_door(town,null,plot)
		_leave()
		town.room_plot = -1
		town.guest_variant = ""
		town._guest_scene_deadline = 0
		guest = false
		variant = ""
