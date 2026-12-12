extends Node3D
## A free-flight scavenger hunt. Touch the stars in any order, refuel on
## the ground as needed, then make a soft landing to finish the circuit.
const COURSE := preload("res://game/jetpack/course.gd")
const STAR := preload("res://game/jetpack/art/academy-star.glb")
const TARGETS := [COURSE.PAD_A + Vector3.UP*4.5, COURSE.PAD_B + Vector3.UP*7.5,
		COURSE.DISTANT + Vector3.UP*5.5]
const RADIUS := 1.64

var count := 0
var nearest := -1
var complete := false
var stars: Array[Node3D] = []

func _ready() -> void:
	for at: Vector3 in TARGETS:
		var star := STAR.instantiate() as Node3D
		add_child(star)
		star.position = at
		stars.append(star)
	hide()

func launch() -> void:
	if complete:
		count = 0
		complete = false
		for star in stars: star.show()
	show()

func update_flight(feet: Vector3, camera_yaw: float, landed: bool) -> bool:
	var before := count
	var closest := INF
	nearest = -1
	for i in stars.size():
		var star := stars[i]
		if not star.visible: continue
		star.rotation.y = camera_yaw
		var d := star.position.distance_squared_to(feet + Vector3.UP*.8)
		if d <= RADIUS*RADIUS:
			star.hide()
			count += 1
		elif d < closest:
			closest = d
			nearest = i
	complete = landed and count == stars.size()
	return count != before or complete
