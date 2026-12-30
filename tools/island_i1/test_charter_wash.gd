extends SceneTree
## Headless, in the connected preview stage. No network or persistent profiles.
class Water extends Node3D:
	var caverns := {"current": -1}
	var diver := {"position": Vector3(0,-2,0)}
	var art: Node3D
	var wash := 0.
	var point := Vector3.ZERO
	var heading := 0.

	func charter_wake(at: Vector3, yaw: float, strength: float) -> void:
		wash = strength
		point = at
		heading = yaw

func _init() -> void:
	call_deferred("_check")

func _check() -> void:
	var water := Water.new()
	water.art = water
	root.add_child(water)
	var boat = load("res://connected_voyage.gd").CharterView.new()
	water.add_child(boat)
	boat.push(1,{"id":1,"x":0.,"z":0.,"yaw":PI/2})
	boat._process(.01)
	assert(not boat.motor and not water.wash)
	boat.push(7,{"id":1,"x":1.,"z":0.,"yaw":PI/2})
	boat.display_tick=3.
	boat._process(.025)
	assert(boat.motor.playing and water.wash>0. and water.point==boat.position)
	assert(is_equal_approx(water.heading,PI/2))
	for depth in [2.,6.,10.]:
		water.diver.position.y=-depth
		boat._effects(water,10.,.3)
		assert(is_equal_approx(water.wash,(10.-depth)/8.))
	assert(not boat.motor.playing)
	water.diver.position.y=-2.
	boat._process(.01)
	assert(boat.motor.playing)
	water.caverns.current=1
	boat._process(.01)
	assert(not boat.visible and not water.wash and not boat.motor.playing)
	water.caverns.current=-1
	boat._process(.01)
	assert(boat.motor.playing)
	boat.push(13,{"id":2,"x":8.,"z":1.,"yaw":0.})
	boat._process(.01)
	assert(not boat.motor.playing and not water.wash)
	boat.push(19,{"id":2,"x":8.,"z":2.,"yaw":0.})
	boat.display_tick=14.
	boat._process(.01)
	assert(boat.motor.playing)
	boat.last_ms-=700
	boat._process(.01)
	assert(not boat.visible and not boat.motor.playing and not water.wash)
	water.free()
	await create_timer(.35).timeout
	print("PASS hull, heading, depth fade, cave cover, replacement, stale feed and cleanup")
	quit()
