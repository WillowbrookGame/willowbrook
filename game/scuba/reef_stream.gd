extends RefCounted
## Diver-local residency. A sector owns only its scenery or actors. Missions,
## inventory, network sessions and the shared clock stay with the reef.
## Radii in meters from the nearest edge: instantiate, prefetch, release.
const ROCK:=Vector3(84,102,116)
const GARDEN:=Vector3(62,78,92)
const LIFE:=Vector3(44,56,68)
const BLOCK:=64.0
const NEAR:=18.0
const MAX_PENDING:=2

class Sector:
	var id: String
	var area: Rect2
	var ranges: Vector3
	var path: String
	var build: Callable
	var clear: Callable
	var asset: Resource
	var root: Node3D
	var active:=false
	var failed:=false
	var gap:=INF
	var priority:=0.0

var _grid:={}
var _sectors: Dictionary[String,Sector]={}
var _resident: Dictionary[String,Sector]={}
var _pending: Dictionary[String,Sector]={}
var _frame:=-1
var _settled_at:=Vector2.INF
var _threaded:=not OS.has_feature("web")
var loads:=0
var drops:=0

func add(id: String,rect: Rect2,build: Callable,path:="",ranges:=ROCK,clear:=Callable()) -> void:
	assert(not _sectors.has(id) and ranges.x<=ranges.y and ranges.y<ranges.z)
	_settled_at=Vector2.INF
	var s:=Sector.new()
	s.id=id
	s.area=rect
	s.ranges=ranges
	s.path=path
	s.build=build
	s.clear=clear
	_sectors[id]=s
	# Index the approach as well as the footprint. Each swim tick only needs
	# the current bucket and already resident sectors, even after a teleport.
	var border:=rect.grow(ranges.y)
	var a:=(border.position/BLOCK).floor()
	var b:=(border.end/BLOCK).floor()
	for x in range(int(a.x),int(b.x)+1):
		for z in range(int(a.y),int(b.y)+1):
			var key:=Vector2i(x,z)
			if not _grid.has(key): _grid[key]=[]
			_grid[key].append(s)

func active(id: String) -> bool:
	return _sectors.has(id) and _sectors[id].active

func stats() -> Dictionary:
	var live:=0
	for s: Sector in _resident.values():
		if s.active: live+=1
	return {"active":live,"total":_sectors.size(),"loaded":_resident.size(),"loading":_pending.size(),"builds":loads,"released":drops}

func _distance(p: Vector2,r: Rect2) -> float:
	return p.distance_to(p.clamp(r.position,r.end))

func _drop(s: Sector) -> void:
	if s.active:
		if s.clear.is_valid(): s.clear.call()
		# Retire at the frame boundary. A jump can also create meshes in
		# this same physics tick while the renderer still uses the old ones.
		if is_instance_valid(s.root): s.root.queue_free()
		s.root=null
		s.active=false
		drops+=1
	s.asset=null
	_resident.erase(s.id)

func _finish(s: Sector) -> void:
	s.asset=ResourceLoader.load_threaded_get(s.path)
	_pending.erase(s.id)
	if s.asset!=null: _resident[s.id]=s

func _serve(s: Sector,urgent: bool) -> void:
	if not s.path.is_empty() and s.asset==null:
		if _pending.has(s.id):
			if not urgent: return
			_finish(s)
		elif not urgent and _threaded:
			if _pending.size()>=MAX_PENDING: return
			if ResourceLoader.load_threaded_request(s.path)==OK:
				_pending[s.id]=s
				return
		if s.asset==null: s.asset=ResourceLoader.load(s.path)
		if s.asset==null:
			push_error("Missing reef sector "+s.path)
			s.failed=true
			return
		_resident[s.id]=s
	if s.gap<=s.ranges.x:
		s.root=s.build.call(s.asset)
		s.active=true
		_resident[s.id]=s
		loads+=1

# Same 40 m collision guarantee as initial entry. Separate reads and builds
# so no single Web frame has to construct the entire launch area.
func prepare_near(pos: Vector3) -> Error:
	var p:=Vector2(pos.x,pos.z)
	var bucket:=Vector2i((p/BLOCK).floor())
	for s: Sector in _grid.get(bucket,[]):
		if s.active: continue
		s.gap=_distance(p,s.area)
		if s.gap>minf(s.ranges.y,40.): continue
		if s.failed: return ERR_CANT_OPEN
		if s.asset==null and not s.path.is_empty():
			s.asset=ResourceLoader.load(s.path)
			if not s.asset: return ERR_CANT_OPEN
			_resident[s.id]=s
		else:
			_serve(s,true)
		return ERR_BUSY
	return OK

func update(pos: Vector3,initial:=false) -> void:
	var p:=Vector2(pos.x,pos.z)
	if _settled_at.distance_squared_to(p)<.25: return
	_settled_at=Vector2.INF
	for s: Sector in _pending.values():
		if ResourceLoader.load_threaded_get_status(s.path)!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_finish(s)
	for s: Sector in _resident.values():
		if _distance(p,s.area)>s.ranges.z: _drop(s)
	var next: Sector
	var frame:=Engine.get_process_frames()
	var bucket:=Vector2i((p/BLOCK).floor())
	for s: Sector in _grid.get(bucket,[]):
		if s.active or s.failed: continue
		s.gap=_distance(p,s.area)
		if s.gap>s.ranges.y: continue
		# Spawn and exceptional jumps must have collision before the next move.
		if s.gap<=(40.0 if initial else NEAR):
			_serve(s,true)
			continue
		if initial or frame==_frame or _pending.has(s.id): continue
		if (s.asset!=null or s.path.is_empty()) and s.gap>s.ranges.x: continue
		if _threaded and _pending.size()>=MAX_PENDING and s.asset==null and not s.path.is_empty(): continue
		s.priority=s.gap-s.ranges.x
		if next==null or s.priority<next.priority: next=s
	# At most one non-urgent job per rendered frame. The single-threaded
	# browser export reads one small piece at a time from the game package.
	if next!=null:
		_frame=frame
		_serve(next,false)
	elif not initial and frame!=_frame and _pending.is_empty():
		_settled_at=p

func close() -> void:
	# Balance every native threaded request, including a fast return to port.
	for s: Sector in _pending.values():
		ResourceLoader.load_threaded_get(s.path)
	_pending.clear()
	_resident.clear()
	_grid.clear()
	_sectors.clear()
