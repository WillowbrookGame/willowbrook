extends Node3D
## Shared Town/Island landing. Only the dock owns a moving gangway.
const SHUTTLE := preload("res://game/ferry_art/willowbrook-shuttle.glb")
const DARK := Color("#214d60")
const TEAL := Color("#2b8490")
const CREAM := Color("#fff0cb")
const GOLD := Color("#efbe70")
const TIMBER := Color("#9c6749")
const RAMP_Z := 2.78
const RAMP_START := Vector3(2.10,.015,RAMP_Z)
const RAMP_END := Vector3(3.19,.563,RAMP_Z)
const DECK_ENTRY := Vector3(-1.48,.554,-4.80)
const DECK := Vector3(-.33,.554,-4.80)
const DOCK_ORIGIN := Vector3(4.65,.012,RAMP_Z-DECK_ENTRY.z)
const FOLD_SECONDS := .50
const BOARD_PAUSE := .26
const FOLDED_ANGLE := 1.55

var _boat: Node3D
var _gangway: Node3D
var _ramp_shapes: Array[CollisionShape3D] = []
var _materials := {}


func build(destination: String) -> void:
	_boat = Node3D.new()
	_boat.name = "WillowbrookShuttle"
	add_child(_boat)
	_boat.position = DOCK_ORIGIN
	var ferry := SHUTTLE.instantiate() as Node3D
	ferry.name = "ShuttleArt"
	var vertex_paint := StandardMaterial3D.new()
	vertex_paint.vertex_color_use_as_albedo = true
	vertex_paint.roughness = .90
	for item in ferry.find_children("*","MeshInstance3D",true,false):
		(item as MeshInstance3D).material_override = vertex_paint
	_boat.add_child(ferry)
	for side: float in [-1.0,1.0]:
		var plate := _block(_boat,Vector3(side*1.17,1.09,.64),Vector3(.085,.29,2.16),TEAL)
		plate.name = "ShuttleNameplate"
		_label(_boat,Vector3(side*1.221,1.09,.64),"WILLOWBROOK",.0047,side*PI*.5)
	# Rail behind the far side of the opening protects the pier edge.
	_boundary(Vector3(2.78,1.10,4.12),Vector3(.16,2.82,1.32))
	_build_gangway()
	_build_wayfinding(destination)


func _build_wayfinding(destination: String) -> void:
	# Keep all boards outside the walkable lane, including the +X turn.
	_block(self,Vector3(1.6,.74,1.30),Vector3(.13,1.5,.13),TIMBER)
	_block(self,Vector3(1.6,1.415,1.26),Vector3(1.65,.51,.13),DARK)
	_block(self,Vector3(1.6,1.67,1.26),Vector3(1.72,.065,.17),TEAL)
	_label(self,Vector3(1.6,1.48,1.184),"BOARD FERRY",.0047,PI)
	_label(self,Vector3(1.6,1.30,1.184),"TO "+destination.to_upper(),.0044,PI)
	# Gold arrows remain visible from chase and first-person cameras. They
	# point along the pier, then across the one actual gangway.
	for z: float in [.65,1.85,2.90]:
		_arrow(Vector3(0,.088,z),0.0)
	for x: float in [.48,1.30,1.92]:
		_arrow(Vector3(x,.088,RAMP_Z),PI*.5)


func _arrow(at: Vector3, yaw: float) -> void:
	var glyph := Node3D.new()
	add_child(glyph)
	glyph.position = at
	glyph.rotation.y = yaw
	_block(glyph,Vector3(0,0,-.03),Vector3(.095,.016,.28),GOLD)
	for side: float in [-1.,1.]:
		var wing := _block(glyph,Vector3(.077*side,0,.105),Vector3(.073,.016,.22),GOLD)
		wing.rotation.y = -side * .78


func _build_gangway() -> void:
	_gangway = Node3D.new()
	_gangway.name = "BoardingGangway"
	add_child(_gangway)
	_gangway.position = RAMP_START
	_gangway.rotation.z = open_angle()
	var span := RAMP_START.distance_to(RAMP_END)
	for step in range(8):
		var x := (float(step)+.5)*span/8.0
		_block(_gangway,Vector3(x,-.037,0),Vector3(span/8-.01,.074,1.35),
			Color("#a67d5c") if step%3==0 else Color("#c29870"))
	_block(_gangway,Vector3(.025,-.022,0),Vector3(.10,.045,1.35),DARK)
	_block(_gangway,Vector3(span-.04,-.026,0),Vector3(.1,.052,1.34),GOLD)
	for side: float in [-1.0,1.0]:
		_block(_gangway,Vector3(span*.5,-.081,.66*side),Vector3(span,.095,.085),DARK)
		_block(_gangway,Vector3(span*.5,.53,.64*side),Vector3(span,.078,.078),DARK)
		for x: float in [.16,span-.10]:
			_block(_gangway,Vector3(x,.25,.64*side),Vector3(.066,.55,.066),TIMBER)
		_ramp_body(Vector3(span*.5,.26,.65*side),Vector3(span,.66,.085))
	_ramp_body(Vector3(span*.5,-.06,0),Vector3(span,.12,1.35))
	# A physical player may approach the golden lip, but doesn't fall into
	# the water or walk on the display boat outside the scripted crossing.
	_boundary(Vector3(3.53,.90,RAMP_Z),Vector3(.10,1.50,1.35))


