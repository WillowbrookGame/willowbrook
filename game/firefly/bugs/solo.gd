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
var ordinary := 0
var pending := {}
var previous := Vector3.ZERO
var show_end := 0.
var approach_from := Vector3.ZERO
var rushing_in := false
var indoors := false


func setup(world: Node, museum := false) -> void:
	indoors=museum
	host=world
	state=RULES.new_book()
	state.merge(world.profile.snapshot().get("bug_book",{}),true)
	state.counts=RULES.counts(state.counts)
	state.merge({"wild":active,"guest":false,"reply":null,"hunters":[],"doors":[],"residents":[],"visits":[],"room":0,"clock":0,"owner":"My"})
	if not indoors:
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
	var rare: bool=ordinary>=BOOK.data.ordinaryLimit or randf()<BOOK.data.rareRoll
	var habitats := pool.map(func(i):return TABLE.data.banks[i])
	var candidates := []
	for k in BOOK.data.species.size():
		var entry: Dictionary=BOOK.data.species[k]
		if entry.rare==rare and entry.habitat in habitats: candidates.append(k)
	var kind: int=candidates.pick_random()
	ordinary=0 if rare else ordinary+1
	var sites := pool.filter(func(i):return TABLE.data.banks[i]==BOOK.data.species[kind].habitat)
	var site: int=sites.pick_random()
	var at := RULES.point(TABLE.data.sites[site][0])
	active.append({"id":Crypto.new().generate_random_bytes(9).hex_encode(),"kind":kind,"seed":randi_range(1,2147483646),
		"site":site,"x":at.x,"z":at.z,"y":BOOK.data.species[kind].height,"alert":false,"flight":0.,"scares":0,
		"perch":0,"calm":0.,"yaw":randf()*TAU,"feed_at":clock+randf_range(3.7,6.7),"due":clock+randf_range(90,135)})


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
		if Vector2(pt.x-o.x,pt.z-o.z).length()>.7 and dist>best and RULES.clear_line(pt,RULES.position(o)):
			best=dist
			index=i
	o.alert=false
	if index<0: return
	o.perch=index
	o.scares+=1
	o.leave=clock
	o.from=RULES.position(o)
	o.trip=0.
	o.dodge=true
	o.duration=BOOK.data.attention.dodgeMs*.001
	o.calm=clock+o.duration+.001*BOOK.data.attention.pauseMs[o.scares-1]
	o.feed_at=o.calm+randf_range(2.1,3.9)
	o.due=clock+100.


func _forage(o: Dictionary) -> void:
	var index: int=(o.perch+randi_range(1,2))%3
	var destination := RULES.point(TABLE.data.sites[o.site][index])
	o.duration=.001*BOOK.data.species[o.kind].feedMs
	o.feed_at=clock+o.duration+randf_range(1.8,4.1)
	if not RULES.clear_line(RULES.position(o),destination): return
	o.dodge=false
	o.leave=clock
	o.from=RULES.position(o)
	o.perch=index


