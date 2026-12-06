extends Node3D
## Hands-on Salon station. It never makes a change until the customer is finished.
const CLIENT := preload("res://game/salon/styling_art/salon-customer.glb")
const CAPE := preload("res://game/salon/styling_art/salon-cape.glb")
const BRUSH := preload("res://game/salon/styling_art/salon-brush.glb")
const RIBBON := preload("res://game/salon/styling_art/salon-ribbon.glb")
const CART := preload("res://game/salon/styling_art/salon-cart.glb")
const TRIM := preload("res://game/salon/salon_trim_tools.gd")
const ACCOUNT_FLOW := preload("res://game/salon/styling_account.gd")
const SCISSOR_TOOL := 4
const CHAIR := preload("res://game/salon/styling_art/salon-chair.glb")
const AVATARS := preload("res://game/avatars/catalog.gd")
const APPROACH := Vector3(5.10,0,-1.89)
const SEAT := Vector3(5.0,.663,-3.58)
const TROLLEY := Vector3(6.27,0,-2.97)
const BRUSH_AT := Vector3(6.025,1.254,-3.055)
const RIBBON_AT := Vector3(6.00,1.292,-2.765)
const CLIP := Vector3(.006,.207,-.741)
const COLORS := ["Pink","Teal","Gold"]
const TINTS := [Color("#da698d"),Color("#5bcbc6"),Color("#edb652")]
## Each section uses its authored Gather shape key.
const STROKE_LENGTH := .056
enum Stage { BRUSHING, RIBBON, TRIMMING, DONE }

var account_flow: ACCOUNT_FLOW
var saving := false
var earned_star := 1
var focused := false
var hired := false
var stage := Stage.BRUSHING
var request := 0
var orders := 0
var trim_order := false
var cut: Array[bool] = [false,false,false]
var trim_tools: TRIM
var host: Node3D
var room: Node3D
var walker: CharacterBody3D
var client: Node3D
var head: Node3D
var camera: Camera3D
var brush: Node3D
var ribbons: Array[Node3D] = []
var clipped: Node3D
var locks: Array[MeshInstance3D] = []
var ponytail: MeshInstance3D
var hair_tie: Node3D
var _gather_tweens: Array[Tween] = []
var smoothed: Array[bool] = [false,false,false]
var held := -1 # 0 is brush; 1-3 are ribbons; 4 is scissors.
var pulling := false
var _pointer := Vector2.ZERO
var _stroke_from := Vector2.ZERO
var _touch := -1
var _stick := Vector2.ZERO
var _cursor: Label
var _layer: CanvasLayer
var _title: Label
var _hint: Label
var _guide_ring: Node3D
var _old_avatar: Node3D
var _old_avatar_vis := false

func configure(owner_room: Node3D, world: Node3D, player: CharacterBody3D, account: Node = null) -> void:
	if account != null:
		account_flow = ACCOUNT_FLOW.new()
		add_child(account_flow)
		account_flow.attach(account)
		account_flow.paid.connect(_finish_visual)
		account_flow.notice.connect(_refresh)
	room = owner_room
	host = world
	walker = player
	_add(CART,TROLLEY)
	_add(CHAIR,Vector3(5,.03,-3.4))
	var body := StaticBody3D.new()
	body.name = "StylingCartBody"
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.95,1.23,.64)
	collider.shape = box
	body.add_child(collider)
	add_child(body)
	body.position = TROLLEY+Vector3.UP*.616
	client = AVATARS.instantiate("female-c")
	client.name = "SeatedSalonCustomer"
	add_child(client)
	client.position = SEAT
	client.rotation.y = PI
	client.scale = Vector3.ONE*2.40
	var rig := client.find_children("*","Skeleton3D",true,false).front() as Skeleton3D
	for geometry: Node in client.find_children("*","MeshInstance3D",true,false):
		if str(geometry.name).to_lower().replace("_","-").begins_with("head-mesh"):
			(geometry as MeshInstance3D).hide()
	var anchor := BoneAttachment3D.new()
	anchor.bone_name = "head"
	rig.add_child(anchor)
	head = CLIENT.instantiate()
	anchor.add_child(head)
	head.scale = Vector3.ONE/client.scale.x
	head.position.y = .008
	var cape := CAPE.instantiate() as Node3D
	head.add_child(cape)
	for i in 3:
		var lock := head.find_child("Lock%d" % i,true,false) as MeshInstance3D
		assert(lock != null and lock.find_blend_shape_by_name("Gather") >= 0
			and lock.find_blend_shape_by_name("Straighten") >= 0 and lock.find_blend_shape_by_name("Trim") >= 0)
		locks.append(lock)
	ponytail = head.find_child("Ponytail",true,false) as MeshInstance3D
	hair_tie = head.find_child("HairTie",true,false) as Node3D
	assert(ponytail != null and hair_tie != null)
	AVATARS.animator(client).play("sit")
	camera = Camera3D.new()
	camera.name = "StylingCamera"
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 62
	add_child(camera)
	camera.position = Vector3(5.69,2.50,-.14)
	camera.look_at(Vector3(5.51,1.36,-3.17))
	brush = _add(BRUSH,BRUSH_AT)
	brush.scale = Vector3.ONE*.84
	trim_tools = TRIM.new()
	trim_tools.name = "SalonTrimTools"
	add_child(trim_tools)
	trim_tools.setup(head)
	for i in 3:
		var bow := _add(RIBBON,_ribbon_at(i))
		_color_bow(bow,TINTS[i])
		ribbons.append(bow)
	_make_hint()
	_make_ring()
	hired = room._memberships().has("salon")
	_reset_order()
	_show_station()

