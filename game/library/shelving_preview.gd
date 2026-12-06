extends Node3D
## A three-book cart replaces the timed route in native and supported account play.
const RETURN_CART := preload("res://game/library/shelving_art/returns-cart.glb")
const BOOK_ART := [
	preload("res://game/library/shelving_art/stories-book.glb"),
	preload("res://game/library/shelving_art/nature-book.glb")
]
const NAMES := ["Stories","Nature"]
const TINTS := [Color("#a34f49"),Color("#357392")]
const CART := Vector3(-2.8,.025,4.15)
const CASES := [Vector3(-3.8,0,-6.3),Vector3(3.8,0,-6.3)]
const SEQUENCES := [[0,1,0],[1,0,1],[0,0,1],[1,1,0]]
const BADGES := [preload("res://game/library/shelving_art/story-badge.svg"),preload("res://game/library/shelving_art/nature-badge.svg")]
const OFFSETS := [-.29,0.0,.29]

const HAND := Vector3(-.222,0,.012)
const CARRY_GRIP := Vector3(-.233,.38,.125)
const BOOK_GRIP := Vector3(-.102,.225,.033)
const SHELF_TOP := 1.099
const PICKUP_TIME := .66
const SHELF_TIME := .78

var account: Node
var _request_id := ""
var _pending := ""
var _reply_due := 0
var room: Node3D
var player: CharacterBody3D
var host: Node3D
var cart_books: Array[Node3D] = []
var placed_books: Array[Node3D] = []
var case_tags: Array[Label3D] = []
var progress_tag: Label3D
var category := -1
var count := 0
var batch := 0
var carried: Node3D
var animating := false
var carried_from := Transform3D.IDENTITY
var _shelf_target := Vector3.ZERO
var _shelf_entry := Vector3.ZERO
var _shelf_model: Node3D
var _target_slot := Vector2i.ZERO
var _shelved := {}
var _motion := ""
var _shelf_feedback := ""
var _elapsed := 0.0
var _stand := Vector3.ZERO
var _face := Vector3.ZERO
var _face_owned := false
var _progress: Label
var _rig: Skeleton3D
var _avatar: Node3D
var _carrying_arm := -1

func setup(owner_room: Node3D, session: Node = null) -> void:
	account = session
	if account != null: account.library_reply.connect(_on_reply)
	room = owner_room
	player = room.player
	host = room.host
	var cart: Node3D = RETURN_CART.instantiate()
	cart.name = "ReturnCart"
	cart.position = CART
	add_child(cart)
	var solid := StaticBody3D.new()
	solid.name = "SolidBody"
	solid.collision_layer = 3
	solid.collision_mask = 0
	solid.position = Vector3(0,.43,0)
	cart.add_child(solid)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.04,.86,.64)
	collider.shape = shape
	solid.add_child(collider)
	progress_tag = _tag("RETURN CART",CART+Vector3(0,.75,.334),Color("#476c5a"))
	case_tags.append(_tag("STORIES",CASES[0]+Vector3(0,2.55,.56),TINTS[0],0))
	case_tags.append(_tag("NATURE",CASES[1]+Vector3(0,2.55,.56),TINTS[1],1))
	_progress = Label.new()
	_progress.name = "ShelvingStatus"
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.position = Vector2(18,151)
	_progress.add_theme_font_size_override("font_size",17)
	_progress.add_theme_color_override("font_outline_color",Color("#302d29"))
	_progress.add_theme_constant_override("outline_size",6)
	room.hud.add_child(_progress)
	for prefix in ["Left","Right"]:
		var bookcase := room.art.get_node(prefix+"BackBookcase") as Node3D
		for i in range(11,15):
			(bookcase.get_node(prefix+"Book"+str(i)) as Node3D).hide()
	_fill_cart()

