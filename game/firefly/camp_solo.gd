extends RefCounted
## Native solo uses the same view contract and authored paths as the Web host.
const DATA = preload("res://game/network/browser/camp_sites.json")
var sites: Dictionary = DATA.data
var self_row := [1,"",-1,-1,false,0,0]
var view := {"phase":0.,"fox":[-13.,15.,0.,"idle"],"cue":null,"current":0,"open":false,
	"round":0,"spots":[],"order":[],"mask":0,"rows":[self_row]}
var _history := []
var _event := 0
var _warm := 0.
var _at := 0
var _goal := 0
var _wait := 1.
var _still := 0.
var _shy := 0.
var _trust := false
var _elapsed := 0.
var _serial := 0
var _trail := []
var _order := []
var _mask := 0
var _calls := []


var _wild := {"current":0,"round":0,"open":false,"album":0}
var _decks := [[],[],[]]
var _last := [-1,-1,-1]
var _look := -1
var _wild_history := []


func _init() -> void:
	view.seek=_wild


func _deal(family: int) -> int:
	var deck: Array=_decks[family]
	if deck.is_empty():
		deck.assign(range(4*family,4*family+4))
		deck.shuffle()
		if deck.back()==_last[family]: deck.reverse()
	_last[family]=deck.pop_back()
	return _last[family]


func _track(action: String, index: int, pos: Vector3) -> void:
	if action=="seek_leave":
		_wild.round=0
		_look=-1
		return
	if self_row[1]!="": return
	if action in ["seek_start","seek_join"]:
		if action=="seek_start":
			if _wild.open: return
			_wild.current+=1
			_wild.open=true
			_wild.mask=0
			_wild.team=0
			_wild.spots=_draw(_wild_history)
			_wild.animals=[_deal(0),_deal(1),_deal(2)]
			_wild.animals.shuffle()
			_wild.paths=[]
			for i in 3:
				var path := [randi_range(0,2)]
				for j in randi_range(1,3): path.append((int(path.back())+randi_range(1,2))%3)
				_wild.paths.append(path)
		elif not _wild.open: return
		act("leave",-1,pos)
		_wild.round=_wild.current
		_look=-1
		return
	if not _wild.round or index<0: return
	var i := index if action=="seek_look" else floori(index/3.)
	if i>=3 or int(_wild.mask)&(1<<i): return
	var s: Dictionary=sites.spots[_wild.spots[i]]
	if Vector2(pos.x,pos.z).distance_to(Vector2(s.x,s.z))>4.35: return
	if action=="seek_look":
		_look=i
	elif action=="seek_find" and _look==i and _wild.paths[i].back()==index%3:
		_look=-1
		_wild.mask|=1<<i
		_wild.team=_wild.mask
		_wild.open=_wild.mask!=7
		_wild.album|=1<<int(_wild.animals[i])


func _draw(history: Array) -> Array:
	var result := []
	var areas := []
	for i in 3:
		var choices := []
		for j in sites.spots.size():
			var spot: Dictionary = sites.spots[j]
			if areas.has(spot.area): continue
			var spaced := true
			for k in result:
				var other: Dictionary = sites.spots[k]
				if Vector2(spot.x,spot.z).distance_to(Vector2(other.x,other.z))<9: spaced=false
			if spaced: choices.append(j)
		for last in history:
			var fresh := choices.filter(func(j): return not last.has(j))
			if not fresh.is_empty(): choices=fresh
		var index: int = choices.pick_random()
		areas.append(sites.spots[index].area)
		result.append(index)
	history.push_front(result)
	if history.size()>3: history.pop_back()
	return result


func _cue(name: String, value := 0) -> void:
	_event+=1
	view.cue=[_event,name,1,value]


func _place(p: Array) -> Vector2:
	return Vector2(p[0],p[1])


func _join() -> void:
	_wild.round=0
	view.round=_serial
	view.spots=_trail
	view.order=_order
	view.mask=_mask
	view.calls=_calls
	view.ownOrder=_order