func _add(scene: PackedScene,at: Vector3) -> Node3D:
	var item := scene.instantiate() as Node3D
	add_child(item)
	item.position = at
	return item

func _ribbon_at(i: int) -> Vector3:
	return RIBBON_AT+Vector3(i*.262,0,0)

func _color_bow(item: Node3D,tint: Color) -> void:
	for mesh: MeshInstance3D in item.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(i)
			if original == null or not original is StandardMaterial3D: continue
			var m := original.duplicate() as StandardMaterial3D
			if "fold" in original.resource_name.to_lower(): m.albedo_color = tint.darkened(.34)
			elif "shell" in original.resource_name.to_lower(): m.albedo_color = tint
			mesh.set_surface_override_material(i,m)

func _rest_tools() -> void:
	brush.position = BRUSH_AT
	brush.rotation = Vector3(0,-PI/2,0)
	trim_tools.rest()
	for i in 3:
		ribbons[i].show()
		ribbons[i].position = _ribbon_at(i)
		ribbons[i].rotation = Vector3(-PI/2,0,0)
		ribbons[i].scale = Vector3.ONE*.55

func _reset_order() -> void:
	saving = false
	if account_flow != null: account_flow.reset(trim_order,request)
	stage = Stage.BRUSHING
	smoothed = [false,false,false]
	cut = [false,false,false]
	trim_tools.reset()
	for tween in _gather_tweens:
		if tween.is_valid(): tween.kill()
	_gather_tweens.clear()
	for lock in locks:
		for shape_name in ["Gather","Straighten","Trim"]:
			lock.set_blend_shape_value(lock.find_blend_shape_by_name(shape_name),0.0)
	ponytail.hide()
	ponytail.scale = Vector3.ONE
	hair_tie.hide()
	if is_instance_valid(clipped):
		clipped.queue_free()
		clipped = null
	held = -1
	pulling = false
	_rest_tools()
	_refresh()

func set_hired(value: bool) -> void:
	if value == hired: return
	hired = value
	_show_station()

func _show_station() -> void:
	client.visible = hired
	_guide_ring.visible = hired and not focused

func near() -> bool:
	if not hired or absf(walker.position.y)>.70: return false
	var d := walker.position-APPROACH
	return walker.position.z >= -2.62 and Vector2(d.x,d.z).length() <= 1.70

func open() -> void:
	if focused or not near(): return
	focused = true
	if account_flow != null: account_flow.active = true
	host._release_look()
	host.set_zone_modal(true)
	_old_avatar = host.arena_avatar
	_old_avatar_vis = _old_avatar.visible
	_old_avatar.hide()
	host.get_node("WorldHUD").hide()
	camera.make_current()
	trim_tools.show_guides(stage == Stage.TRIMMING,cut)
	_pointer = get_viewport().get_visible_rect().size*.5
	_cursor.hide()
	_layer.show()
	_show_station()
	_refresh()

func close() -> void:
	if not focused: return
	focused = false
	if account_flow != null: account_flow.active = false
	pulling = false
	_touch = -1
	held = -1
	_stick = Vector2.ZERO
	if is_instance_valid(_old_avatar): _old_avatar.visible = _old_avatar_vis
	host.get_node("WorldHUD").show()
	host.camera.make_current()
	host.set_zone_modal(false)
	_layer.hide()
	trim_tools.show_guides(false,cut)
	_rest_tools()
	_show_station()

