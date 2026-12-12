extends RefCounted
## Sampling and surface geometry share one mask; paths never become mowable.
const UNIT := .25
const TARGET := .88
const EDGE := .025

var lawn: Rect2
var paths: Array[Rect2] = []
var obstructions: Array[Rect2] = []
var sized := Vector2i.ZERO
var cells: PackedInt32Array
var denominators := [0,0,0,0]
var cut := [0,0,0,0]
var map: Image
var mask: ImageTexture
var dirty := false

static func bounds(shape: Node3D, box: AABB) -> Rect2:
	var start := Vector2(INF,INF)
	var end := Vector2(-INF,-INF)
	for x in [box.position.x,box.end.x]:
		for z in [box.position.z,box.end.z]:
			var point := shape.global_transform*Vector3(x,0,z)
			var p := Vector2(point.x,point.z)
			start=start.min(p)
			end=end.max(p)
	return Rect2(start,end-start)

func setup(turf: MeshInstance3D,crossings: Array[MeshInstance3D],solid: Array[CollisionShape3D]) -> void:
	lawn = bounds(turf,turf.get_aabb())
	for path in crossings:
		paths.append(bounds(path,path.get_aabb()))
	for geometry in solid:
		var box := geometry.shape as BoxShape3D
		if box != null: obstructions.append(bounds(geometry,AABB(-box.size*.5,box.size)).grow(.39))
		var disk := geometry.shape as CylinderShape3D
		if disk != null: obstructions.append(bounds(geometry,AABB(Vector3(-disk.radius,0,-disk.radius),Vector3(disk.radius*2,0,disk.radius*2))).grow(.39))
	sized = Vector2i(ceili(lawn.size.x/UNIT),ceili(lawn.size.y/UNIT))
	cells.resize(sized.x*sized.y)
	cells.fill(-1)
	map=Image.create_empty(sized.x,sized.y,false,Image.FORMAT_RGBA8)
	map.fill(Color.BLACK)
	for z in sized.y:
		for x in sized.x:
			var p:=center(x,z)
			var zone:=quadrant(p)
			if zone<0: continue
			cells[z*sized.x+x]=zone
			denominators[zone]+=1
	mask=ImageTexture.create_from_image(map)

func center(x: int,z: int) -> Vector2:
	return lawn.position+Vector2((x+.5)/sized.x,(z+.5)/sized.y)*lawn.size

func quadrant(at: Vector2) -> int:
	if not lawn.grow(-EDGE).has_point(at): return -1
	for path in paths:
		if path.grow(EDGE).has_point(at): return -1
	for obstacle in obstructions:
		if obstacle.has_point(at): return -1
	var pivot := lawn.get_center()
	return int(at.x >= pivot.x)+2*int(at.y >= pivot.y)

func toss() -> void:
	cut=[0,0,0,0]
	map.fill(Color.BLACK)
	dirty=true

func paint(at: Vector2,rad: float) -> void:
	if not lawn.grow(rad).has_point(at): return
	var low: Vector2 = ((at-Vector2.ONE*rad-lawn.position)/lawn.size)*Vector2(sized)
	var high: Vector2 = ((at+Vector2.ONE*rad-lawn.position)/lawn.size)*Vector2(sized)
	for z in range(maxi(0,floori(low.y)),mini(sized.y,ceili(high.y))):
		for x in range(maxi(0,floori(low.x)),mini(sized.x,ceili(high.x))):
			var zone := cells[z*sized.x+x]
			if zone<0 or map.get_pixel(x,z).r>.5 or center(x,z).distance_squared_to(at)>rad*rad: continue
			cut[zone]+=1
			map.set_pixel(x,z,Color(1,0,0,1))
			dirty=true

func sync() -> void:
	if not dirty: return
	mask.update(map)
	dirty=false

func fraction(i: int) -> float:
	return float(cut[i])/float(maxi(1,denominators[i]))

func ready() -> bool:
	for i in 4:
		if fraction(i)<TARGET: return false
	return true
