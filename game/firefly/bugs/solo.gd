extends RefCounted
const RULES=preload("rules.gd")
const TABLE=RULES.SITES
const BOOK=RULES.BOOK
var host: Node
var state: Dictionary
var clock := 0.
var active: Array=[]
var recent: Array=[]
var departures := {}
var serial := 0
var pending := {}
var previous := Vector3.ZERO
var show_end := 0.


func setup(world: Node) -> void:
	host=world
	state=RULES.new_book()
	state.merge(world.profile.snapshot().get("bug_book",{}),true)
	state.merge({"wild":active,"guest":false,"reply":null,"hunters":[],"doors":[],"residents":[],"room":0,"clock":0,"owner":"My"})
	for i in 4: _spawn()


func _spawn() -> void:
	var occupied := active.map(func(o): return o.site)
	var used := active.map(func(o): return TABLE.data.banks[o.site])
	var pool := []
	var best := -1
	for i in TABLE.data.sites.size():
		if i in occupied or i in recent: continue
		var valid := true
		var clear_of_campers := true
		var spread := true
		for pt in TABLE.data.sites[i]:
			var p := RULES.point(pt)
			for exit_point: Vector3 in departures.values():
				if p.distance_to(exit_point)<TABLE.data.replacementDistance: valid=false
			if host.player.position.distance_to(p)<6.: clear_of_campers=false
			for o in active:
				if RULES.position(o).distance_to(p)<7.: spread=false
		if not valid: continue
		var score := 4*int(clear_of_campers)+2*int(spread)+int(TABLE.data.banks[i] not in used)
		if score>best:
			pool.clear()
			best=score
		if score==best: pool.append(i)
	var site: int=pool.pick_random()
	var kind := serial%3
	serial+=1
	var at := RULES.point(TABLE.data.sites[site][0])
	active.append({"id":Crypto.new().generate_random_bytes(9).hex_encode(),"kind":kind,"seed":randi_range(1,2147483646),
		"site":site,"x":at.x,"z":at.z,"y":BOOK.data.species[kind].height,"alert":false,"flight":0.,"scares":0,
		"perch":0,"calm":0.,"yaw":randf()*TAU,"due":clock+randf_range(90,135)})


func retire(o: Dictionary, reason := "migration") -> void:
	departures[reason]=Vector3(o.x,0,o.z)
	recent.append(o.site)
	if recent.size()>10: recent.pop_front()
	active.erase(o)
	_spawn()


func flee(o: Dictionary) -> void:
	if clock<o.calm: return
	if o.scares==2:
		retire(o,"escape")
		return
	var best := 0.
	var index := -1
	for i in 3:
		var pt := RULES.point(TABLE.data.sites[o.site][i])
		var dist: float=host.player.position.distance_to(pt)
		if i!=o.perch and dist>best and RULES.clear_line(pt,RULES.position(o)):
			best=dist
			index=i
	o.alert=false
	if index<0: return
	o.perch=index
	o.scares+=1
	o.leave=clock
	o.from=RULES.position(o)
	o.calm=clock+(.65+2.5 if o.scares==1 else 4.65)
	o.due=clock+100.