func _make_ring() -> void:
	_guide_ring = Node3D.new()
	add_child(_guide_ring)
	_guide_ring.position = APPROACH+Vector3.UP*.045
	var item := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = .47
	ring.outer_radius = .55
	item.mesh = ring
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#ffdc86")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	item.material_override = m
	_guide_ring.add_child(item)

func _make_hint() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 12
	add_child(_layer)
	var bar := PanelContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	bar.offset_left = -169
	bar.offset_right = 169
	bar.offset_top = 15
	bar.offset_bottom = 16
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#343044f0")
	style.set_corner_radius_all(12)
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	style.content_margin_left = 11
	style.content_margin_right = 11
	bar.add_theme_stylebox_override("panel",style)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(col)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size",21)
	col.add_child(_title)
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_font_size_override("font_size",15)
	col.add_child(_hint)
	var leave := Button.new()
	leave.text = "Step back"
	leave.focus_mode = Control.FOCUS_NONE
	_layer.add_child(leave)
	leave.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	leave.offset_left = 15
	leave.offset_right = 115
	leave.offset_top = -57
	leave.offset_bottom = -15
	leave.pressed.connect(close)
	var next := Button.new()
	next.name = "NextCustomer"
	next.text = "Next customer"
	next.focus_mode = Control.FOCUS_NONE
	_layer.add_child(next)
	next.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	next.offset_left = -150
	next.offset_right = -15
	next.offset_top = -57
	next.offset_bottom = -15
	next.pressed.connect(_next)
	_cursor = Label.new()
	_cursor.text = "+"
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.add_theme_font_size_override("font_size",28)
	_cursor.add_theme_color_override("font_outline_color",Color("#342535"))
	_cursor.add_theme_constant_override("outline_size",6)
	_layer.add_child(_cursor)
	_cursor.hide()
	_layer.hide()

func _refresh(message := "") -> void:
	if stage == Stage.DONE:
		_title.text = "Thank you!  +1 Star" if earned_star == 1 else "Thank you!"
		_title.modulate = Color("#ffdb8b")
	elif trim_order:
		_title.text = "Just the ends, please!"
		_title.modulate = Color("#e9dfbd")
	else:
		_title.text = "A ponytail with a %s ribbon!" % COLORS[request].to_lower()
		_title.modulate = TINTS[request].lightened(.46)
	var next := _layer.get_node("NextCustomer") as Button
	next.visible = stage == Stage.DONE
	if not message.is_empty():
		_hint.text = message
	elif saving:
		_hint.text = "Saving your Star…"
	elif stage == Stage.BRUSHING:
		var first := "Pick up the brush and brush the hair straight." if trim_order else "Pick up the brush and sweep the hair into a ponytail."
		_hint.text = first if held != 0 else "Brush down each section  (%d / 3)" % smoothed.count(true)
	elif stage == Stage.TRIMMING:
		_hint.text = "Pick up the scissors from the tray." if held != SCISSOR_TOOL else "Snip along the guide  (%d / 3)" % cut.count(true)
	elif stage == Stage.RIBBON:
		_hint.text = "Choose the requested ribbon." if held < 1 else "Tie it at the base of the ponytail."
	else:
		_hint.text = "Start another customer or step back."

func _screen(at: Vector3) -> Vector2:
	return camera.unproject_position(to_global(at))

func _snap(at: Vector2,z := -2.56) -> Vector3:
	var point := camera.project_ray_origin(at)
	var aim := camera.project_ray_normal(at)
	var depth := to_global(Vector3(0,0,z)).z
	if absf(aim.z)<.001: return brush.position
	return to_local(point+aim*((depth-point.z)/aim.z))

func _tool(i: int) -> Vector2:
	if i == SCISSOR_TOOL: return _screen(TRIM.REST+Vector3(0,.04,0))
	return _screen((BRUSH_AT+Vector3(0,.02,-.02)) if i == 0 else _ribbon_at(i-1)+Vector3.UP*.05)

func _hair(i: int) -> Vector2:
	return camera.unproject_position(head.to_global(Vector3(-.266+i*.266,.19,-.431)))

func _trim_point(i: int) -> Vector2:
	return camera.unproject_position(trim_tools.guide_world(i))

