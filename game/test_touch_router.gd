
extends SceneTree
const ROUTER=preload("res://game/touch_router.gd")
class TestPlayer extends CharacterBody3D:
	var touch_motion := Vector2.ZERO
var router := ROUTER.new()
var actions: Dictionary = {}
const STICK = preload("res://game/movement_thumbstick.gd")
func _initialize() -> void:
	call_deferred("_run")
func tap(index: int, point: Vector2, down: bool = true, blocked: bool = false, canceled: bool = false) -> bool:
	var ev := InputEventScreenTouch.new()
	ev.index=index
	ev.position=point
	ev.pressed=down
	ev.canceled=canceled
	return router.route(ev,blocked)
func drag(index: int, delta: Vector2, blocked: bool = false) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index=index
	ev.position=Vector2(700,360)+delta
	router.route(ev,blocked)
func emulated(point: Vector2, down: bool, blocked: bool) -> bool:
	var ev:=InputEventMouseButton.new()
	ev.device=-1
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.position=point
	ev.pressed=down
	return router.route(ev,blocked)
func count_action(label: String) -> void:
	actions[label]=actions.get(label,0)+1
func _run() -> void:
	var hud := CanvasLayer.new()
	root.add_child(hud)
	var player := TestPlayer.new()
	root.add_child(player)
	var move := STICK.new()
	var look := STICK.new()
	for stick in [move,look]:
		hud.add_child(stick)
		stick.size = Vector2(120,120)
	move.position=Vector2(0,420)
	look.position=Vector2(640,300)
	var controls: Dictionary = {}
	for label: String in ["Jump","E","Cast","Put Away","Multiplayer"]:
		var button := Button.new()
		button.text=label
		button.position=Vector2(850,50+60*controls.size())
		button.size=Vector2(130,45)
		hud.add_child(button)
		button.pressed.connect(func(): count_action(label))
		controls[label]=button
	router.configure(hud,player,controls.Jump,func(): count_action("Jump"),move,look)
	# Camera remains owned by one world finger while a pad finger moves, independently.
	assert(tap(1,Vector2(52,440)))
	assert(player.touch_motion.y < -.9)
	assert(tap(2,Vector2(700,360)))
	drag(2,Vector2(100,0))
	assert(router.look_motion == Vector2.RIGHT)
	assert(tap(3,Vector2(52,440)))
	assert(tap(3,Vector2(52,440),false))
	assert(player.touch_motion.y < -.9,"movement stays with the original finger")
	assert(tap(1,Vector2(52,440),false))
	assert(player.touch_motion.is_zero_approx())
	# HUD taps start on the right side without hijacking either current or later look.
	for label: String in controls:
		var point: Vector2 = controls[label].position+Vector2(10,10)
		assert(emulated(point,true,false))
		assert(tap(7,point))
		drag(7,Vector2(60,0))
		assert(tap(7,point,false))
		assert(emulated(point,false,false),"consume synthetic release after a HUD tap")
		assert(actions[label]==1)
	assert(router.look_motion == Vector2.RIGHT)
	drag(2,Vector2(100,0))
	assert(is_equal_approx(router.look_motion.x,1.0))
	# Releasing outside, a cancelled touch, and modal touches must not fire world commands.
	var p2: Vector2 = controls.E.position+Vector2(10,10)
	assert(tap(6,p2));assert(tap(6,Vector2(600,60),false))
	assert(tap(6,p2));assert(tap(6,p2,false,false,true))
	assert(not tap(6,p2,true,true))
	assert(not emulated(p2,true,true));assert(not emulated(p2,false,true))
	assert(actions.E==1)
	assert(emulated(p2,true,false))
	assert(emulated(p2,false,true),"modal consumes a reserved synthetic release")
	router.reset()
	drag(2,Vector2(100,0))
	assert(router.look_motion.is_zero_approx())
	assert(tap(8,Vector2(700,360)))
	drag(8,Vector2(100,0))
	assert(router.look_motion == Vector2.RIGHT)
	assert(tap(4,Vector2(52,440)))
	router.reset()
	assert(player.touch_motion.is_zero_approx() and router.look_motion.is_zero_approx())
	var desktop:=InputEventMouseButton.new()
	desktop.device=0
	desktop.button_index=MOUSE_BUTTON_LEFT
	desktop.pressed=true
	assert(not router.route(desktop,false))
	print("PASS touch ownership: Jump/E/Cast/Put Away/Multiplayer, duplicate suppression, multiple move/look fingers, cancel/modal/reset, desktop pass-through")
	quit()