func _tag(words: String, at: Vector3, color: Color, badge := -1) -> Label3D:
	var board := MeshInstance3D.new()
	var plate := BoxMesh.new()
	plate.size = Vector3(1.30,.24,.045) if badge >= 0 else Vector3(.94,.17,.04)
	board.mesh = plate
	var matte := StandardMaterial3D.new()
	matte.albedo_color = color
	matte.roughness = .86
	board.material_override = matte
	board.position = at
	add_child(board)
	var label := Label3D.new()
	label.text = words
	label.position = Vector3(0,0,.026)
	label.modulate = Color("#fff1d2")
	label.outline_size = 5
	label.font_size = 59
	label.pixel_size = .0030 if badge >= 0 else .0020
	if badge >= 0:
		label.position.x = .11
		var mark := Sprite3D.new()
		mark.texture = BADGES[badge]
		mark.pixel_size = .00175
		mark.position = Vector3(-.50,0,.029)
		board.add_child(mark)
	board.add_child(label)
	return label

func _book(kind: int) -> Node3D:
	var model: Node3D = BOOK_ART[kind].instantiate()
	add_child(model)
	var spine_badge := Sprite3D.new()
	spine_badge.texture = BADGES[kind]
	spine_badge.pixel_size = .0008
	spine_badge.rotation.y = -PI/2
	spine_badge.position = Vector3(-.151,.191,0)
	model.add_child(spine_badge)
	return model

func _fill_cart() -> void:
	_request_id = ""
	for book in cart_books:
		if is_instance_valid(book): book.queue_free()
	cart_books.clear()
	for i in 3:
		var book := _book(SEQUENCES[batch%SEQUENCES.size()][i])
		book.position = CART+Vector3(OFFSETS[i],.887,-.19)
		book.rotation = Vector3(PI/2,0,0)
		cart_books.append(book)
	_refresh()

func _hired() -> bool:
	return room._memberships().has("library")

func _near(at: Vector3, radius: float) -> bool:
	return absf(player.position.y) < .75 and Vector2(player.position.x-at.x,player.position.z-at.z).length() < radius

func _shelf_near() -> int:
	for i in CASES.size():
		if player.position.z > CASES[i].z+.50 and _near(CASES[i]+Vector3(0,0,1.72),1.50):
			return i
	return -1

func prompt() -> String:
	if animating or not _pending.is_empty() or not _hired(): return ""
	if category < 0 and _near(CART,1.75): return "Pick up a return"
	var shelf := _shelf_near()
	if category >= 0 and shelf >= 0: return "Shelve at "+NAMES[shelf]
	return ""

func interact() -> bool:
	if prompt().is_empty(): return false
	if category < 0:
		if account != null:
			_request("pick")
		else:
			_pick_up()
	else:
		var shelf := _shelf_near()
		if shelf != category:
			room.feedback("This one belongs on the %s shelf." % NAMES[category])
			return true
		if account != null:
			_request("shelve",shelf)
		elif count == 2:
			var p: Dictionary = host.profile.snapshot()
			var reward: int = host.profile.work_reward("library")
			var earned := mini(reward,host.profile.MAX_STARS-int(p.stars))
			p.stars += earned
			p.work_completed["library"] = float(Time.get_unix_time_from_system())
			if not host.profile.commit(p):
				room.feedback("Could not save your Stars. Try shelving this book again.")
				return true
			_place_book(shelf,earned)
		else:
			_place_book(shelf,0)
	_refresh()
	return true

func _request(op: String, shelf := -1) -> void:
	if _request_id.is_empty(): _request_id = Crypto.new().generate_random_bytes(12).hex_encode()
	var details := {"request":_request_id,"index":count,"pattern":batch%SEQUENCES.size()}
	if shelf>=0: details["shelf"] = shelf
	_pending = op
	_reply_due = Time.get_ticks_msec()+4500
	host.set_zone_modal(true)
	if not account.library_command(op,details):
		_clear_pending()
		room.feedback("Reconnect before sorting this book.")