func _ramp_body(at: Vector3,size: Vector3) -> void:
	_ramp_shapes.append(_boundary(at,size,_gangway))


func _boundary(at: Vector3,size: Vector3,on: Node3D = null) -> CollisionShape3D:
	var body := StaticBody3D.new()
	body.collision_mask = 0
	(on if on != null else self).add_child(body)
	body.position = at
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	return collision


func can_board(at: Vector3) -> bool:
	var here := to_local(at)
	# On shore the marked walk starts before the old white stripe, and
	# the full width of the accessible pier remains part of the prompt.
	var dock := absf(here.x) <= 2.70 and here.z >= -2.60 and here.z <= 4.52
	var ramp := here.x >= RAMP_START.x-.18 and here.x <= RAMP_END.x+.15 and absf(here.z-RAMP_Z) <= .71
	var rise := lerpf(RAMP_START.y,RAMP_END.y,clampf(inverse_lerp(RAMP_START.x,RAMP_END.x,here.x),0.0,1.0)) if ramp else 0.0
	return (dock or ramp) and absf(here.y - rise) <= .30


func boarding_points(from: Vector3) -> Array[Vector3]:
	var p := to_local(from)
	var route: Array[Vector3] = []
	if p.x <= RAMP_START.x:
		# Turn on the dry pier first. No cuts across the rail or
		# walking backwards toward the old white stripe.
		route.append(to_global(Vector3(minf(p.x,1.65),.047,RAMP_Z)))
		route.append(to_global(RAMP_START))
	else:
		# A player already on the gangway need not backtrack down it.
		var at := RAMP_START.lerp(RAMP_END,clampf(inverse_lerp(RAMP_START.x,RAMP_END.x,p.x),0.0,1.0))
		route.append(to_global(at))
	route.append(to_global(RAMP_END))
	route.append(deck_position())
	return route


func deck_position() -> Vector3:
	return _boat.to_global(DECK)


func deck_entry_position() -> Vector3:
	return _boat.to_global(DECK_ENTRY)


func open_angle() -> float:
	return atan2(RAMP_END.y-RAMP_START.y,RAMP_END.x-RAMP_START.x)


func depart(clock: float,sailing_seconds: float) -> void:
	var fold := smoothstep(BOARD_PAUSE,BOARD_PAUSE+FOLD_SECONDS,clock)
	_gangway.rotation.z = lerpf(open_angle(),FOLDED_ANGLE,fold)
	for collider in _ramp_shapes:
		if collider.disabled != (fold > .0):
			collider.set_deferred("disabled",fold > .0)
	# Fully stow the dock-owned gangway before moving the hull. No bob
	# when moored, so the fixed deck lip stays flush with the far tread.
	var progress := clampf((clock-BOARD_PAUSE-FOLD_SECONDS)/sailing_seconds,0.0,1.0)
	var sail := smoothstep(0.0,1.0,progress)
	_boat.position = DOCK_ORIGIN + Vector3(.72*sail,sin(sail*3.2)*.026,8.6*sail)
	_boat.rotation.z = sin(sail*3.2)*.006


func _mat(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = .88
		_materials[color] = material
	return _materials[color]


func _block(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	item.mesh = mesh
	item.material_override = _mat(color)
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	item.position = at
	return item


func _label(parent: Node3D, at: Vector3, caption: String, pixel: float, yaw: float) -> void:
	var sign := Label3D.new()
	sign.text = caption
	sign.font_size = 38
	sign.pixel_size = pixel
	sign.outline_size = 0
	sign.modulate = CREAM
	parent.add_child(sign)
	sign.position = at
	sign.rotation.y = yaw


static func sailing_card(parent: Node, destination: String) -> ColorRect:
	var screen := ColorRect.new()
	screen.name = "FerryCrossing"
	screen.color = Color("#123646ee")
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", 10)
	center.add_child(words)
	for row in [["WILLOWBROOK FERRY",18,Color("#fbd499")],["Sailing to "+destination,32,Color.WHITE],["Across the bay",18,Color("#b9e6eb")]]:
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.text = row[0]
		label.add_theme_font_size_override("font_size",row[1])
		label.add_theme_color_override("font_color",row[2])
		words.add_child(label)
	screen.modulate.a = 0.0
	var reveal := screen.create_tween()
	reveal.tween_interval(.21)
	reveal.tween_property(screen,"modulate:a",1.0,.28)
	return screen
