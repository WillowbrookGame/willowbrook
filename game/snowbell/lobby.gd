extends RefCounted
## Native counterpart of browser/snowbell.mjs. The LAN host can be in a
## different part of town, so the lobby lives on the session, not the island.
var seats: Array[int] = []
var commands := {}
var people := {}
var racing := false
var frame := 0
var last_seed := 0
var track := 0
var cup := false
var level := 1
var elapsed := 0.0
var reply: Callable

func _init(send: Callable) -> void:
	reply = send

func _publish(action: String) -> void:
	var grid := []
	for id in seats: grid.append(people[id])
	for i in seats.size():
		reply.call(seats[i],{"action":action,"slot":i,"seed":last_seed,"people":grid,"track":track,"cup":cup,"level":level})

func leave(id: int) -> void:
	if not seats.has(id): return
	commands.erase(id)
	people.erase(id)
	if racing and not people.is_empty():
		seats[seats.find(id)] = -1
	else:
		racing = false
		if people.is_empty(): seats.clear()
		else: seats.erase(id)
		_publish("lobby")

func handle(id: int,row: Dictionary,action: String,cmd: int) -> void:
	if action=="leave":
		leave(id)
		return
	if row.get("zone")!="snowbell": return
	match action:
		"join":
			if racing or seats.size()>=5:
				reply.call(id,{"action":"busy"})
			elif not seats.has(id):
				# Legacy join codes 0..3 still request a single track.
				var packed := cmd>=1024 and cmd<1024+81*32 and (cmd&24)!=24
				if seats.is_empty():
					track = cmd&3 if packed or (cmd>=0 and cmd<4) else 0
					cup = packed and bool(cmd&4)
					level = (cmd>>3)&3 if packed else 1
				seats.append(id)
				commands[id] = 10
				people[id] = {"alias":row.alias,"character":"male-a"}.merged(row.get("appearance",{}),true)
				people[id].kit = (cmd-1024)>>5 if packed else 0
				_publish("lobby")
		"start":
			if not racing and not seats.is_empty() and seats[0]==id:
				racing = true
				elapsed = 0.0
				frame = 0
				var value := randi_range(1,2147483645)
				last_seed = value+int(value%3==last_seed%3)
				_publish("start")
		"drive":
			if racing and commands.has(id) and cmd>=0 and cmd<=511 and (cmd&31)<=20:
				commands[id] = cmd | (commands[id]&64)

func advance(dt: float) -> void:
	if seats.is_empty(): return
	elapsed += dt
	if not racing:
		if elapsed>=1:
			elapsed = 0
			_publish("lobby")
		return
	while elapsed>=.05 and racing:
		elapsed -= .05
		var inputs := []
		for id in seats:
			inputs.append(commands.get(id,-1))
			if id>0: commands[id] &= ~64
		var packet := {"action":"step","frame":frame,"inputs":inputs}
		frame += 1
		for id in seats.duplicate():
			if id>0: reply.call(id,packet)
		if frame>(14400 if cup else 3600):
			seats.clear()
			commands.clear()
			people.clear()
			racing = false
