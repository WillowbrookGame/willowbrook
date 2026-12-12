extends SceneTree

const ROUTES = preload("res://game/town_routes.gd")

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("willowbrook_separate_profile",true)
	var town := load("res://game/town.tscn").instantiate() as Node3D
	root.add_child(town)
	current_scene = town
	await physics_frame
	await physics_frame
	var state: Dictionary = town.profile_snapshot()
	state["stars"] = 150
	assert(town.profile_commit(state))
	var cars: Node = town.vehicles
	for side in [-1.0,1.0]:
		var at := ROUTES.WILLOW_WHEELS_DEALER + Vector3(side*2.2,0,0)
		assert(Vector2(at.x-ROUTES.WILLOW_WHEELS.x,at.z-ROUTES.WILLOW_WHEELS.z).length()>2.9)
		town.player.global_position = at
		assert(town.town_progress.conversation_id() == "car_lot")
		assert(town.town_progress.talk() and cars.is_modal_open())
		cars.purchase.pressed.emit()
		assert(cars.owned_car != null and not cars.is_modal_open())
	assert(int(town.profile_snapshot().stars) == 60)
	town.player.global_position = ROUTES.WILLOW_WHEELS
	assert(cars.interact())
	town.player.global_position = Vector3(19,0.05,3)
	cars.purchase.pressed.emit()
	assert(int(town.profile_snapshot().stars) == 60 and cars._saved_feedback.visible)
	print("Willow Wheels: buy and upgrade work from either side of the dealer; out-of-range purchase is rejected.")
	quit()