func _clear_pending() -> void:
	_pending = ""
	host.set_zone_modal(false)

func _on_reply(m: Dictionary) -> void:
	if _pending.is_empty() or m.get("operation")!=_pending or m.get("request")!=_request_id or int(m.get("index",-1))!=count:
		return
	var op := _pending
	_clear_pending()
	if m.get("ok")!=true:
		room.feedback(str(m.get("error","Try that book again.")))
		return
	if op=="pick":
		_pick_up()
	else:
		_place_book(category,int(m.get("earned",0)))
	_refresh()

func _pick_up() -> void:
	category = SEQUENCES[batch%SEQUENCES.size()][count]
	carried = cart_books[count]
	carried_from = carried.global_transform
	var book_center := carried.to_global(Vector3(0,.19,0))
	var side := player.position-CART
	side.y = 0
	if side.length_squared()<.001: side = Vector3.BACK
	var face := book_center-player.position
	face.y = 0
	var right := face.normalized().cross(Vector3.UP)
	var stand := book_center+side.normalized()*.69-right*.24
	_begin_motion("pickup",stand,book_center)
	room.feedback("Take this book to the %s shelf." % NAMES[category])

func _place_book(shelf: int, earned: int) -> void:
	_shelf_feedback = ("Cart all sorted! +%d Stars." % earned) if count==2 else "Book shelved. Pick up the next return."
	_place(shelf)

func _place(shelf: int) -> void:
	var slot: int = count
	_shelf_model = carried
	_target_slot = Vector2i(shelf,slot)
	var previous := _shelved.get(_target_slot) as Node3D
	if is_instance_valid(previous):
		placed_books.erase(previous)
		previous.queue_free()
	_shelf_target = CASES[shelf]+Vector3(-.33+float(slot)*.33,SHELF_TOP,.115)
	_shelf_entry = _shelf_target+Vector3(0,0,.40)
	var stand := _shelf_target+Vector3(-.28,0,.84)
	_begin_motion("shelve",stand,_shelf_entry+Vector3(0,.19,0))

func _begin_motion(kind: String, stand: Vector3, face: Vector3) -> void:
	animating = true
	_motion = kind
	_elapsed = 0.0
	_stand = Vector3(stand.x,player.position.y,stand.z)
	_face = face
	_face_owned = true
	host.set_zone_modal(true)

func _physics_process(delta: float) -> void:
	if not animating: return
	_elapsed += delta
	if _elapsed < .32:
		var toward := _stand-player.position
		toward.y = 0.0
		player.move_and_collide(toward.limit_length(delta*4.0))
	if _motion == "pickup" and _elapsed >= PICKUP_TIME:
		_finish_motion()
	elif _motion == "shelve" and _elapsed >= SHELF_TIME:
		_shelf_model.transform = Transform3D(Basis(Vector3.UP,PI/2),_shelf_target)
		cart_books[count] = null
		carried = null
		category = -1
		placed_books.append(_shelf_model)
		_shelved[_target_slot] = _shelf_model
		_shelf_model = null
		_finish_motion()
		_placed()
		room.feedback(_shelf_feedback)

func _finish_motion() -> void:
	animating = false
	_motion = ""
	host.set_zone_modal(false)

func _placed() -> void:
	count += 1
	if count == 3:
		batch += 1
		count = 0
		_fill_cart()
	_refresh()

func _refresh() -> void:
	for i in CASES.size():
		case_tags[i].modulate = Color("#fff7bb") if i == category else Color("#fff1d2")
	_progress.visible = _hired()
	if category >= 0:
		_progress.text = "%d / 3 shelved  •  To %s" % [count,NAMES[category]]
	else:
		_progress.text = "%d / 3 shelved  •  Return cart" % count