func tick(dt: float) -> void:
	clock+=dt
	state.clock=fmod(clock*1000.,600000.)
	state.showMs=maxf(0.,(show_end-clock)*1000.)
	if state.room: return
	var at: Vector3=host.player.position
	if not pending.is_empty() and clock>=pending.due:
		_finish(pending)
		pending={}
	for o in active.duplicate():
		var p := RULES.position(o)
		if o.has("leave"):
			var t := minf((clock-o.leave)/.65,1.)
			var end := RULES.point(TABLE.data.sites[o.site][o.perch])
			var lerped: Vector3=o.from.lerp(end,smoothstep(0.,1.,t))
			o.yaw=atan2(end.x-o.from.x,end.z-o.from.z)
			o.x=lerped.x
			o.z=lerped.z
			o.flight=sin(PI*t)
			o.y=BOOK.data.species[o.kind].height+BOOK.data.species[o.kind].flight*o.flight
			if t==1.: o.erase("leave")
			continue
		if clock<o.calm: continue
		p.y=0.
		var dist := at.distance_to(p)
		var speed := at.distance_to(previous)/maxf(dt,.001)
		var sense: Dictionary=BOOK.data.attention
		var kind: Dictionary=BOOK.data.species[o.kind]
		var rushing: bool=speed>sense.runSpeed
		var radius: float=kind.runRange if rushing else (sense.walkRange if speed>sense.walkSpeed else sense.sneakRange)
		var facing := (at-p).normalized().dot(Vector3(sin(o.yaw),0,cos(o.yaw)))
		if facing<-.5: radius*=sense.behind
		elif facing<=.5: radius*=sense.side
		if state.out and host.player.is_on_floor() and dist<radius and dist<previous.distance_to(p)-.0001 and RULES.clear_line(at,p):
			if not o.alert:
				var warning: float=kind.runWarningMs if rushing else sense.walkWarningMs
				o.deadline=clock+.001*(sense.lastWarningMs if o.scares==2 else warning)
			o.alert=true
			if clock>=o.deadline: flee(o)
		else:
			o.alert=false
			if clock>o.due and dist>6.: retire(o)
	previous=at


func request(m: Dictionary) -> void:
	if m.action=="sweep":
		pending=m
		pending.due=clock+.26
		pending.at=host.player.position
		pending.yaw=host.player.rotation.y
		return
	if m.action=="bell" and state.room:
		if show_end<=clock: show_end=clock+BOOK.data.museum.showMs*.001
		state.reply={"key":m.key,"verdict":"bell"}
		return
	if m.action in ["enter","exit"]:
		state.room=1 if m.action=="enter" else 0
		state.residents=state.items.filter(func(i):return i.home)
		state.wild=[] if state.room else active
		state.reply={"key":m.key,"verdict":m.action}
		return
	_finish(m)


func _finish(m: Dictionary) -> void:
	var r := {"key":m.key,"verdict":"cancel"}
	state.reply=r
	var next := RULES.new_book()
	for k in next: next[k]=state[k]
	next=next.duplicate(true)
	var caught := {}
	match m.action:
		"pickup","draw","stow":
			if m.action=="pickup" and host._close(RULES.point(BOOK.data.stand),2.27): next.owned=true
			if not next.owned or state.room: return
			next.out=m.action!="stow"
		"sweep":
			if not next.out or state.room: return
			var nearest := 2.27
			var threat := {}
			for o in active:
				var at := RULES.position(o)
				if m.target==o.id and RULES.crosses(m.at,m.yaw,at):
					caught=o
					break
				at.y=0.
				var d: float=at.distance_to(m.at)
				if d<nearest and RULES.clear_line(m.at,at):
					nearest=d
					threat=o
			if caught.is_empty():
				r.verdict="miss"
				if not threat.is_empty(): flee(threat)
				return
			r.item={"kind":caught.kind,"id":caught.id,"site":caught.site,"seed":caught.seed,"version":1,"home":false}
			next.items.append(r.item)
			next.counts[caught.kind]+=1
		"return","place","release":
			if state.room!=1: return
			var found: Array=next.items.filter(func(i):return i.id==m.id)
			if found.is_empty(): return
			var item: Dictionary=found[0]
			if m.action=="return": item.home=false
			elif m.action=="release" and not item.home and m.confirm==item.id: next.items.erase(item)
			elif m.action=="place" and not item.home:
				var here: Array=next.items.filter(func(i):return i.home and i.kind==item.kind)
				if here.size()>=4:
					var swap := here.filter(func(i):return i.id==m.get("swap"))
					if swap.is_empty(): return
					swap[0].home=false
				item.home=true
			else: return
		_: return
	next.rev+=1
	var profile: Dictionary=host.profile.snapshot()
	profile.bug_book=next
	if not host.profile.commit(profile):
		r.verdict="save"
		return
	if not caught.is_empty(): retire(caught,"catch")
	state.merge(next,true)
	state.residents=state.items.filter(func(i):return i.home) if state.room else []
	r.verdict=m.action if caught.is_empty() else "caught"
