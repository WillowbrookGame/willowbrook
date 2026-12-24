extends RefCounted
## Shared timetable; see bank_elevator.mjs for browser parity.
const RIDE_MS := 4800
const STOP_XZ := [Vector2(-48.852857, -47.08), Vector2(-51.702857, -47.08)]
const CABIN_XZ := Vector2(-49.952857, -48.129004)
const STOP_Y := [0.08, 12.11]
var _from := 0
var _to := 0
var _end := 0
var _serial := 0
var _rider := 0
var _doors_requested := false

func request(floor_id: int, board: bool, rider: int, now: int) -> bool:
	if floor_id not in [0, 1] or now < _end:
		return false
	if board and (_to != floor_id or not _doors_requested):
		return false
	_from = _to
	_to = 1 - floor_id if board else floor_id
	_rider = rider if board else 0
	_serial += 1
	_end = now + (RIDE_MS if _from != _to else 0)
	_doors_requested = true
	return true

func snapshot(viewer: int, now: int) -> Array:
	var left := clampi(_end - now, 0, RIDE_MS)
	return [_from, _to, left, _serial, _rider != 0 and _rider == viewer, _to if left == 0 and _doors_requested else -1]

static func at_stop(point: Vector3, floor_id: int, board: bool) -> bool:
	if floor_id not in [0, 1]:
		return false
	var pos := Vector2(point.x, point.z)
	return absf(point.y - STOP_Y[floor_id]) < 0.8 and (pos.distance_to(CABIN_XZ) <= 0.92 if board else pos.distance_to(STOP_XZ[floor_id]) <= 1.8)

# JSON decodes floor numbers as floats. Array membership against integer
# literals rejects those values, dropping the entire Town snapshot.
static func _whole(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and value >= minimum and value <= maximum and value == floorf(value)

static func valid(row: Variant) -> bool:
	if not row is Array or row.size() != 6:
		return false
	return (_whole(row[0], 0, 1) and _whole(row[1], 0, 1)
		and _whole(row[2], 0, RIDE_MS) and _whole(row[3], 0, 2147483647)
		and row[4] is bool and _whole(row[5], -1, 1))
