extends SceneTree
const BOARD := preload("res://game/skatepark/board/starter_skateboard.tscn")
const DECK := preload("res://game/skatepark/board/deck_pickup.tscn")
const TRUCKS := preload("res://game/skatepark/board/trucks_pickup.tscn")
const WHEELS := preload("res://game/skatepark/board/wheels_pickup.tscn")
const DISPLAY := preload("res://game/skatepark/board/board_workbench_display.tscn")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var board := BOARD.instantiate() as Node3D
	root.add_child(board)
	var total := _bounds(board)
	_check(absf(total.position.y) < 0.002, "Board origin is at wheel-contact height")
	_check(total.size.z > 0.90 and total.size.z < 1.0, "Deck is just under a meter long")
	_check(total.size.x > 0.25 and total.size.x < 0.29, "Board width matches the deck and wheel track")
	for end: String in ["Front", "Rear"]:
		var truck := board.get_node(end + "Truck") as Node3D
		for side: String in ["Left", "Right"]:
			var wheel := board.get_node(end + side + "Wheel") as Node3D
			_check(is_equal_approx(wheel.position.y, truck.position.y) and is_equal_approx(wheel.position.z, truck.position.z), "Wheel pivots line up with their truck axle")
	_check((board.get_node("Nose") as Marker3D).position.z < -0.4, "Nose is toward -Z")
	for entry: Array in [[DECK, 1], [TRUCKS, 2], [WHEELS, 4]]:
		var pickup: Node3D = entry[0].instantiate()
		root.add_child(pickup)
		_check(pickup.get_child_count() == entry[1], "Pickup contains the requested number of pieces")
		_check(absf(_bounds(pickup).position.y) < 0.003, "Pickup sits on the placement surface")
		pickup.queue_free()
	var display := DISPLAY.instantiate() as Node3D
	root.add_child(display)
	var display_bounds := _bounds(display)
	_check(display_bounds.position.x > -0.925 and display_bounds.end.x < 0.925 and display_bounds.position.z > -0.41 and display_bounds.end.z < 0.41, "All four visuals fit on the workbench")
	board.queue_free()
	display.queue_free()
	await process_frame
	if failures == 0:
		print("STARTER_SKATEBOARD_ASSETS_PASSED")
	quit(0 if failures == 0 else 1)

func _bounds(model: Node3D) -> AABB:
	var found := false
	var result := AABB()
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		var box := model.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		result = result.merge(box) if found else box
		found = true
	return result

func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)
