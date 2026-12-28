extends Node
## One private Town threshold. Public room doors do not need a visit grant.
const PLOT := 0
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
var occupied := false
var sale: Node3D


func setup(rooms, session) -> void:
	link = rooms
	town = link.town
	account = session
	door = link.DOOR.new()
	door.name = "Home1"
	link.add_child(door)
	door.position = town.TOWN_LAYOUT.HOME_DOORS[PLOT]+Vector3.BACK*.52
	door.setup(Color("25605b"),.8,true)
	link.frames.home = door
	account.door_reply.connect(_reply)
	account.town_plots_changed.connect(_plots)
	if account.town_plots_known(): _plots(account.town_home_exteriors())


func _plots(rows: Array) -> void:
	occupied = rows.any(func(row): return int(row.plot)==PLOT)
	if not occupied and not sale:
		sale = Node3D.new()
		door.add_child(sale)
		sale.position = Vector3(-2.25,0,.38)
		sale.rotation.y = .16
		door._block(sale,Vector3(0,.77,0),Vector3(.11,1.54,.11),Color("ffebc6"))
		door._block(sale,Vector3(0,1.28,0),Vector3(1.76,.82,.14),Color("ffebc6"))
		door._block(sale,Vector3(0,1.40,.08),Vector3(1.65,.47,.03),Color("a03930"))
		for top in [true,false]:
			var words := Label3D.new()
			words.text = "FOR SALE" if top else "Lot 1  •  Ask at the Bank"
			words.font_size = 64 if top else 32
			words.pixel_size = .0046 if top else .004
			words.modulate = Color.WHITE if top else Color("183d36")
			words.outline_size = 0
			words.position = Vector3(0,1.41 if top else 1.03,.105)
			words.visibility_range_end = 28.
			sale.add_child(words)
	if sale: sale.visible = not occupied


func prompt() -> String:
	if not pending.is_empty(): return "Checking front door…"
	if not occupied: return "For sale · Ask at the Bank"
	return "Open front door"


func begin(visitor: bool) -> void:
	if link.id!="home" or link.opening or link.swing>0. or not pending.is_empty() or not occupied: return
	guest = visitor
	town._home_entry_message = ""
	pending = Crypto.new().generate_random_bytes(16).hex_encode()
	deadline = Time.get_ticks_msec()+ENTRY_MS
	if not account.request_home_door(PLOT,guest,pending):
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
	if not _at_door() or int(data.get("plot",-1))!=PLOT or expired():
		cancel("Stand at the door and try again.")
		return
	variant = str(data.variant)
	link.open("home")
	if not link.opening: cancel()


func _at_door() -> bool:
	var player = town.player
	return link.id=="home" and not town.indoor and not town.changing and account.zone=="town" and account.home_visits_available() and player.is_on_floor() and player.global_position.distance_to(town.TOWN_LAYOUT.HOME_DOORS[PLOT])<=3.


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
			town.restore_walking_camera(0.)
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
		town.room_plot = PLOT
		town.guest_variant = variant if guest else ""
		town._guest_scene_deadline = Time.get_ticks_msec()+3500
		link.room.setup("home",town,town.player,link.hud)
		link.room.balance.hide()
		if not guest:
			var snapshot: Dictionary = link.room._snapshot()
			link.room.art.finish_walls(snapshot.get("roomWorkshop",{}).get("walls",[]))
			link.room.art.redraw_decor(snapshot)
		account.cross_home_door(town,link.space,PLOT)
	else:
		account.cross_home_door(town,null,PLOT)
		_leave()
		town.room_plot = -1
		town.guest_variant = ""
		town._guest_scene_deadline = 0
		guest = false
		variant = ""