func _process(delta: float) -> void:
	if not _pending.is_empty() and Time.get_ticks_msec()>=_reply_due:
		_clear_pending()
		room.feedback("No confirmation yet. Try the same book again.")
	_progress.visible = _hired() and not room.is_modal_open()
	var avatar := host.get("arena_avatar") as Node3D
	if not is_instance_valid(avatar): return
	if animating:
		var facing := _face-avatar.global_position
		avatar.rotation.y = lerp_angle(avatar.rotation.y,atan2(facing.x,facing.z)-player.global_rotation.y,1.0-exp(-delta*16.0))
	elif _face_owned and Vector2(player.velocity.x,player.velocity.z).length() > .12:
		avatar.rotation.y = lerp_angle(avatar.rotation.y,PI,1.0-exp(-delta*18.0))
		if absf(angle_difference(avatar.rotation.y,PI)) < .02:
			avatar.rotation.y = PI
			_face_owned = false
	if not is_instance_valid(carried): return
	carried.visible = avatar.visible or animating
	var yaw := avatar.global_rotation.y
	var carry_basis := Basis(Vector3.UP,yaw-2.38)*Basis(Vector3.FORWARD,-.13)
	var carry_point := avatar.to_global(CARRY_GRIP)
	var hand_point := carry_point
	var hold_basis := carry_basis
	var book_point: Vector3
	if _motion == "pickup":
		var snag := carried_from*BOOK_GRIP
		if _elapsed < .30:
			_reach(avatar,carry_point.lerp(snag,smoothstep(.03,.30,_elapsed)),1.0)
			return
		var lift := smoothstep(.30,PICKUP_TIME,_elapsed)
		hold_basis = carried_from.basis.slerp(carry_basis,lift)
		hand_point = snag.lerp(carry_point,lift)+Vector3.UP*sin(lift*PI)*.11
		var wrist := _reach(avatar,hand_point,1.0)
		book_point = snag.lerp(wrist,smoothstep(.30,.47,_elapsed))-hold_basis*BOOK_GRIP
	elif _motion == "shelve":
		var standing := Basis(Vector3.UP,PI/2)
		var reach := smoothstep(.20,.60,_elapsed)
		hold_basis = carry_basis.slerp(standing,reach)
		hand_point = carry_point.lerp(_shelf_entry+standing*BOOK_GRIP,reach)
		var wrist := _reach(avatar,hand_point,1.0-smoothstep(.62,SHELF_TIME,_elapsed))
		if _elapsed < .58:
			book_point = (wrist-hold_basis*BOOK_GRIP).lerp(_shelf_entry,smoothstep(.46,.58,_elapsed))
		else:
			hold_basis = standing
			book_point = _shelf_entry.lerp(_shelf_target,smoothstep(.58,SHELF_TIME,_elapsed))
	else:
		book_point = _reach(avatar,carry_point,1.0)-hold_basis*BOOK_GRIP
	carried.global_transform = Transform3D(hold_basis,book_point)

func _reach(avatar: Node3D,target: Vector3,weight: float) -> Vector3:
	if _avatar != avatar:
		_avatar = avatar
		var rigs := avatar.find_children("*","Skeleton3D",true,false)
		_rig = rigs.front() as Skeleton3D if not rigs.is_empty() else null
		_carrying_arm = _rig.find_bone("arm-right") if _rig != null else -1
	if _carrying_arm < 0 or not is_instance_valid(_rig): return target
	var parent := _rig.get_bone_global_pose(_rig.get_bone_parent(_carrying_arm))
	var aim := (_rig.global_transform*parent).affine_inverse()*target-_rig.get_bone_pose_position(_carrying_arm)
	if aim.length_squared()>.001:
		var relaxed := _rig.get_bone_pose_rotation(_carrying_arm)
		var reached := Quaternion(Vector3.LEFT,aim.normalized())
		_rig.set_bone_pose_rotation(_carrying_arm,relaxed.slerp(reached,weight))
	return _rig.to_global(_rig.get_bone_global_pose(_carrying_arm)*HAND)
