extends RefCounted
## Small cosmetic snapshot shared by Town and the park. Never restores inventory
## or creates an interactive object on a receiving peer.
const RIDER := preload("res://game/skatepark/skate_rider.gd")
const BOARD := preload("res://game/skatepark/board/starter_skateboard.tscn")
const MOTION := preload("res://game/skatepark/skate_motion.gd")
const AIR := preload("res://game/skatepark/skate_air_tricks.gd")

static func _pack(value: Vector3) -> Array:
	return [value.x, value.y, value.z]

static func _unpack(value: Array) -> Vector3:
	return Vector3(value[0], value[1], value[2])

static func _range(value: Variant, low: float, high: float) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and value >= low and value <= high

static func _vec(value: Variant, limit: float) -> bool:
	return value is Array and value.size() == 3 and _range(value[0], -limit, limit) and _range(value[1], -limit, limit) and _range(value[2], -limit, limit)

static func valid(value: Variant, mainland := false) -> bool:
	if not value is Dictionary or value.size() > 14 or not _vec(value.get("rot"), PI + 0.000001):
		return false
	if value.get("mode") == "dropped":
		if value.size()!=3 or not _vec(value.get("at"), 2080.0 if mainland else 240.0): return false
		if mainland:
			return _range(value.at[0],-2080,720) and _range(value.at[1],-10,80) and _range(value.at[2],-1312,410)
		return _range(value.at[1], -10.0, 25.0)
	if value.get("mode") != "riding" or value.size() != 14 or not _vec(value.get("at"), 3.0) or not _vec(value.get("deck"), PI + 0.000001):
		return false
	for key in ["push","air","switched","grind"]:
		if not value.get(key) is bool:
			return false
	var trick: Variant = value.get("trick")
	return _range(trick,0,AIR.Trick.MELON) and floorf(float(trick)) == float(trick) \
		and _range(value.get("weight"),0,1) and _range(value.get("invert"),0,1) \
		and _range(value.get("speed"),0,40) and _range(value.get("steer"),-1,1) and _range(value.get("balance"),-1,1)

static func capture(player: CharacterBody3D, rider: RIDER, motion: MOTION, riding: bool, dropped: RigidBody3D, mainland := false) -> Dictionary:
	if is_instance_valid(dropped) and not dropped.is_queued_for_deletion():
		var data := {"mode":"dropped", "at":_pack(dropped.global_position),
			"rot":_pack(dropped.global_basis.orthonormalized().get_euler())}
		return data if valid(data, mainland) else {}
	if not riding or not is_instance_valid(rider):
		return {}
	var grind := is_instance_valid(motion.grind.rail)
	var air := not player.is_on_floor() or grind or motion.trick_air
	var data := {"mode":"riding", "at":_pack(rider.global_position - player.global_position),
		"rot":_pack(rider.global_basis.orthonormalized().get_euler()),
		"deck":_pack(rider._board.basis.orthonormalized().get_euler()),
		"trick":int(motion.air_tricks.active), "weight":motion.air_tricks.pose_weight(),
		"invert":motion.invert.pose_weight(), "speed":clampf(motion.speed,0,40),
		"steer":clampf(motion.steer,-1,1), "balance":clampf(motion.grind.balance,-1,1),
		"push":motion.pushing and not air, "air":air, "switched":motion.switch_stance, "grind":grind}
	return data if valid(data) else {}

static func _without_shadows(node: Node3D) -> void:
	for mesh: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func draw(view: Dictionary, data: Dictionary, target: Vector3, delta: float) -> bool:
	var root: Node3D = view.node
	var mode: String = data.get("mode","")
	var rider: RIDER = view.get("skateRider")
	if mode == "riding":
		if not is_instance_valid(rider):
			rider = RIDER.new()
			rider.avatar_id = view.get("character", "male-a")
			rider.style = view.get("style", "-----")
			rider.name = "RemoteSkateRider"
			root.add_child(rider)
			rider.hide()
			_without_shadows(rider)
			view.skateRider = rider
		var attitude := Basis.from_euler(_unpack(data.rot))
		var deck := Basis.from_euler(_unpack(data.deck))
		var travel := (target - root.global_position).slide(Vector3.UP)
		var offset := _unpack(data.at)
		var heading := atan2(attitude.z.x,attitude.z.z)
		if not rider.visible:
			rider.global_basis = attitude
		rider.show()
		rider.present(delta,heading,Vector3.UP,offset.y,data.speed,data.steer,data.push,data.air,
			attitude,true,data.switched,deck,data.weight,int(data.trick),travel,data.grind,data.balance)
		rider.global_position = root.global_position + offset
		if data.invert > 0.0:
			rider.pose_invert_arm(data.invert)
	elif is_instance_valid(rider):
		rider.hide()
	var dropped: Node3D = view.get("skateDrop")
	if mode == "dropped":
		var location := _unpack(data.at)
		var rotation := Basis.from_euler(_unpack(data.rot))
		if not is_instance_valid(dropped):
			dropped = Node3D.new()
			dropped.name = "RemoteDroppedBoard"
			root.add_child(dropped)
			dropped.top_level = true
			var visual := BOARD.instantiate() as Node3D
			visual.scale = Vector3.ONE * RIDER.BOARD_SCALE
			visual.position.y = -0.07
			dropped.add_child(visual)
			_without_shadows(dropped)
			dropped.global_transform = Transform3D(rotation, location)
			view.skateDrop = dropped
		else:
			var alpha := 1.0 - exp(-20.0 * delta)
			dropped.global_position = dropped.global_position.lerp(location, alpha) if dropped.global_position.distance_to(location) < 5.0 else location
			dropped.global_basis = dropped.global_basis.orthonormalized().slerp(rotation, alpha)
	elif is_instance_valid(dropped):
		dropped.queue_free()
		view.erase("skateDrop")
	return mode == "riding"
