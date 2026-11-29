extends RefCounted
## Shared coping geometry for the editable pool baker and the skate controller.
const STEPS := 80
const HALF_WIDTH := 14.0
const HALF_LENGTH := 18.0

var _rim := PackedVector2Array()
var _angles := angles()

func _init() -> void:
	for angle in _angles:
		_rim.append(edge_at(angle))

static func angles() -> Array[float]:
	var points: Array[float] = []
	for i in STEPS:
		points.append(TAU * i / STEPS)
	for corner in [Vector2(HALF_WIDTH, HALF_LENGTH), Vector2(-HALF_WIDTH, HALF_LENGTH), Vector2(-HALF_WIDTH, -HALF_LENGTH), Vector2(HALF_WIDTH, -HALF_LENGTH)]:
		points.append(fposmod(corner.angle(), TAU))
	points.sort()
	return points

static func edge_at(angle: float) -> Vector2:
	var ray := Vector2(cos(angle), sin(angle))
	var notch := exp(-pow((ray.y - 0.13) / 0.30, 2.0)) * maxf(0.0, ray.x)
	var width := 10.5 * (1.0 - 0.26 * notch + 0.06 * sin(3.0 * angle))
	return Vector2(ray.x * width + 1.6 * ray.y, ray.y * (13.5 + 0.8 * cos(angle)))

static func entrance_at(angle: float) -> float:
	return smoothstep(0.78, 1.0, sin(angle))

func sample(point: Vector2) -> Dictionary:
	var nearest_distance := INF
	var nearest := Vector2.ZERO
	var angle := 0.0
	for i in _rim.size():
		var j := (i + 1) % _rim.size()
		var along := _rim[j] - _rim[i]
		if along.length_squared() < 0.000001:
			continue
		var t := clampf((point - _rim[i]).dot(along) / along.length_squared(), 0.0, 1.0)
		var projection := _rim[i] + along * t
		var d := point.distance_squared_to(projection)
		if d < nearest_distance:
			nearest_distance = d
			nearest = projection
			angle = lerpf(_angles[i], _angles[j] if j > 0 else TAU, t)
	# A central derivative gives continuous tangent turns across baked segments.
	var tangent := (edge_at(angle + 0.012) - edge_at(angle - 0.012)).normalized()
	var inward := Vector2(-tangent.y, tangent.x)
	return {"edge": nearest, "tangent": tangent, "inward": inward, "inset": (point - nearest).dot(inward), "entrance": entrance_at(angle)}
