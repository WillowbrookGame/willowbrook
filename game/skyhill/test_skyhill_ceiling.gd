extends SceneTree
const SKYHILL := preload("res://game/skyhill/skyhill.tscn")
const MODEL := preload("res://game/skyhill/flight_model.gd")
const DT := 1.0 / 60.0
var errors := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		errors += 1

func run() -> void:
	var scene = SKYHILL.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	await physics_frame
	var cap: float = scene.FLIGHT_CEILING
	check(cap == 87.0, "Flight ceiling is 87 m")
	var flight = MODEL.new()
	flight.reset(Vector3(0, 86.8, 0), 0.0)
	for i in 120:
		flight.advance(DT, 0.4, 1.0, INF, 1.0, 0.0, cap)
		check(flight.position.y <= cap, "Continuous rising air must not cross the ceiling")
	check(is_equal_approx(flight.position.y, cap) and flight.climb == 0.0, "Rising air levels out without bouncing")
	check(absf(flight.heading) > 0.25 and absf(flight.position.z) > 12.0, "Steering and forward travel still work")
	flight.advance(DT, 0.0, 0.0, INF, -1.0, 0.0, cap)
	check(flight.position.y < cap and flight.climb < 0.0, "The player can immediately descend")
	scene._launch()
	scene.flight.position.y = cap
	check(scene._inside_flight_boundary(scene.flight.position), "The ceiling isn't an out-of-bounds return")
	scene.step_flight(DT, 0.0, -1.0)
	check(scene.state == scene.State.FLYING and scene.flight.position.y < cap, "Real scene remains airborne at the ceiling")
	check(not scene._inside_flight_boundary(Vector3(99999.0, cap, 0)), "The horizontal flight bounds still apply")
	if errors == 0:
		print("PASS: soft 87 m ceiling, continuing movement, descent and real flight bounds")
	quit(errors)
