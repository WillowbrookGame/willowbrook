extends Node3D
## Physical nursery workbench. Town owns entry; this scene owns the short shift.
const POT := preload("res://game/town_assets/kenney-nature/pot_small.glb")
const BLOOM := preload("res://game/town_assets/kenney-nature/flower_redA.glb")
const AT := Vector3(-23.0,0.17,48.15)
const WORKER := Vector3(0,0.02,1.50)
const TOP := 1.02
const PAY := preload("res://game/progression/profile.gd").NURSERY_POTTING_PAY
const SOURCES := ["pot","scoop","seeds","can","planted"]
const TARGETS := ["mat","planted","planted","planted","tray"]
const INSTRUCTIONS := ["Drag an empty pot onto the green mat.", "Scoop soil into the pot.", "Tip the seeds into the soil.", "Water the pot.", "Slide the flower pot onto the order tray."]
const WOOD := Color("#926247")
const GREEN := Color("#447d64")
const SOIL := Color("#563729")
const GOLD := Color("#f3c25a")
var host: Node3D
var view: Camera3D
var hud: CanvasLayer
var instruction: Label
var status: Label
var hint: MeshInstance3D
var stage := 0
var served := 0
var handoff: Tween
var opened := false
var drag := ""
var pointer := -1
var focus_index := 0
var pieces := {}
var homes := {}
var soil: MeshInstance3D
var seed: MeshInstance3D
var flower: Node3D
var water: Node3D
var motion_latched := false

func setup(world: Node3D) -> void:
	host = world
	position = AT
	var bench := _group("PottingBench",Vector3.ZERO)
	_box(bench,Vector3(3.55,.14,1.52),Vector3(0,.95,0),WOOD)
	_box(bench,Vector3(3.35,.07,1.36),Vector3(0,.33,0),WOOD.darkened(.18))
	for x in [-1.55,1.55]:
		for z in [-.57,.57]:
			_box(bench,Vector3(.14,.86,.14),Vector3(x,.45,z),WOOD.darkened(.30))
	var body := StaticBody3D.new()
	bench.add_child(body)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.55,1.02,1.52)
	collider.shape = shape
	collider.position.y = .51
	body.add_child(collider)
	var mat := _piece("mat",Vector3(0,TOP,.26))
	_box(mat,Vector3(.80,.025,.62),Vector3.ZERO,GREEN)
	var tray := _piece("tray",Vector3(1.29,TOP,.22))
	_box(tray,Vector3(.73,.045,.58),Vector3.ZERO,Color("#dca651"))
	for x in [-.35,.35]:
		_box(tray,Vector3(.055,.085,.58),Vector3(x,.045,0),WOOD.darkened(.25))
	for z in [-.27,.27]:
		_box(tray,Vector3(.68,.085,.055),Vector3(0,.045,z),WOOD.darkened(.25))
	_label_at(tray,"ORDER TRAY",Vector3(0,.15,-.25),Color("#ffe2a5"))
	var pot := _piece("pot",Vector3(-1.24,TOP,.28))
	_pot(pot)
	var planted := _piece("planted",Vector3(0,TOP+.018,.26))
	_pot(planted)
	soil = _round(planted,.16,.16,.029,Vector3(0,.16,0),SOIL)
	seed = _round(planted,.031,.027,.024,Vector3(0,.185,0),GOLD)
	flower = BLOOM.instantiate() as Node3D
	planted.add_child(flower)
	flower.position.y = .16
	flower.scale = Vector3.ONE*2.5
	var bin := _group("SoilBin",Vector3(-1.27,TOP,-.43))
	_box(bin,Vector3(.74,.14,.41),Vector3(0,.055,0),Color("#713d44"))
	_box(bin,Vector3(.63,.025,.33),Vector3(0,.132,0),SOIL)
	var scoop := _piece("scoop",Vector3(-1.27,TOP+.16,-.43))
	_round(scoop,.15,.11,.06,Vector3(-.07,0,0),Color("#9bacbb"))
	_round(scoop,.10,.10,.04,Vector3(-.07,.034,0),SOIL)
	_box(scoop,Vector3(.22,.072,.075),Vector3(.10,.005,0),GOLD.darkened(.18))
	var packet := _piece("seeds",Vector3(-.41,TOP+.055,-.43))
	_box(packet,Vector3(.27,.07,.26),Vector3.ZERO,Color("#f4ddaa"))
	_box(packet,Vector3(.19,.075,.14),Vector3.ZERO,Color("#bd6152"))
	_round(packet,.053,.053,.014,Vector3(0,.044,0),GOLD)
	var can := _piece("can",Vector3(.55,TOP,-.43))
	_round(can,.158,.19,.25,Vector3(0,.125,0),Color("#77bfca"))
	_round(can,.07,.07,.01,Vector3(0,.254,0),Color("#386876"))
	var spout := _round(can,.031,.048,.26,Vector3(.23,.19,0),Color("#77bfca"))
	spout.rotation.z = -1.03
	_round(can,.055,.065,.042,Vector3(.35,.264,0),Color("#a0dfe4")).rotation.z = -1.03
	_box(can,Vector3(.12,.04,.08),Vector3(-.19,.215,0),Color("#77bfca"))
	_box(can,Vector3(.045,.18,.08),Vector3(-.25,.145,0),Color("#77bfca"))
	_box(can,Vector3(.12,.04,.08),Vector3(-.19,.08,0),Color("#77bfca"))
	water = _group("WaterDrops",Vector3(0,TOP+.43,.26))
	for i in 5:
		_round(water,.023,.029,.065,Vector3((i%3-1)*.09,float(i)*.045,(i%2)*.10),Color("#7adcf3")).rotation.z = .25
	water.hide()
	_label_at(bench,"POTTING BENCH",Vector3(0,1.66,-.73),Color("#fff0bd"))
	hint = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = .26
	torus.outer_radius = .29
	torus.rings = 20
	torus.ring_segments = 6
	hint.mesh = torus
	var marker := StandardMaterial3D.new()
	marker.albedo_color = GOLD
	marker.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hint.material_override = marker
	add_child(hint)
	view = Camera3D.new()
	view.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.position = Vector3(0,3.65,1.95)
	add_child(view)
	view.look_at(to_global(Vector3(0,TOP,.02)))
	get_viewport().size_changed.connect(_frame_view)
	_frame_view()
	_build_hud()
	_reset_order()
	hint.hide()