func tick(dt: float) -> void:
	clock+=dt
	state.clock=fmod(clock*1000.,600000.)
	state.showMs=maxf(0.,(show_end-clock)*1000.)
	if state.room and not state.visits.is_empty():
		var v: Dictionary=state.visits[0]
		v.age+=dt
		if v.age>=BOOK.data.museum.actions[v.op]*.001: state.visits.clear()
	if indoors or state.room: return
	var at: Vector3=host.player.position
	var speed := at.distance_to(previous)/maxf(dt,.001)
	approach_from=previous
	rushing_in=speed>BOOK.data.attention.runSpeed and speed<12.
	if not pending.is_empty() and clock>=pending.due:
		_finish(pending)
		pending={}
	for o in active.duplicate():
		var p := RULES.position(o)
		if o.has("leave"):
			var t := minf((clock-o.leave)/o.duration,1.)
			var end := RULES.point(TABLE.data.sites[o.site][o.perch])
			var pose := Vector2(smoothstep(0.,1.,t),sin(PI*t)) if o.dodge else RULES.feeding(o.kind,t)
			var lerped: Vector3=o.from.lerp(end,pose.x)
			o.yaw=atan2(end.x-o.from.x,end.z-o.from.z)
			o.x=lerped.x
			o.z=lerped.z
			o.flight=pose.y
			o.trip=0. if o.dodge or t==1. else t
			o.y=BOOK.data.species[o.kind].height+BOOK.data.species[o.kind].flight*o.flight
			if t==1.: o.erase("leave")
			if o.dodge: continue
			p=RULES.position(o)
		if clock<o.calm: continue
		p.y=0.
		var dist := at.distance_to(p)
		var sense: Dictionary=BOOK.data.attention
		var kind: Dictionary=BOOK.data.species[o.kind]
		var rushing: bool=speed>sense.runSpeed
		var radius: float=kind.runRange if rushing else (sense.walkRange if speed>sense.walkSpeed else kind.sight)
		var facing := (at-p).normalized().dot(Vector3(sin(o.yaw),0,cos(o.yaw)))
		if facing<-.5: radius*=sense.runBehind if rushing else sense.behind
		elif facing<=.5: radius*=sense.side
		if state.out and speed>.18 and speed<12. and host.player.is_on_floor() and dist<radius and dist<previous.distance_to(p)-.0001 and RULES.clear_line(at,p):
			o.last_seen=clock
			o.away=atan2(p.x-at.x,p.z-at.z)
			if not o.alert:
				if o.has("leave"):
					o.erase("leave")
					o.y=kind.height
					o.flight=0.
					o.trip=0.
				var warning: float=kind.runWarningMs if rushing else sense.walkWarningMs
				o.deadline=clock+.001*(sense.lastWarningMs if o.scares==2 else warning)
			o.alert=true
			if clock>=o.deadline: flee(o)
		elif o.alert:
			if clock-o.last_seen>=sense.freezeMs*.001:
				o.alert=false
				o.yaw=o.away
				o.feed_at=clock+randf_range(1.8,2.8)
		elif not o.has("leave"):
			if clock>o.due and dist>6.: retire(o)
			elif dist<14. and clock>=o.feed_at: _forage(o)
	previous=at


func _perform(m: Dictionary) -> void:
	state.visits=[{"actor":1,"id":m.get("id",""),"key":m.key,"op":m.action,"age":0.}]


func request(m: Dictionary) -> void:
	if state.room and m.action in ["hand","cheer","bye"]:
		state.reply={"key":m.key,"verdict":"cancel"}
		if m.action=="bye":
			if state.visits.is_empty(): return
			var v: Dictionary=state.visits[0]
			if v.op!="hand" or v.key!=m.visit: return
			v.age=maxf(v.age,BOOK.data.museum.goodbyeMs*.001)
		else:
			if not state.visits.is_empty():
				state.reply.verdict="busy"
				return
			if (m.action=="cheer")!=(clock<show_end): return
			if m.action=="hand" and not state.residents.any(func(i):return i.id==m.id): return
			_perform(m)
		state.reply.verdict=m.action
		return
	if m.action=="sweep":
		pending=m
		pending.due=clock+.26
		pending.at=host.player.position
		pending.yaw=host.bugs.angle
		if rushing_in:
			for o in active:
				if o.id!=m.target or o.scares>=2: continue
				var p := RULES.position(o)
				if p.distance_to(pending.at)<p.distance_to(approach_from) and RULES.crosses(pending.at,pending.yaw,p):
					flee(o)
		return
	if m.action=="bell" and state.room:
		if show_end<=clock: show_end=clock+BOOK.data.museum.showMs*.001
		state.reply={"key":m.key,"verdict":"bell"}
		return
	if indoors and m.action in ["enter","exit"]:
		state.visits.clear()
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
		"return","place","release","portrait":
			if state.room!=1: return
			var found: Array=next.items.filter(func(i):return i.id==m.id)
			if found.is_empty(): return
			var item: Dictionary=found[0]
			if m.action=="portrait" and item.home:
				for r_item in next.items: r_item.erase("portrait")
				item.portrait=true
			elif m.action=="return":
				item.home=false
				item.erase("portrait")
			elif m.action=="release" and not item.home and m.confirm==item.id: next.items.erase(item)
			elif m.action=="place" and not item.home:
				var here: Array=next.items.filter(func(i):return i.home and i.kind==item.kind)
				if here.size()>=4:
					var swap := here.filter(func(i):return i.id==m.get("swap"))
					if swap.is_empty(): return
					swap[0].home=false
					swap[0].erase("portrait")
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
	if m.action=="place": _perform(m)
	elif m.action=="return" and not state.visits.is_empty() and state.visits[0].id==m.id: state.visits.clear()
	r.verdict=m.action if caught.is_empty() else "caught"
