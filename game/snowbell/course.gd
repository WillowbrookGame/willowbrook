extends RefCounted
## Arc-length sampled centre line. Everything from the kerbs to the chase camera
## uses the same banked frames. Forward is local -Z, right is +X.
const HALF := 7.0
enum { SNOW, COAST, CANYON, CITY }
const NAMES := ["Snowbell Rally","Kite Coast","Dino Canyon","Nova City"]
const SPLIT := [216,393,285,210]
const SPAN := 96.0
const SHORTCUT := ["Millpond","Wind rings","Fossil cut","Sky rail"]
const FEATURES := ["Snowy village","Ocean bridges","Dinosaur pass","Skyway loop"]
const ROUTE := [
	Vector3(36, .35, -6), Vector3(37, .4, -44), Vector3(60, 3, -68),
	Vector3(88, 7, -84), Vector3(93, 9, -113), Vector3(65, 12, -134),
	Vector3(21, 11, -123), Vector3(-18, 5, -97), Vector3(-54, 2, -104),
	Vector3(-96, 2, -92), Vector3(-117, 4, -57), Vector3(-97, 7, -22),
	Vector3(-60, 9, -5), Vector3(-53, 11, 23), Vector3(-80, 15, 47),
	Vector3(-87, 17, 81), Vector3(-52, 14, 106), Vector3(-10, 7, 101),
	Vector3(31, 4, 111), Vector3(65, 3, 93), Vector3(62, 1, 61),
	Vector3(39, .35, 34)
]
# Wide shoreline sweep, two headlands and a low bridge across the lagoon.
const COASTLINE := [
	Vector3(78,2,3),Vector3(78,2,-41),Vector3(64,4,-83),Vector3(28,6,-108),
	Vector3(-10,6,-99),Vector3(-35,3,-71),Vector3(-70,1,-68),Vector3(-106,2,-48),
	Vector3(-119,7,-10),Vector3(-97,12,22),Vector3(-63,9,24),Vector3(-38,4,42),
	Vector3(-36,2,78),Vector3(-8,1,107),Vector3(38,2,115),Vector3(81,6,95),
	Vector3(96,5,64),Vector3(82,2,34)
]
# A climb up the switchbacks and a fast descent beside the sandstone ribs.
const BADLANDS := [
	Vector3(-91,2,10),Vector3(-91,3,-36),Vector3(-105,7,-73),Vector3(-84,12,-109),
	Vector3(-46,18,-115),Vector3(-16,21,-89),Vector3(-19,23,-54),Vector3(-44,25,-27),
	Vector3(-41,25,5),Vector3(-7,23,14),Vector3(19,20,-9),Vector3(30,15,-51),
	Vector3(68,11,-74),Vector3(104,9,-54),Vector3(106,5,-13),Vector3(80,2,18),
	Vector3(73,4,53),Vector3(95,8,89),Vector3(73,10,120),Vector3(30,7,111),
	Vector3(1,3,78),Vector3(-32,2,74),Vector3(-64,3,91),Vector3(-94,2,66)
]
# Two stacked diagonals cross at the plaza, 26 m apart vertically.
const SKYWAY := [
	Vector3(110,6,26),Vector3(110,6,-23),Vector3(96,10,-65),Vector3(61,16,-89),
	Vector3(29,21,-74),Vector3(14,27,-32),Vector3(0,30,0),Vector3(-29,28,43),
	Vector3(-53,23,85),Vector3(-91,19,87),Vector3(-120,16,50),Vector3(-108,12,7),
	Vector3(-120,10,-38),Vector3(-95,7,-86),Vector3(-54,4,-78),Vector3(-30,4,-36),
	Vector3(0,4,0),Vector3(29,6,29),Vector3(46,12,76),Vector3(80,11,92),Vector3(108,7,66)
]
const ROUTES := [ROUTE,COASTLINE,BADLANDS,SKYWAY]
var id: int
var outline := PackedVector2Array()
var map_center: Vector2
var map_scale: float
var points := PackedVector3Array()
var turns := PackedFloat32Array()
var frames: Array[Transform3D] = []
var length_m := 0.0

func _init(track_id: int=SNOW) -> void:
	id = track_id
	var route: Array = ROUTES[id]
	var previous: Vector3 = route[0]
	var bounds := Rect2(Vector2(previous.x,previous.z),Vector2.ZERO)
	var travelled := 0.0
	for i in route.size():
		for j in range(1, 41):
			var next: Vector3 = route[i].cubic_interpolate(route[(i+1)%route.size()],
					route[i-1], route[(i+2)%route.size()], j/40.0)
			bounds = bounds.expand(Vector2(next.x,next.z))
			var span := previous.distance_to(next)
			while points.size() < travelled + span:
				points.append(previous.lerp(next, (points.size()-travelled)/span))
			travelled += span
			previous = next
	length_m = points.size()
	map_center = bounds.get_center()
	map_scale = 137.0/maxf(bounds.size.x,bounds.size.y)
	for i in range(0,points.size(),5): outline.append(map_position(points[i]))
	outline.append(outline[0])
	for i in points.size():
		var before := points[i] - points[i-7]
		var ahead := points[(i+7)%points.size()] - points[i]
		var turn := -before.signed_angle_to(ahead, Vector3.UP)
		turns.append(clampf(turn*3.4,-1,1))
		var heading := Basis.looking_at(before+ahead)
		frames.append(Transform3D(heading * Basis(Vector3.BACK,-turns[i]*.13),points[i]))

func map_position(at: Vector3) -> Vector2:
	return (Vector2(at.x,at.z)-map_center)*map_scale

func frame(m: float) -> Transform3D:
	var a := floori(m)
	return frames[posmod(a,frames.size())].interpolate_with(frames[posmod(a+1,frames.size())],m-a)

func turn_at(m: float) -> float:
	return turns[posmod(roundi(m), turns.size())]

# Both lanes use course metres for timing and the same curve for art,
# collision, pickup presentation and the follow camera.
func branch_m(m: float) -> float:
	return fposmod(m,length_m)-SPLIT[id]

func divided(m: float) -> bool:
	var s := branch_m(m)
	return s>=0 and s<SPAN

func fork_frame(m: float, right: bool) -> Transform3D:
	var base := frame(m)
	if not right: return base
	var s := branch_m(m)
	if s<=0 or s>=SPAN: return base
	var blend := smoothstep(0,34,s)*smoothstep(0,34,SPAN-s)
	var height: float = [-1.65,1.2,1.6,6.8][id]
	var result := base.translated_local(Vector3(6.8,height,0)*blend)
	# Align the wheels with the grade on the way up and back down.
	var t := minf(s,SPAN-s)/34.0
	if t<1:
		var slope := 6.0*t*(1-t)/34.0*(1 if s<SPAN*.5 else -1)
		result = result.rotated_local(Vector3.RIGHT,atan(slope*height))
	return result
