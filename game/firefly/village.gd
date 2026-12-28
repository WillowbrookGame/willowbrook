extends Node3D
## Local to the streamed valley. The player and server stay in Woods space.
const L := preload("res://game/firefly/valley_layout.gd")
const Cabins := preload("res://game/firefly/river_cabins.gd")
const Trail := preload("res://game/firefly/trail.gd")
const Reserve := preload("res://game/rapids/reserve.gd")
var sanctuary := Reserve.new()
var book := preload("res://game/rapids/logbook.gd").new()
var cabins := []
var rooms := {}
var screen
var world
var mission := -1
var card_retry_at := 0
var loaded := 0
var released := 0
var _screens := Node.new()

func _ready() -> void:
	world = get_parent().get_parent()
	book.load_profile(world.profile,world._session)
	add_child(_screens)
	add_child(sanctuary)
	sanctuary.make_shade()
	var deck := Node3D.new()
	add_child(deck)
	deck.position = L.DOCK-Vector3(13,0,4.8)
	Reserve.launch(deck,false)
	Trail.solid(deck,Vector3(13,-.13,3),Vector3(4.9,.37,4.6))

func _process(dt: float) -> void:
	if not screen: sanctuary.animate(dt)
	if not OS.has_feature("web"): return
	var session: Node = world._session
	if not session.admitted or session.zone!="woods":
		card_retry_at = 0
		book.today = 0
	elif book.today<=0 and Time.get_ticks_msec()>=card_retry_at:
		card_retry_at = Time.get_ticks_msec()+5000
		session.river_send("card")

func stream(p: Vector2) -> String:
	if cabins.size()<2:
		var cabin := Node3D.new()
		add_child(cabin)
		cabin.position = L.CABINS[cabins.size()]
		Cabins.shell(cabin,cabins.is_empty())
		cabins.append(cabin)
		return "cedar shell"
	if not has_node("Overlook"):
		var deck := Node3D.new()
		deck.name = "Overlook"
		add_child(deck)
		deck.position = Vector3(30,0,2.5)
		Cabins.overlook(deck)
		return "river overlook"
	for i in 2:
		var d := p.distance_to(Vector2(L.CABINS[i].x,L.CABINS[i].z))
		if d<12 and not rooms.has(i):
			var room := Node3D.new()
			cabins[i].add_child(room)
			Cabins.furnish(room,i==0)
			rooms[i] = room
			loaded+=1
			return "outfitters" if i==0 else "lodge"
		if d>17 and rooms.has(i):
			rooms[i].queue_free()
			rooms.erase(i)
			released+=1
			return "release room"
	for i in 12:
		var site := L.habitat(i)
		var d := p.distance_to(Vector2(site.x,site.z))
		if d<20 and not sanctuary.glens[i]:
			sanctuary.add_glen(i,site)
			sanctuary.populate(book)
			return "habitat"
		if d>26 and sanctuary.glens[i]:
			sanctuary.drop_glen(i)
			return "release habitat"
	return ""

func near_cabin(at: Vector3) -> bool:
	for c in L.CABINS:
		if absf(at.x-c.x)<8 and at.z>6 and at.z<22: return true
	return false

func _nearest(at: Vector3) -> int:
	var best := 3.04
	var found := -1
	for i in 12:
		if not sanctuary.glens[i]: continue
		var d := at.distance_to(L.habitat(i))
		if d<best:
			found = i
			best = d
	return found

func prompt(at: Vector3) -> String:
	if screen: return ""
	if at.distance_to(L.RAFT)<2.94: return "Wildwater Rapids"
	for i in rooms:
		var local: Vector3 = at-L.CABINS[i]
		if local.z<-.16 and local.z> -5. and absf(local.x)<3.4 and local.y<3.:
			return "Raft shop" if i==0 else "Field guide"
	var id := _nearest(at)
	if id>=0: return "Say hello" if sanctuary.hosts[id] else "Rescue mission"
	return ""

func interact(action: String) -> bool:
	var entry := ""
	match action:
		"Wildwater Rapids": entry="menu"
		"Raft shop": entry="shop"
		"Field guide": entry="guide"
		"Say hello","Rescue mission": entry="visit"
		_: return false
	if screen or action!=prompt(world.local_walker()): return false
	if OS.has_feature("web") and (not world._session.admitted or book.today<=0):
		world.badge.say("Waiting for your Wildwater logbook…")
		return true
	screen = load("res://game/rapids/river_screen.gd").new()
	screen.village = self
	screen.entry = entry
	screen.animal = _nearest(world.local_walker())
	_screens.add_child(screen)
	return true

func river_packet(packet: Dictionary) -> void:
	if screen: screen.river_packet(packet)
	elif packet.action=="card": book.receive(packet)
	if packet.action in ["card","result"]: sanctuary.populate(book)