func act(action: String, index: int, p: Vector3, notes: Array = []) -> void:
	if action.begins_with("seek_"):
		_track(action,index,p)
		return
	match action:
		"lamp": self_row[4]=not self_row[4]
		"color": self_row[3]=index
		"start":
			if view.open: return
			_serial+=1
			_trail=_draw(_history)
			_order=[]
			var pictures := [0,1,2]
			pictures.shuffle()
			_calls=[]
			for i in 3:
				var call_notes := [i]
				for step in i:
					call_notes.append((int(call_notes.back())+randi_range(1,2))%3)
				var bridge := [0,1,2]
				bridge.erase(call_notes.back())
				bridge.erase(pictures[i])
				_calls.append(call_notes+[bridge.pick_random(),pictures[i]])
			_mask=0
			view.current=_serial
			view.open=true
			_join()
		"join": _join()
		"leave":
			view.round=0
			view.spots=[]
			view.order=[]
			view.mask=0
		"answer":
			if not view.round or index<0 or index>=3 or _order.has(index): return
			if notes!=_calls[index]: return
			_mask|=1<<index
			view.mask=_mask
			_order.append(index)
			self_row[4]=true
			view.open=_order.size()<3
		"reply": _cue("reply",int(_order.back()))
		"pet":
			_cue("pet")
			_trust=true
			_wait=1.35
			view.fox[3]="happy"
		"sit","sleep":
			var slots: Array = sites.seats if action=="sit" else sites.beds
			var pos := Vector2(p.x,p.z)
			var best := 0
			for i in (2 if action=="sleep" else slots.size()):
				if pos.distance_to(_place(slots[i]))<pos.distance_to(_place(slots[best])): best=i
			self_row[1]=action
			self_row[2]=best
			self_row[5]=0
			_wait=0
		"stand":
			self_row[1]=""
			self_row[2]=-1
			self_row[5]=0
			_wait=0
		"roast":
			self_row[5]=1
			self_row[6]=0
			_warm=0
		"turn":
			self_row[6]=1-self_row[6]
			_warm=maxf(0,_warm-1.3)
		"eat":
			_cue("eat",self_row[5])
			self_row[5]=0
		"song": _cue("song")


func _neighbors(i: int) -> Array:
	var list := []
	for e in sites.links:
		if int(e[0])==i: list.append(int(e[1]))
		elif int(e[1])==i: list.append(int(e[0]))
	return list


func _next_hop(dest: int) -> int:
	var queue := [[_at]]
	var seen := [_at]
	while not queue.is_empty():
		var path: Array=queue.pop_front()
		for j in _neighbors(path.back()):
			if seen.has(j): continue
			if j==dest: return j if path.size()==1 else path[1]
			queue.append(path+[j])
			seen.append(j)
	return _at


func tick(delta: float, body: CharacterBody3D, woods_position := body.position) -> void:
	_elapsed+=delta
	view.phase=fmod(_elapsed/480.,1.)
	if self_row[5]>0:
		_warm+=delta
		self_row[5]=mini(4,1+int(_warm/3.3))
	var f: Array = view.fox
	var fox := Vector2(f[0],f[1])
	var pos := Vector2(woods_position.x,woods_position.z)
	var resting: bool = self_row[1]!=""
	if resting: pos=_place((sites.seats if self_row[1]=="sit" else sites.beds)[self_row[2]])
	var v := body.get_real_velocity().length() if not resting else 0.
	_still=0. if v>1.5 else _still+delta
	_shy-=delta
	_wait-=delta
	if v>3.5 and fox.distance_to(pos)<3.3 and _shy<=0 and f[3]!="happy":
		_shy=6.5
		_wait=.32
		f[3]="alert"
		var options := _neighbors(_at) if fox.distance_to(_place(sites.fox[_at]))<.03 else [_goal]
		_goal=_at
		for j in options:
			if pos.distance_to(_place(sites.fox[j]))>pos.distance_to(_place(sites.fox[_goal])): _goal=j
	if _wait>0: return
	var dest := _place(sites.fox[_goal])
	if fox.distance_to(dest)>.02:
		var dir := dest-fox
		f[2]=atan2(dir.x,dir.y)
		f[3]="run" if _shy>4.3 else "walk"
		fox=fox.move_toward(dest,delta*(4. if _shy>4.3 else 1.55))
		f[0]=fox.x
		f[1]=fox.y
		return
	_at=_goal
	if _still>1.35 and pos.distance_to(_place(sites.fire))<12 and _shy<4.3:
		var closest := _at
		for i in sites.fox.size():
			if pos.distance_to(_place(sites.fox[i]))<pos.distance_to(_place(sites.fox[closest])): closest=i
		if closest!=_at and fox.distance_to(pos)>1.35:
			_goal=_next_hop(closest)
			return
		f[2]=atan2(pos.x-fox.x,pos.y-fox.y)
		f[3]="sleep" if resting else ("happy" if _trust else "sniff")
		_wait=1.25
	else:
		f[3]="sniff" if randf()<.5 else "idle"
		_goal=_neighbors(_at).pick_random()
		_wait=randf_range(.8,2.8)
