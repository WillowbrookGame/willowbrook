extends Node3D
## Native playtest only. A three-book cart replaces the old timed route.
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
var carried_from := Vector3.ZERO
var pickup_elapsed := .30
var _progress: Label
var _rig: Skeleton3D
var _avatar: Node3D
var _carrying_arm := -1

func setup(owner_room: Node3D) -> void:
	room = owner_room
	player = room.player
	host = room.host
	var cart: Node3D = RETURN_CART.instantiate()
	cart.position = CART
	add_child(cart)
	var solid := StaticBody3D.new()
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
	for book in cart_books:
		if is_instance_valid(book): book.queue_free()
	cart_books.clear()
	for i in 3:
		var book := _book(SEQUENCES[batch%SEQUENCES.size()][i])
		book.position = CART+Vector3(OFFSETS[i],.835,.0)
		book.rotation.y = -.28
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
	if animating or not _hired(): return ""
	if category < 0 and _near(CART,1.75): return "Pick up a return"
	var shelf := _shelf_near()
	if category >= 0 and shelf >= 0: return "Shelve at "+NAMES[shelf]
	return ""

func interact() -> bool:
	if prompt().is_empty(): return false
	if category < 0:
		category = SEQUENCES[batch%SEQUENCES.size()][count]
		carried = cart_books[count]
		carried_from = carried.global_position
		pickup_elapsed = 0.0
		room.feedback("Take this book to the %s shelf." % NAMES[category])
	else:
		var shelf := _shelf_near()
		if shelf != category:
			room.feedback("This one belongs on the %s shelf." % NAMES[category])
			return true
		if count == 2:
			var p: Dictionary = host.profile.snapshot()
			var reward: int = host.profile.work_reward("library")
			var earned := mini(reward,host.profile.MAX_STARS-int(p.stars))
			p.stars += earned
			if not host.profile.commit(p):
				room.feedback("Could not save your Stars. Try shelving this book again.")
				return true
			room.feedback("Cart all sorted! +%d Stars." % earned)
		else:
			room.feedback("Book shelved. Pick up the next return.")
		_place(shelf)
	_refresh()
	return true

func _place(shelf: int) -> void:
	animating = true
	var model := carried
	carried = null
	cart_books[count] = null
	category = -1
	placed_books.append(model)
	var to: Vector3 = CASES[shelf]+Vector3(-.49+float(count)*.32,1.04,.46)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(model,"position",to,.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(model,"rotation",Vector3(0,PI/2.0,0),.30)
	tween.chain().tween_callback(_placed)

func _placed() -> void:
	count += 1
	if count == 3:
		batch += 1
		count = 0
		# Leave the just-shelved books visible until enough new books come in.
		while placed_books.size()>3:
			placed_books.pop_front().queue_free()
		_fill_cart()
	animating = false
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
	_progress.visible = _hired() and not room.is_modal_open()
	if not is_instance_valid(carried): return
	var avatar := host.get("arena_avatar") as Node3D
	if not is_instance_valid(avatar): return
	var hands := avatar.to_global(Vector3(-.36,.50,.16))
	var lift := clampf(pickup_elapsed/.30,0.0,1.0)
	pickup_elapsed += delta
	carried.global_position = carried_from.lerp(hands-Vector3.UP*.14,smoothstep(0.0,1.0,lift))+Vector3.UP*sin(lift*PI)*.13
	carried.global_rotation = Vector3(-.28,avatar.global_rotation.y+PI*.34,.12)
	if _avatar != avatar:
		_avatar = avatar
		var rigs := avatar.find_children("*","Skeleton3D",true,false)
		_rig = rigs.front() as Skeleton3D if not rigs.is_empty() else null
		_carrying_arm = _rig.find_bone("arm-right") if _rig != null else -1
	if _carrying_arm < 0 or not is_instance_valid(_rig): return
	var bone_parent := _rig.get_bone_global_pose(_rig.get_bone_parent(_carrying_arm))
	var rest := _rig.get_bone_rest(_carrying_arm)
	var target := (_rig.global_transform*bone_parent).affine_inverse()*carried.to_global(Vector3(0,.18,0))-rest.origin
	if target.length_squared()>.001:
		_rig.set_bone_pose_rotation(_carrying_arm,Quaternion(Vector3.DOWN,target.normalized()))