func _clip_point() -> Vector2:
	return camera.unproject_position(head.to_global(CLIP))

func _units() -> float:
	return minf(get_viewport().get_visible_rect().size.x,get_viewport().get_visible_rect().size.y)

func _hit_tool(at: Vector2) -> int:
	var which := -1
	var distance := _units()*.105
	for i in 5:
		var d := at.distance_to(_tool(i))
		if d < distance:
			distance = d
			which = i
	return which

func _press(at: Vector2) -> void:
	if saving: return
	_pointer = at
	if stage == Stage.DONE: return
	var aim := _hit_tool(at)
	if aim >= 0:
		if stage == Stage.BRUSHING and aim != 0:
			_refresh("Brush her hair first.")
			return
		if stage == Stage.RIBBON and (aim == 0 or aim == SCISSOR_TOOL):
			_refresh("Her hair is smooth. Now choose the ribbon.")
			return
		if stage == Stage.TRIMMING and aim != SCISSOR_TOOL:
			_refresh("Her hair is straight. Pick up the scissors.")
			return
		_rest_tools()
		held = aim
		pulling = true
		_stroke_from = at
		_refresh()
	elif held >= 0:
		pulling = true
		_stroke_from = at
	_update_tool(at)

func _move(at: Vector2) -> void:
	_pointer = at
	if held < 0: return
	_update_tool(at)
	if not pulling or held != 0 or stage != Stage.BRUSHING: return
	var d := at-_stroke_from
	if d.y < -_units()*.027:
		_stroke_from = at
		return
	if d.y < _units()*STROKE_LENGTH: return
	var midpoint := (at+_stroke_from)*.5
	for i in 3:
		var center := _hair(i)
		if not smoothed[i] and absf(midpoint.x-center.x) < _units()*.075 and absf(midpoint.y-center.y) < _units()*.12:
			smoothed[i] = true
			if account_flow != null: account_flow.record("brush",i)
			var lock := locks[i]
			var gather := lock.find_blend_shape_by_name("Straighten" if trim_order else "Gather")
			var comb := create_tween()
			_gather_tweens.append(comb)
			comb.tween_method(func(weight: float): lock.set_blend_shape_value(gather,weight),0.0,1.0,.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_stroke_from = at
			if smoothed.all(func(done: bool): return done):
				if trim_order:
					stage = Stage.TRIMMING
					trim_tools.show_guides(true,cut)
				else:
					stage = Stage.RIBBON
					ponytail.scale = Vector3(.80,.08,.80)
					ponytail.show()
					hair_tie.show()
					create_tween().tween_property(ponytail,"scale",Vector3.ONE,.35).set_trans(Tween.TRANS_CUBIC)
				held = -1
				pulling = false
				_rest_tools()
			_refresh()
			return
	if d.y > _units()*.19: _stroke_from = at

func _update_tool(at: Vector2) -> void:
	if held == 0:
		brush.position = _snap(at)
		brush.rotation = Vector3(PI/2,0,-.16)
	elif held == SCISSOR_TOOL:
		trim_tools.hold_at(_snap(at,to_local(trim_tools.guide_world(1)).z+.045))
	elif held > 0:
		ribbons[held-1].position = _snap(at)
		ribbons[held-1].rotation = Vector3.ZERO

func _release(at: Vector2) -> void:
	if stage == Stage.TRIMMING and held == SCISSOR_TOOL and pulling:
		_snip(at)
	elif stage == Stage.RIBBON and held > 0 and held < SCISSOR_TOOL and pulling and at.distance_to(_clip_point()) <= _units()*.115:
		if held-1 != request:
			held = -1
			_rest_tools()
			_refresh("Not that one. She asked for %s." % COLORS[request].to_lower())
		else:
			if account_flow != null and not saving: account_flow.record("ribbon",request)
			_complete()
	pulling = false
	_pointer = at

func _snip(at: Vector2) -> void:
	var chosen := -1
	var nearest := INF
	for i in 3:
		var offset := (_trim_point(i)-at).abs()
		if offset.x > _units()*.067 or offset.y > _units()*.058: continue
		if offset.length() < nearest:
			chosen = i
			nearest = offset.length()
	if chosen < 0: return
	if cut[chosen]:
		if cut.all(func(done: bool): return done): _complete()
		return
	cut[chosen] = true
	if account_flow != null: account_flow.record("scissors",chosen)
	var section := locks[chosen]
	var ends := section.find_blend_shape_by_name("Trim")
	create_tween().tween_method(func(weight: float): section.set_blend_shape_value(ends,weight),0.0,1.0,.13)
	trim_tools.play_snip(chosen)
	trim_tools.show_guides(true,cut)
	_refresh()
	if cut.all(func(done: bool): return done): _complete()

func _complete() -> void:
	if stage != Stage.RIBBON and stage != Stage.TRIMMING: return
	if stage == Stage.TRIMMING and not cut.all(func(done: bool): return done): return
	if saving: return
	if account_flow != null:
		saving = true
		account_flow.finish()
		_refresh()
		return
	if not host.profile.complete_salon_style():
		_refresh("Could not save. Try the last step again.")
		return
	_finish_visual(1)

func _finish_visual(earned: int) -> void:
	if stage == Stage.DONE: return
	saving = false
	earned_star = earned
	stage = Stage.DONE
	held = -1
	orders += 1
	if trim_order:
		var settle := create_tween()
		settle.tween_interval(.24)
		settle.tween_callback(func():
			if stage == Stage.DONE: _rest_tools()
		)
	else:
		_rest_tools()
		hair_tie.hide()
		clipped = RIBBON.instantiate()
		head.add_child(clipped)
		clipped.position = CLIP
		clipped.rotation = Vector3(.06,PI,.13)
		clipped.scale = Vector3.ONE*.75
		_color_bow(clipped,TINTS[request])
		create_tween().tween_property(clipped,"rotation:z",.03,.27).set_trans(Tween.TRANS_BACK)
	var nod := create_tween()
	nod.tween_property(head,"rotation:x",.13,.16).set_trans(Tween.TRANS_SINE)
	nod.tween_property(head,"rotation:x",0.0,.24).set_trans(Tween.TRANS_SINE)
	_refresh()

func _next() -> void:
	if stage != Stage.DONE: return
	if trim_order: request = (request+1)%COLORS.size()
	trim_order = not trim_order
	_reset_order()

func _over_ui(at: Vector2) -> bool:
	for id in ["NextCustomer"]:
		var item := _layer.get_node(id) as Control
		if item.visible and item.get_global_rect().has_point(at): return true
	return at.y >= get_viewport().get_visible_rect().size.y-63 and at.x < 123

func handle(event: InputEvent) -> bool:
	if not focused: return false
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE,KEY_B: close()
			KEY_ENTER,KEY_SPACE: _press(_pointer); _release(_pointer)
			_: return false
		return true
	if event is InputEventJoypadMotion:
		if event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
			if event.axis == JOY_AXIS_LEFT_X: _stick.x = event.axis_value
			else: _stick.y = event.axis_value
		return true
	if event is InputEventJoypadButton:
		match event.button_index:
			JOY_BUTTON_B:
				if event.pressed: close()
			JOY_BUTTON_A:
				if event.pressed:
					if stage == Stage.DONE: _next()
					else: _press(_pointer)
				else: _release(_pointer)
			JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN:
				if event.pressed:
					var d := {JOY_BUTTON_DPAD_LEFT:Vector2.LEFT,JOY_BUTTON_DPAD_RIGHT:Vector2.RIGHT,JOY_BUTTON_DPAD_UP:Vector2.UP,JOY_BUTTON_DPAD_DOWN:Vector2.DOWN}
					_cursor_move(d[event.button_index]*(_units()*.08))
		return true
	if event is InputEventScreenTouch:
		if event.pressed and _touch < 0 and not _over_ui(event.position):
			_touch = event.index
			_press(event.position)
			return true
		if not event.pressed and _touch == event.index:
			_release(event.position)
			_touch = -1
			return true
		return false
	if event is InputEventScreenDrag and event.index == _touch:
		_move(event.position)
		return true
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		_cursor.hide()
		_move(event.position)
		return pulling
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		if _over_ui(event.position) and not pulling: return false
		if event.pressed: _press(event.position)
		else: _release(event.position)
		return true
	return false

func _cursor_move(delta: Vector2) -> void:
	var size_ := get_viewport().get_visible_rect().size
	_move((_pointer+delta).clamp(Vector2(6,6),size_-Vector2(6,6)))
	_cursor.position = _pointer-Vector2(9,18)
	_cursor.show()

func _process(delta: float) -> void:
	if focused and is_instance_valid(_old_avatar): _old_avatar.hide()
	if focused and _stick.length() > .20:
		_cursor_move(_stick.limit_length()*delta*_units()*.64)
