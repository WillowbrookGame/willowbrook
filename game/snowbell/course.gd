extends RefCounted
## Arc-length sampled centre line. Everything from the kerbs to the chase camera
## uses the same banked frames. Forward is local -Z, right is +X.
const HALF := 7.0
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
var points := PackedVector3Array()
var turns := PackedFloat32Array()
var frames: Array[Transform3D] = []
var length_m := 0.0

func _init() -> void:
	var previous: Vector3 = ROUTE[0]
	var travelled := 0.0
	for i in ROUTE.size():
		for j in range(1, 41):
			var next: Vector3 = ROUTE[i].cubic_interpolate(ROUTE[(i+1)%ROUTE.size()],
					ROUTE[i-1], ROUTE[(i+2)%ROUTE.size()], j/40.0)
			var span := previous.distance_to(next)
			while points.size() < travelled + span:
				points.append(previous.lerp(next, (points.size()-travelled)/span))
			travelled += span
			previous = next
	length_m = points.size()
	for i in points.size():
		var before := points[i] - points[i-7]
		var ahead := points[(i+7)%points.size()] - points[i]
		var turn := -before.signed_angle_to(ahead, Vector3.UP)
		turns.append(clampf(turn*3.4,-1,1))
		var heading := Basis.looking_at(before+ahead)
		frames.append(Transform3D(heading * Basis(Vector3.BACK,-turns[i]*.13),points[i]))

func frame(m: float) -> Transform3D:
	var a := floori(m)
	return frames[posmod(a,frames.size())].interpolate_with(frames[posmod(a+1,frames.size())],m-a)

func turn_at(m: float) -> float:
	return turns[posmod(roundi(m), turns.size())]
