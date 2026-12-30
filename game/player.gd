extends CharacterBody3D

const ARENA_WALK_SPEED := 5.5
const WORLD_WALK_SPEED := ARENA_WALK_SPEED * 1.5
const GRAVITY := 19.0
const JUMP_SPEED := 9.0
const STEP_HEIGHT := 0.41
const JUMP_GRACE := .11
var world_bounds := Vector2(18.0, 18.0)
var held: Dictionary = {}
var touch_motion := Vector2.ZERO
var gamepad_motion := Vector2.ZERO
var world_walk_scale := 1.0
var active := false
var _hide_seek_wait_neutral := false
var hide_seek_locked := false:
	set(value):
		if hide_seek_locked and not value:
			_hide_seek_wait_neutral = _hide_seek_digital_held()
		hide_seek_locked = value
var movement_locked := false:
	set(value):
		movement_locked = value
		if value:
			jump_buffer = 0.0
			_ground_grace = 0.0
var arena_movement := false
var jump_enabled := false
var jump_buffer := 0.0
var _ground_grace := 0.0
var shore_motion:=Vector3.ZERO
var _sand_goal:=Vector3.ZERO
var _sand_time:=0.
var trail_boundary := Callable()
var flight_horizontal := Callable()
var flight_step := Callable()
var flight_contact := Callable()

func request_jump() -> void:
	if (jump_enabled or arena_movement) and not movement_locked and not hide_seek_locked:
		jump_buffer = 0.13

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		held.clear()
		touch_motion = Vector2.ZERO
		gamepad_motion = Vector2.ZERO
		jump_buffer = 0.0
		_ground_grace = 0.0

func analog_motion() -> Vector2:
	return (touch_motion + gamepad_motion).limit_length()

func _hide_seek_digital_held() -> bool:
	return Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_D) or Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right") or Input.is_action_pressed("ui_up") or Input.is_action_pressed("ui_down")

# A confirmed near-shore swim keeps this same body and its input sources.
var shore_step: Callable

func finish_beach_step(goal:Vector3) -> void:
	_sand_goal=goal
	_sand_time=.65

func _physics_process(delta: float) -> void:
	if hide_seek_locked:
		velocity = Vector3.ZERO
		active = false
		return
	# The UI actions also contain controller axes, bypassing the active pad's
	# neutral gate and counting the same stick twice. Read keyboard keys directly.
	var motion := analog_motion()
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT) or held.has("left"):
		motion.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT) or held.has("right"):
		motion.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP) or held.has("up"):
		motion.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN) or held.has("down"):
		motion.y += 1.0
	if _hide_seek_wait_neutral:
		_hide_seek_wait_neutral = _hide_seek_digital_held()
		if _hide_seek_wait_neutral:
			motion = analog_motion()
	if movement_locked:
		motion = Vector2.ZERO
	motion = motion.limit_length()
	var horizontal := Vector3(motion.x, 0, motion.y).rotated(Vector3.UP, rotation.y) * (ARENA_WALK_SPEED if arena_movement else WORLD_WALK_SPEED*world_walk_scale)
	active = motion.length_squared() > 0.0
	if shore_step.is_valid():
		jump_buffer = 0.
		_ground_grace = 0.
		shore_step.call(delta, motion)
		return
	if _sand_time>0.:
		_sand_time-=delta
		var step:=(_sand_goal-global_position)*Vector3(1,0,1)
		if movement_locked or step.length()<.08 or motion.length_squared()>.04:
			_sand_time=0.
		else:
			horizontal=step.limit_length(3.1*delta)/delta
			active=true
	var vertical := -2.0
	if jump_enabled or arena_movement:
		var grounded := is_on_floor()
		vertical = -0.25 if grounded else velocity.y - GRAVITY * delta
		if movement_locked:
			_ground_grace = 0.0
		else:
			_ground_grace = JUMP_GRACE if grounded else maxf(0.0,_ground_grace-delta)
		if _ground_grace > 0.0 and jump_buffer > 0.0 and not movement_locked and not hide_seek_locked:
			vertical = JUMP_SPEED
			jump_buffer = 0.0
			_ground_grace = 0.0
		elif grounded and active and arena_movement:
			_try_step(horizontal * delta)
		jump_buffer = maxf(jump_buffer - delta, 0.0)
	if flight_step.is_valid():
		vertical = flight_step.call(delta,vertical)
	if flight_horizontal.is_valid(): horizontal = flight_horizontal.call(motion,horizontal)
	shore_motion=horizontal
	velocity = Vector3(horizontal.x, vertical, horizontal.z)
	var previous := position
	move_and_slide()
	if flight_contact.is_valid(): flight_contact.call(vertical)
	if trail_boundary.is_valid():
		position = trail_boundary.call(previous,position,world_bounds)
		return
	position.x = clampf(position.x, -world_bounds.x, world_bounds.x)
	position.z = clampf(position.z, -world_bounds.y, world_bounds.y)

func _try_step(motion: Vector3) -> void:
	# Only try when a short lip blocks grounded horizontal motion. Find a
	# walkable landing at the raised position before lifting the capsule.
	var obstruction := KinematicCollision3D.new()
	if not test_move(global_transform, motion, obstruction) or obstruction.get_normal().dot(Vector3.UP) >= cos(floor_max_angle):
		return
	var lift := Vector3.UP * STEP_HEIGHT
	if test_move(global_transform, lift):
		return
	var raised := global_transform.translated(lift)
	if test_move(raised, motion):
		return
	var landing := KinematicCollision3D.new()
	if not test_move(raised.translated(motion), Vector3.DOWN * STEP_HEIGHT, landing):
		return
	var height := STEP_HEIGHT + landing.get_travel().y
	if height > 0.02 and landing.get_normal().dot(Vector3.UP) >= cos(floor_max_angle):
		global_position.y += height + 0.008