func near_bench() -> bool:
	var p: Vector3 = to_local(host.player.global_position)
	return not opened and absf(p.y)<.65 and absf(p.x)<1.50 and p.z>.85 and p.z<2.15

func prompt() -> String:
	if not near_bench(): return ""
	if not host.profile.memberships().has("nursery"): return "Talk to the nursery lead to get hired"
	if host.profile.active(): return "Finish your current activity before potting"
	return "Start potting shift"

func open() -> void:
	if prompt() != "Start potting shift": return
	opened = true
	served = 0
	host._release_look()
	host.set_zone_modal(true)
	host.get_node("WorldHUD").hide()
	host.player.global_position = to_global(WORKER)
	host.look_yaw = 0.0
	host.player.rotation.y = 0.0
	view.make_current()
	hud.show()
	status.text = ""
	_reset_order()

func close() -> void:
	if not opened: return
	opened = false
	if handoff != null:
		handoff.kill()
		handoff = null
	water.hide()
	_reset_order()
	hint.hide()
	hud.hide()
	host.camera.make_current()
	host.get_node("WorldHUD").show()
	host.set_zone_modal(false)

func _frame_view() -> void:
	var size := get_viewport().get_visible_rect().size
	view.size = maxf(3.3,4.65*size.y/maxf(1.0,size.x))

func _reset_order() -> void:
	stage = 0
	drag = ""
	pointer = -1
	focus_index = 0
	motion_latched = false
	for id in pieces:
		pieces[id].position = homes[id]
	_sync()

func _sync() -> void:
	pieces.planted.visible = stage > 0
	pieces.pot.visible = stage == 0
	soil.visible = stage >= 2
	seed.visible = stage == 3
	flower.visible = stage >= 4
	if opened:
		instruction.text = "Red flower • %s" % INSTRUCTIONS[stage]
		_show_focus(SOURCES[stage] if drag.is_empty() else TARGETS[stage])

func _show_focus(id: String) -> void:
	hint.position = homes[id]+Vector3.UP*.022
	hint.visible = opened

func _screen(id: String) -> Vector2:
	var part: Node3D = pieces[id]
	var y := .12 if id in ["can","pot","planted"] else .035
	return view.unproject_position(part.global_position+Vector3.UP*y)

func _nearest(p: Vector2, ids: Array) -> String:
	var radius := clampf(get_viewport().get_visible_rect().size.y*.104,24.0,76.0)
	var winner := ""
	for id in ids:
		if not pieces[id].visible: continue
		var dist := _screen(id).distance_to(p)
		if dist < radius:
			radius = dist
			winner = id
	return winner

func _pick(id: String) -> void:
	if not SOURCES.has(id): return
	drag = id
	status.text = ""
	focus_index = 0
	_show_focus(TARGETS[stage])

func _follow(p: Vector2) -> void:
	if drag.is_empty(): return
	var ray := view.project_ray_normal(p)
	if absf(ray.y)<.01: return
	var from := view.project_ray_origin(p)
	var point := from + ray*((global_position.y+TOP+.25-from.y)/ray.y)
	var part: Node3D = pieces[drag]
	part.global_position = point

