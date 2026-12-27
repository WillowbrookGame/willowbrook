extends RefCounted
## A ray travels in one of eight horizontal directions. Mirror tangents have
## half that spacing. Keep coordinates integral so collinearity is exact.
const RULES:=preload("res://game/network/browser/reef_prisms.json")
const DIRS:=[Vector2.RIGHT,Vector2(1,1),Vector2.DOWN,Vector2(-1,1),Vector2.LEFT,Vector2(-1,-1),Vector2.UP,Vector2(1,-1)]
const FULL:=1536
const TITLES:=["Sun Wheel","Tide Mirror","Twin Prism","Prism Lantern"]
const TASKS:=["Light the hall","Link the mirrors","Light both stars","Open all gates"]
const COLORS:=[Color("#ffbd4b"),Color("#29edff"),Color("#ed85ff")]
const SPLIT:=[Color("#ffbd4b"),Color("#4bffe8")]
const HOME:=Vector3(-21,-25,-76)

static func prizes(n: int) -> int:
	return [0,1,3,15][n>>9]

static func valid(n: Variant) -> bool:
	if not n is int or n<0 or n>FULL: return false
	return n==FULL or (n&511)<(1<<(3*((n>>9)+1)))

static func flat(xz: Array) -> Vector2:
	return Vector2(xz[0],xz[1])

static func at(room: Dictionary,point: Vector2) -> Vector3:
	return Vector3(room.center[0]+point.x,RULES.data.height,room.center[1]+point.y)

static func door(room: Dictionary) -> Vector3:
	return Vector3(room.door[0],RULES.data.height,room.door[1])

static func angle(room: Dictionary,record: int,i: int) -> int:
	return (int(room.start[i])+((record>>(i*3))&7))%8

static func trace(room: Dictionary,record: int,solved:=false) -> Dictionary:
	var mirrors: Array=room.mirrors
	var ends: Array=room.targets
	var points: Array=mirrors+ends+[room.source]
	if room.has("prism"): points.append(room.prism)
	var rays: Array=[[flat(room.source),int(room.direction),-1,-1]]
	var seen:={}
	var hit:={}
	var used:={}
	var segments:=[]
	var missed:=[]
	while not rays.is_empty():
		var task: Array=rays.pop_back()
		var start: Vector2=task[0]
		var dir: int=task[1]
		var d: Vector2=DIRS[dir]
		var index:=-1
		var end:=start+d.normalized()*32
		for k in points.size():
			var coord:=flat(points[k])
			var diff:=coord-start
			if is_zero_approx(diff.cross(d)) and diff.dot(d)>0 and diff.length_squared()<start.distance_squared_to(end):
				index=k
				end=coord
		var key:=index*8+dir
		if index>=0 and seen.has(key): continue
		seen[key]=true
		segments.append([start,end,task[2],task[3]])
		if index<0:
			missed.append(task[2])
		elif index<mirrors.size():
			used[index]=true
			var tilt:=int(room.lit[index]) if solved else angle(room,record,index)
			rays.append([end,posmod(tilt-dir,8),index,task[3]])
		elif index<mirrors.size()+ends.size():
			hit[index-mirrors.size()]=true
		elif index==mirrors.size()+ends.size()+1 and dir==6:
			rays.append([end,0,-1,1])
			rays.append([end,4,-1,0])
		else: missed.append(task[2])
	return {"segments":segments,"hit":hit,"used":used,"missed":missed,"solved":hit.size()==ends.size() and used.size()==mirrors.size()}

static func turn(profile: RefCounted,old: int,i: int,change: int) -> int:
	if profile==null or not valid(old) or old==FULL or absi(change)!=1: return -1
	var data: Dictionary=profile.snapshot()
	var room: Dictionary=RULES.data.rooms[old>>9]
	if data.prism_log!=old or i<0 or i>=room.mirrors.size(): return -1
	var shift:=i*3
	var next:=(old&~(7<<shift))|(posmod((old>>shift)+change,8)<<shift)
	if trace(room,next).solved:
		if data.stars>profile.MAX_STARS-int(room.stars): return -1
		next=((old>>9)+1)<<9
		data.stars+=int(room.stars)
	data.prism_log=next
	return next if profile.commit(data) else -1
