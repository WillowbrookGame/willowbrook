extends RefCounted
# Native LAN transport. Rewards commit on each native player's own profile.
const Run := preload("res://game/dino/run.gd")
const Field := preload("res://game/dino/field.gd")
var seats := {}
var ids := []
var stage := 0
var route := 0
var run: Run
var depth := 0
var send: Callable
var clock := 0.

func _init(callback: Callable) -> void:
	send = callback

func publish() -> void:
	var people := []
	for id in ids:people.append(seats[id].person)
	for i in ids.size():
		send.call(ids[i],{"action":"start" if run else "lobby","slot":i,"people":people,
			"mode":route,"level":stage,"depth":depth,"seed":run.course if run else 1,"shared":true,"hp":run.hp if run else 4})

func start() -> void:
	var hp := mini(4,run.hp+1) if run else 4
	if run:
		stage += 1
		depth += 1
	ids = ids.filter(func(i):return i>0)
	for id in ids:
		seats[id].ready = false
		seats[id].held = 0
		seats[id].edge = 0
		seats[id].picks = []
	clock = 0.
	var seed_value := randi_range(1,999999)
	run = Field.new(stage,route,seed_value,ids.size()) if route>=4 else Run.new(stage,route,seed_value,ids.size())
	run.hp = hp
	publish()

func resume() -> void:
	if run and run.done and run.win and (route==3 or stage<6) and seats.values().all(func(s):return s.ready):start()

func leave(id: int) -> void:
	if not seats.has(id):return
	seats.erase(id)
	if seats.is_empty():
		ids.clear()
		run = null
		depth = 0
	elif not run:
		ids.erase(id)
		publish()
	else:
		ids[ids.find(id)] = -1
		resume()

func handle(id: int,row: Dictionary,action: String,cmd: int) -> void:
	if action=="leave":
		leave(id)
		return
	if row.get("zone")!="dino" or cmd<0:return
	if action=="join" and not seats.has(id) and cmd<8192*4:
		if run or ids.size()>=4:
			send.call(id,{"action":"busy"})
			return
		if ids.is_empty():
			stage = cmd%8
			route = int(cmd/8)%8
		var clears := int(cmd/64)%128
		if route>5 or stage>6 or (route>=4 and route!=int(cmd/8)%8) or (route<4 and int(cmd/8)%8>=4) or (route==3 and (clears!=127 or stage!=6)) or (stage>0 and not clears&(1<<(stage-1))):
			send.call(id,{"action":"locked"})
			return
		var person := {"alias":row.alias,"character":"male-a","paint":int(cmd/8192)}.merged(row.get("appearance",{}),true)
		seats[id] = {"person":person,"ready":false,"held":0,"edge":0}
		ids.append(id)
		publish()
	elif not seats.has(id):return
	elif action=="start" and not run and id==ids[0]:start()
	elif action=="push" and run and run.done:
		seats[id].ready = true
		resume()
	elif run and route==Field.DIG:
		if action=="pick" and cmd>0 and cmd<=57 and seats[id].picks.size()<6:seats[id].picks.append(cmd)
	elif action=="drive" and run and cmd<=(Field.MAX_COMMAND if route==Field.TOW else 31):
		seats[id].held = cmd
		if route==Field.TOW and cmd>>5:seats[id].edge = (seats[id].edge&24)|(cmd&~31)
		seats[id].edge |= cmd&24

func advance(dt: float) -> void:
	if not run or run.done:return
	clock += dt
	while clock>=.05 and run and not run.done:
		clock -= .05
		var inputs := []
		for id in ids:
			if id<0:inputs.append(-1)
			elif route==Field.DIG:
				inputs.append(0 if seats[id].picks.is_empty() else seats[id].picks.pop_front())
			else:
				inputs.append(seats[id].held|seats[id].edge)
				seats[id].edge = 0
		run.step(inputs)
		var packet := {"action":"step","frame":run.tick+50,"inputs":inputs}
		for id in ids.duplicate():
			if id>0:send.call(id,packet)
