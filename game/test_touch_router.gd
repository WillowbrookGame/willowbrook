extends SceneTree
const ROUTER := preload("res://game/touch_router.gd")

class TestPlayer extends CharacterBody3D:
	var touch_motion := Vector2.ZERO

class TestStick extends Control:
	func contains_point(point: Vector2) -> bool: return get_global_rect().has_point(point)
	func aim_at(point: Vector2) -> Vector2:
		return ((point-get_global_rect().get_center())/30.0).limit_length()
	func recenter() -> void: pass

var router := ROUTER.new()
var actions := {}

func _initialize() -> void:
	_run.call_deferred()

func tap(index: int, point: Vector2, down := true, blocked := false, canceled := false) -> bool:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = point
	ev.pressed = down
	ev.canceled = canceled
	return router.route(ev,blocked)

func drag(index: int, point: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = point
	router.route(ev,false)

func emulate(point: Vector2, down: bool, blocked: bool) -> bool:
	var ev := InputEventMouseButton.new()
	ev.device = -1
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = point
	ev.pressed = down
	return router.route(ev,blocked)

func count(label: String) -> void: actions[label] = actions.get(label,0)+1

func _run() -> void:
	var hud := CanvasLayer.new()
	root.add_child(hud)
	var player := TestPlayer.new()
	root.add_child(player)
	var stick := TestStick.new()
	stick.position = Vector2(30,350)
	stick.size = Vector2(100,100)
	hud.add_child(stick)
	var look := TestStick.new()
	look.position = Vector2(650,350)
	look.size = Vector2(100,100)
	hud.add_child(look)
	var controls := {}
	for title in ["Jump","E","Cast","Put Away","Multiplayer"]:
		var b := Button.new()
		b.text = title
		b.position = Vector2(850,50+60*controls.size())
		b.size = Vector2(130,45)
		hud.add_child(b)
		b.pressed.connect(count.bind(title))
		controls[title] = b
	router.configure(hud,player,controls.Jump,count.bind("Jump"),stick,look)
	assert(tap(1,Vector2(80,370)) and player.touch_motion.y < -.8)
	assert(tap(2,Vector2(700,400)))
	drag(2,Vector2(715,400))
	assert(is_equal_approx(router.look_motion.x,.5))
	assert(tap(3,Vector2(100,400)))
	assert(tap(1,Vector2(80,370),false))
	assert(player.touch_motion == Vector2.ZERO)
	assert(tap(3,Vector2(100,400),false))
	for title: String in controls:
		var point: Vector2 = controls[title].position+Vector2(10,10)
		assert(emulate(point,true,false) and tap(7,point))
		if title == "Jump": assert(router.jump_held and actions.Jump == 1)
		drag(7,Vector2(60,0))
		assert(tap(7,point,false) and not router.jump_held)
		assert(emulate(point,false,true),"consume synthetic release even when a command opens a modal")
		assert(actions[title] == 1)
	var j: Vector2 = controls.Jump.position+Vector2(8,8)
	assert(tap(4,j) and router.jump_held)
	assert(tap(5,j) and actions.Jump == 2)
	assert(tap(5,j,false) and router.jump_held)
	assert(tap(4,j,false,false,true) and not router.jump_held)
	assert(tap(4,j) and router.jump_held)
	router.reset()
	assert(not router.jump_held and router.look_motion == Vector2.ZERO and player.touch_motion == Vector2.ZERO)
	assert(tap(4,j,false,true),"old boost release cannot activate a modal")
	var exit_point: Vector2 = controls.E.position+Vector2(10,10)
	assert(tap(6,exit_point) and tap(6,Vector2(600,60),false))
	assert(tap(6,exit_point) and tap(6,exit_point,false,false,true))
	assert(not tap(6,exit_point,true,true))
	assert(not emulate(exit_point,true,true) and not emulate(exit_point,false,true))
	assert(actions.E == 1)
	var desktop := InputEventMouseButton.new()
	desktop.button_index = MOUSE_BUTTON_LEFT
	desktop.pressed = true
	assert(not router.route(desktop,false))
	print("PASS touch routing: boost hold, release and cancel, independent sticks, buttons and synthetic ownership")
	quit()
