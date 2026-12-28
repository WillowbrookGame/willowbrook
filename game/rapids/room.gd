extends RefCounted
## The native LAN host can be in another map. Solo play needs no room.
const River := preload("res://game/rapids/river.gd")
var ids: Array[int] = []
var seats := {}
var game: River
var mode := 0
var elapsed := 0.0
var send: Callable

func _init(callback: Callable) -> void:
	send = callback

func publish() -> void:
	var people := []
	for id in ids: people.append(seats[id].person)
	for i in ids.size():
		send.call(ids[i],{"action":"start" if game else "lobby","slot":i,"people":people,
			"mode":mode,"seed":game.course if game else 1,"cave":game!=null and game.cave,"shared":true})

func leave(id: int) -> void:
	if not seats.has(id): return
	seats.erase(id)
	if seats.is_empty():
		ids.clear()
		game = null
	elif game: ids[ids.find(id)] = -1
	else:
		ids.erase(id)
		publish()

func handle(id: int,row: Dictionary,action: String,cmd: int) -> void:
	if action=="leave":
		leave(id)
		return
	if row.get("zone")=="woods":
		if action=="join" and row.get("position",Vector3.INF).distance_to(Vector3(50,0,9.5))>3.25: return
	elif row.get("zone")!="rapids": return
	if action=="join" and not seats.has(id) and cmd>=0 and cmd<486*13:
		if game or ids.size()==4:
			send.call(id,{"action":"busy"})
			return
		if ids.is_empty(): mode = cmd%3
		var person: Dictionary = {"alias":row.alias,"character":"male-a"}.merged(row.get("appearance",{}),true)
		person.kit = int(cmd/3)%81
		person.friend = int(cmd/486)-1
		ids.append(id)
		seats[id] = {"person":person,"cave":cmd%486>=243,"held":0,"edge":0}
		publish()
	elif not seats.has(id): return
	elif action=="start" and not game and id==ids[0]:
		var cave := ids.all(func(i): return seats[i].cave)
		game = River.new(mode,randi_range(1,999999),ids.size(),cave)
		elapsed = 0
		publish()
	elif game and action=="drive" and cmd>=0 and cmd<64:
		seats[id].held = cmd
		seats[id].edge |= cmd&60

func advance(dt: float) -> void:
	if not game: return
	elapsed += dt
	while elapsed>=.05 and game:
		elapsed -= .05
		var inputs := []
		for id in ids:
			if id<0: inputs.append(-1)
			else:
				inputs.append(seats[id].held|seats[id].edge)
				seats[id].edge = 0
		game.step(inputs)
		var frame := {"action":"step","frame":game.tick+60,"inputs":inputs}
		var destinations := ids.duplicate()
		if game.done:
			ids.clear()
			seats.clear()
			game = null
		for id in destinations:
			if id>0: send.call(id,frame)
