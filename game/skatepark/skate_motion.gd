extends RefCounted
## Arcade movement for the standalone preview. CharacterBody3D owns collisions.
const MAX_SPEED := 13.0
const PUSH_ACCEL := 7.7
const BRAKE_ACCEL := 16.0
const ROLL_DRAG := 1.15
const GRAVITY := 19.0
const OLLIE_SPEED := 6.4
var heading := 0.0
var speed := 0.0
var steer := 0.0
var pushing := false
var ollie_buffer := 0.0

func begin(yaw: float) -> void:
	heading = yaw
	speed = 0.0
	steer = 0.0
	pushing = false
	ollie_buffer = 0.0

func ollie() -> void:
	ollie_buffer = 0.14

func step(body: CharacterBody3D, delta: float, command: Vector2) -> float:
	var grounded := body.is_on_floor()
	var old_heading := heading
	steer = move_toward(steer, command.x, 7.5 * delta)
	pushing = grounded and command.y < -0.15 and speed < MAX_SPEED - 0.2
	var yaw_rate := lerpf(1.85, 0.90, clampf(speed / MAX_SPEED, 0.0, 1.0))
	heading = wrapf(heading - steer * yaw_rate * delta * (1.0 if grounded else 0.65), -PI, PI)
	var forward := Vector3.FORWARD.rotated(Vector3.UP, heading)
	var vertical := body.velocity.y - GRAVITY * delta
	if grounded:
		var normal := body.get_floor_normal()
		var tangent := forward.slide(normal).normalized()
		var grade_accel := -8.0 * tangent.y if speed > 0.4 or pushing else 0.0
		if command.y > 0.1:
			speed = move_toward(speed, 0.0, BRAKE_ACCEL * delta)
		elif pushing:
			speed = clampf(speed + (PUSH_ACCEL * -command.y + grade_accel) * delta, 0.0, MAX_SPEED)
		else:
			speed = clampf(speed + (grade_accel - ROLL_DRAG) * delta, 0.0, MAX_SPEED)
		vertical = 0.0
		if ollie_buffer > 0.0:
			vertical = OLLIE_SPEED + maxf(0.0, tangent.y * speed * 0.4)
			ollie_buffer = 0.0
	ollie_buffer = maxf(0.0, ollie_buffer - delta)
	body.velocity = forward * speed + Vector3.UP * vertical
	body.move_and_slide()
	# Do not keep driving into a wall at full speed. Floor contacts remain coastable.
	if body.is_on_wall() and speed > 0.1:
		var along_wall := forward.slide(body.get_wall_normal()).length()
		speed *= clampf(along_wall, 0.14, 1.0)
	return angle_difference(old_heading, heading)