func _release(target: String) -> void:
	if drag.is_empty(): return
	var source := drag
	pieces[source].position = homes[source]
	drag = ""
	pointer = -1
	focus_index = 0
	if source != SOURCES[stage] or target != TARGETS[stage]:
		status.text = "Try the highlighted step."
		_sync()
		return
	if stage == 4:
		if not host.profile.change_stars(PAY):
			status.text = "Couldn't save those Stars. Try the tray again."
			_sync()
			return
		served += 1
		status.text = "+%d Star   •   Orders filled: %d   •   Star balance: %d" % [PAY,served,host.profile.get_stars()]
		instruction.text = "Order ready!"
		hint.hide()
		handoff = create_tween()
		handoff.tween_property(pieces.planted,"position",homes.tray+Vector3.UP*.045,.22)
		handoff.tween_interval(.42)
		handoff.tween_callback(_finish_handoff)
		return
	stage += 1
	if stage == 4:
		water.show()
		var effect := create_tween()
		effect.tween_interval(.25)
		effect.tween_callback(water.hide)
		flower.scale = Vector3.ONE*.12
		create_tween().tween_property(flower,"scale",Vector3.ONE*2.5,.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sync()

func _finish_handoff() -> void:
	handoff = null
	_reset_order()

func _cycle(delta: int) -> void:
	var ids := _focus_options()
	focus_index = wrapi(focus_index+delta,0,ids.size())
	_show_focus(ids[focus_index])

func _focus_options() -> Array:
	if drag.is_empty():
		var list := [SOURCES[stage]]
		for key in SOURCES:
			if key != SOURCES[stage] and pieces[key].visible: list.append(key)
		return list
	var list := [TARGETS[stage]]
	for key in ["mat","tray","planted"]:
		if key != TARGETS[stage] and pieces[key].visible: list.append(key)
	return list

func handle(event: InputEvent) -> bool:
	if not opened: return false
	if handoff != null:
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE: close()
		if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B: close()
		return event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE: close()
			KEY_LEFT: _cycle(-1)
			KEY_RIGHT: _cycle(1)
			KEY_ENTER,KEY_SPACE: _select()
		return true
	if event is InputEventJoypadButton:
		if event.pressed:
			match event.button_index:
				JOY_BUTTON_B: close()
				JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP: _cycle(-1)
				JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN: _cycle(1)
				JOY_BUTTON_A: _select()
		return true
	if event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_LEFT_X:
			if absf(event.axis_value) < .35: motion_latched = false
			if absf(event.axis_value) > .62 and not motion_latched:
				motion_latched = true
				_cycle(1 if event.axis_value > 0 else -1)
		return true
	if event is InputEventMouseButton and event.device != -1 and event.button_index == MOUSE_BUTTON_LEFT and pointer < 0:
		if event.pressed:
			var id := _nearest(event.position,SOURCES)
			if not id.is_empty():
				_pick(id)
				return true
		elif not drag.is_empty():
			_release(_nearest(event.position,_drop_options()))
			return true
	if event is InputEventMouseMotion and event.device != -1 and not drag.is_empty() and pointer < 0:
		_follow(event.position)
		return true
	if event is InputEventScreenTouch:
		if event.pressed and pointer < 0 and drag.is_empty():
			var id := _nearest(event.position,SOURCES)
			if not id.is_empty():
				pointer = event.index
				_pick(id)
				return true
		elif not event.pressed and event.index == pointer:
			_release("" if event.canceled else _nearest(event.position,_drop_options()))
			return true
	if event is InputEventScreenDrag and event.index == pointer:
		_follow(event.position)
		return true
	return false # Let the HUD's End shift button receive clicks.

func _drop_options() -> Array:
	var list := ["mat","tray"]
	if drag != "planted": list.append("planted")
	return list

func _select() -> void:
	var id: String = _focus_options()[focus_index]
	if drag.is_empty(): _pick(id)
	else: _release(id)

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 20
	add_child(hud)
	var wrap := MarginContainer.new()
	hud.add_child(wrap)
	wrap.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	wrap.add_theme_constant_override("margin_left",18)
	wrap.add_theme_constant_override("margin_right",18)
	wrap.add_theme_constant_override("margin_top",14)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	wrap.add_child(row)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(panel)
	var info := VBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(info)
	instruction = Label.new()
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(instruction)
	status = Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.modulate = Color("#a8edaf")
	info.add_child(status)
	var end := Button.new()
	end.text = "End shift"
	end.custom_minimum_size = Vector2(96,46)
	end.focus_mode = Control.FOCUS_NONE
	row.add_child(end)
	end.pressed.connect(close)
	hud.hide()

func _piece(id: String, at: Vector3) -> Node3D:
	var node := _group(id,at)
	pieces[id] = node
	homes[id] = at
	return node

func _group(id: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = id
	add_child(node)
	node.position = at
	return node

func _pot(parent: Node3D) -> void:
	var model := POT.instantiate() as Node3D
	parent.add_child(model)
	model.scale = Vector3.ONE*1.15

func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return _mesh(parent,shape,at,color)

func _round(parent: Node3D, top: float, bottom: float, height: float, at: Vector3, color: Color) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = 18
	return _mesh(parent,shape,at,color)

func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = .85
	node.material_override = mat
	node.mesh = mesh
	parent.add_child(node)
	node.position = at
	return node

func _label_at(parent: Node3D, title: String, at: Vector3, tint: Color) -> void:
	var label := Label3D.new()
	label.text = title
	label.modulate = tint
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 26
	label.pixel_size = .005
	parent.add_child(label)
	label.position = at
