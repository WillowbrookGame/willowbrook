extends "res://game/interiors/room_art.gd"
## Small-town reception room. The original hall shell and desk collider are
## retained; decoration is static and batched, with no lamps casting shadows.

const ROUTE := preload("res://game/network/browser/city_hall_route.json")
const FINISH := preload("res://game/city_hall/civic_finishes.gdshader")
const PLANT_POT := preload("res://game/nursery/art/terracotta-pot.glb")
const PLANT_FLOWERS := preload("res://game/nursery/art/red-flower.glb")
const CREAM := Color("f5e6c5")
const LINEN := Color("faf0d5")
const LIMEWASH := Color("e8d7b8")
const WALNUT := Color("765041")
const WOOD := Color("aa734d")
const LIGHT_WOOD := Color("c58e5e")
const DARK_WOOD := Color("55392f")
const BRASS := Color("e5b975")
const TEAL_DEEP := Color("21514c")
const TEAL := Color("326d62")
const TEAL_LIGHT := Color("5b9080")
const GREEN := Color("8ea677")
const SKY := Color("c0d8cf")
const ROSE := Color("dc996e")
const INK := Color("2b4944")
var _static: Dictionary = {}


func _build_special_room(_id: String, _profile: Dictionary) -> bool:
	var world := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world == null:
		for child in get_children():
			if child is WorldEnvironment: world = child
	if world != null:
		world.environment.ambient_light_color = Color("fff2db")
		world.environment.ambient_light_energy = .84
	for child in get_children():
		if child is DirectionalLight3D:
			child.light_color = Color("fff6e5")
			child.light_energy = .38
	room_shell(6.5,6.5,LIMEWASH)
	(get_node("Floor") as MeshInstance3D).material_override = _finish(0)
	_surface_box("WoolAisleRunner",Vector3(0,.009,1.11),Vector3(3.08,.012,9.63),1)
	_surface_box("CreamBeadboardCeiling",Vector3(0,4.108,0),Vector3(13.4,.16,13.25),3)
	_architecture()
	_public_bench(-1.)
	_public_bench(1.)
	_counter()
	_civic_wall()
	_exit_trim()
	_finish_batch()
	var npc_at := Vector3(ROUTE.data.mayor[0],0,ROUTE.data.mayor[1])
	conversation_actor = piece("neighbors/mayor",npc_at,Vector3(0,1.78,0),0,false)
	_play_idle(conversation_actor)
	return true


# The broad original shell stays in charge of walls, physics, and the exit mat.
# The framed side windows are furnished separately rather than blocking the seal.
func window_at(_x: float,_z: float) -> void:
	pass


func exit_mat(z: float) -> void:
	_batch_box(Vector3(0,.022,z),Vector3(2.44,.021,.74),TEAL_DEEP)
	for side in [-1.,1.]:
		_batch_box(Vector3(side*1.143,.035,z),Vector3(.042,.013,.70),BRASS)
	_batch_box(Vector3(0,.039,z-.113),Vector3(.105,.013,.31),CREAM)
	_batch_box(Vector3(-.084,.041,z+.075),Vector3(.143,.014,.073),CREAM,PI*.25)
	_batch_box(Vector3(.084,.041,z+.075),Vector3(.143,.014,.073),CREAM,-PI*.25)


func _architecture() -> void:
	for side in [-1.,1.]:
		_batch_box(Vector3(side*6.493,.55,0),Vector3(.055,1.1,13.0),TEAL)
		_batch_box(Vector3(side*6.453,.11,0),Vector3(.09,.22,13.08),TEAL_DEEP)
		_batch_box(Vector3(side*6.451,1.105,0),Vector3(.12,.13,13.15),LIGHT_WOOD)
		_batch_box(Vector3(side*6.423,1.188,0),Vector3(.09,.032,13.18),CREAM)
		_batch_box(Vector3(side*6.451,3.898,0),Vector3(.14,.21,13.32),LINEN)
		for n in 11:
			_batch_box(Vector3(side*6.456,.606,-5.85+1.17*n),Vector3(.038,.86,.062),TEAL_LIGHT)
		for z in [-3.45,3.41]:
			_window(Vector3(side*6.424,2.53,z),-side*PI*.5)
		for z in [-1.66,1.92]:
			_drop_light(Vector3(side*3.93,3.98,z))
		_batch_box(Vector3(side*4.02,.518,6.45),Vector3(4.96,1.035,.058),TEAL)
		_batch_box(Vector3(side*4.01,.108,6.421),Vector3(4.98,.216,.093),TEAL_DEEP)
		_batch_box(Vector3(side*4.0,1.10,6.422),Vector3(4.98,.145,.14),LIGHT_WOOD)
	_batch_box(Vector3(0,.55,-6.468),Vector3(13.04,1.1,.072),TEAL)
	_batch_box(Vector3(0,.10,-6.423),Vector3(13.02,.20,.113),TEAL_DEEP)
	_batch_box(Vector3(0,1.108,-6.410),Vector3(13.0,.13,.132),LIGHT_WOOD)
	_batch_box(Vector3(0,3.897,-6.452),Vector3(13.0,.24,.143),LINEN)
	for n in 11:
		_batch_box(Vector3(-5.85+n*1.17,.606,-6.421),Vector3(.063,.86,.04),TEAL_LIGHT)
	for z in [-4.45,.07,4.44]:
		_batch_box(Vector3(0,3.966,z),Vector3(13.14,.19,.229),LIGHT_WOOD)
		_batch_box(Vector3(0,3.85,z),Vector3(13.14,.049,.153),WOOD)


func _window(at: Vector3, yaw: float) -> void:
	_local_box(at,yaw,Vector3(0,0,0),Vector3(2.18,1.96,.17),WALNUT)
	_local_box(at,yaw,Vector3(0,0,.093),Vector3(2.04,1.78,.073),LINEN)
	var pane := MeshInstance3D.new()
	var glass := QuadMesh.new()
	glass.size = Vector2(1.83,1.57)
	pane.mesh = glass
	pane.material_override = _finish(2)
	add_child(pane)
	pane.position = at+Vector3(0,0,.136).rotated(Vector3.UP,yaw)
	pane.rotation.y = yaw
	_local_box(at,yaw,Vector3(0,.44,.151),Vector3(1.85,.065,.040),CREAM)
	_local_box(at,yaw,Vector3(0,-.12,.154),Vector3(.084,1.39,.045),LINEN)
	_local_box(at,yaw,Vector3(0,-.93,.115),Vector3(2.37,.114,.37),LIGHT_WOOD)
	_local_box(at,yaw,Vector3(0,.97,.062),Vector3(2.40,.16,.25),CREAM)


func _drop_light(at: Vector3) -> void:
	_batch_box(at+Vector3(0,-.07,0),Vector3(.23,.13,.23),WALNUT)
	_batch_box(at+Vector3(0,-.20,0),Vector3(.052,.30,.054),BRASS)
	_batch_box(at+Vector3(0,-.41,0),Vector3(.40,.15,.37),TEAL_DEEP)
	_batch_box(at+Vector3(0,-.50,0),Vector3(.343,.074,.326),LINEN)
	_batch_box(at+Vector3(0,-.53,0),Vector3(.27,.045,.26),BRASS)


func _public_bench(side: float) -> void:
	var at := Vector3(side*5.42,0,2.24)
	var yaw := -side*PI*.5
	_local_box(at,yaw,Vector3(0,.454,0),Vector3(2.64,.139,.77),WOOD)
	_local_box(at,yaw,Vector3(0,.541,.031),Vector3(2.31,.09,.703),TEAL_LIGHT if side<0 else GREEN)
	_local_box(at,yaw,Vector3(0,.764,-.361),Vector3(2.44,.56,.094),WALNUT)
	for x in [-1.15,1.15]:
		_local_box(at,yaw,Vector3(x,.248,0),Vector3(.131,.49,.62),DARK_WOOD)
		_local_box(at,yaw,Vector3(x,.610,.056),Vector3(.152,.14,.64),LIGHT_WOOD)
		_local_box(at,yaw,Vector3(x,.82,-.362),Vector3(.128,.67,.11),LIGHT_WOOD)
	_local_box(at,yaw,Vector3(0,1.055,-.362),Vector3(2.56,.112,.15),LIGHT_WOOD)
	for x in [-.81,-.41,0.,.41,.81]:
		_local_box(at,yaw,Vector3(x,.855,-.301),Vector3(.063,.33,.021),LIGHT_WOOD)
	# Off the central runner; touch players can still circle the seating.
	body_box(self,at+Vector3(0,.566,0),Vector3(.84,1.132,2.68),3)
	var planter := Vector3(side*5.67,0,4.54)
	var pot := PLANT_POT.instantiate() as Node3D
	pot.name = "NurseryPot"
	add_child(pot)
	pot.position = planter
	# The .376m rim fits the original .71m floor footprint and collider.
	pot.scale = Vector3.ONE*1.88
	var flowers := PLANT_FLOWERS.instantiate() as Node3D
	flowers.name = "NurseryFlowers"
	add_child(flowers)
	flowers.position = planter+Vector3(0,.294,0)
	flowers.scale = Vector3(1.24,1.88,1.24)
	flowers.rotation.y = side*.17
	body_box(self,planter+Vector3(0,.32,0),Vector3(.71,.64,.71),3)


func _counter() -> void:
	# Same contact volume as the original front desk. A low inset section
	# in the public-facing counter lets smaller avatars see the Mayor.
	body_box(self,Vector3(0,.49,-4.17),Vector3(4.24,.98,.76),3)
	_batch_box(Vector3(0,.118,-4.17),Vector3(4.30,.236,.78),DARK_WOOD)
	_batch_box(Vector3(0,.404,-4.17),Vector3(4.24,.57,.74),WOOD)
	for side in [-1.,1.]:
		_batch_box(Vector3(side*1.56,.734,-4.17),Vector3(1.12,.521,.74),WOOD)
		_batch_box(Vector3(side*1.57,.999,-4.17),Vector3(1.23,.159,.87),WALNUT)
		_batch_box(Vector3(side*1.56,1.047,-4.17),Vector3(1.24,.075,.88),LIGHT_WOOD)
		_batch_box(Vector3(side*1.55,.58,-3.785),Vector3(.939,.626,.06),DARK_WOOD)
		_batch_box(Vector3(side*1.55,.59,-3.746),Vector3(.814,.505,.029),TEAL_DEEP)
		_batch_box(Vector3(side*1.55,.807,-3.724),Vector3(.813,.027,.015),BRASS)
		_batch_box(Vector3(side*2.073,.532,-3.771),Vector3(.15,.907,.12),WALNUT)
		_batch_box(Vector3(side*1.03,.422,-3.772),Vector3(.118,.685,.123),WALNUT)
	_batch_box(Vector3(0,.706,-4.17),Vector3(2.06,.104,.855),LIGHT_WOOD)
	_batch_box(Vector3(0,.654,-3.747),Vector3(2.14,.049,.051),WALNUT)
	_batch_box(Vector3(0,.39,-3.777),Vector3(1.72,.364,.041),DARK_WOOD)
	_batch_box(Vector3(0,.399,-3.749),Vector3(1.61,.248,.032),TEAL_DEEP)
	_text("WELCOME",Vector3(0,.398,-3.728),30,.0056,BRASS)
	_batch_box(Vector3(-1.58,1.108,-4.18),Vector3(.58,.067,.43),WALNUT)
	_batch_box(Vector3(-1.58,1.149,-4.16),Vector3(.51,.046,.355),CREAM)
	_batch_box(Vector3(-1.58,1.175,-4.16),Vector3(.034,.022,.355),BRASS)
	for x in [-1.725,-1.422]:
		for n in 3:
			_batch_box(Vector3(x,1.175,-4.27+.078*n),Vector3(.143,.006,.009),WOOD)
	_disk(Vector3(1.57,1.097,-4.067),.152,.035,TEAL_DEEP,false)
	_disk(Vector3(1.57,1.145,-4.067),.114,.063,BRASS,false)
	_disk(Vector3(1.57,1.195,-4.067),.046,.046,BRASS,false)


func _civic_wall() -> void:
	_batch_box(Vector3(0,2.37,-6.41),Vector3(3.97,2.865,.11),WALNUT)
	_batch_box(Vector3(0,2.37,-6.337),Vector3(3.73,2.63,.061),TEAL_DEEP)
	_batch_box(Vector3(0,3.644,-6.297),Vector3(3.37,.048,.021),BRASS)
	_batch_box(Vector3(0,1.19,-6.298),Vector3(3.32,.044,.020),BRASS)
	for side in [-1.,1.]:
		_batch_box(Vector3(side*1.71,2.415,-6.295),Vector3(.045,2.426,.018),BRASS)
		_batch_box(Vector3(side*2.25,2.5,-6.415),Vector3(.126,2.55,.10),LIGHT_WOOD)
	var at := Vector3(0,2.94,-6.274)
	_disk(at,.686,.073,BRASS)
	_disk(at+Vector3(0,0,.048),.596,.030,CREAM)
	_disk(at+Vector3(0,0,.074),.533,.030,TEAL)
	_seal_glyph(at+Vector3(0,0,.091))
	_text("MAYOR'S DESK",Vector3(0,2.008,-6.287),36,.012,CREAM)
	_text("W I L L O W B R O O K",Vector3(0,1.681,-6.288),29,.007,BRASS)
	_board(Vector3(-4.20,2.4,-6.383),"COMMUNITY BOARD",
		[["PARK MOWING","Apply at this desk\nPick up the mower in the park",ROSE],["MOWING CLASSES","Ask the Mayor about training",SKY]])
	_board(Vector3(4.20,2.4,-6.383),"AROUND TOWN",
		[["TREASURE HUNT","Find eight hidden treasures\nTalk to the Mayor to start",SKY],["HUNT CHAMPIONS","See scores at the Village Green",GREEN]])


func _board(at: Vector3,title: String, notices: Array) -> void:
	_batch_box(at,Vector3(3.42,2.33,.139),WALNUT)
	_batch_box(at+Vector3(0,0,.078),Vector3(3.21,2.105,.033),TEAL_DEEP)
	_text(title,at+Vector3(0,.852,.108),34,.0089,BRASS)
	for i in notices.size():
		var card: Array = notices[i]
		var y := .246-.858*i
		_batch_box(at+Vector3(0,y,.100),Vector3(2.94,.750,.023),CREAM)
		# Filing color sits in its own left gutter, away from any lettering.
		_batch_box(at+Vector3(-1.343,y,.116),Vector3(.064,.554,.012),card[2])
		for pin in [-1.16,1.22]:
			_batch_box(at+Vector3(pin,y+.284,.125),Vector3(.043,.043,.025),BRASS)
		_text(card[0],at+Vector3(.045,y+.178,.142),30,.0077,INK)
		_text(card[1],at+Vector3(.045,y-.127,.142),26,.0064,INK)


func _exit_trim() -> void:
	for side in [-1.,1.]:
		_batch_box(Vector3(side*1.542,1.62,6.53),Vector3(.174,3.21,.115),WALNUT)
		_batch_box(Vector3(side*1.607,1.62,6.467),Vector3(.073,3.2,.067),LIGHT_WOOD)
		_batch_box(Vector3(side*1.549,.14,6.454),Vector3(.231,.28,.123),TEAL_DEEP)
	_batch_box(Vector3(0,3.29,6.503),Vector3(3.27,.232,.184),WALNUT)
	_batch_box(Vector3(0,3.442,6.495),Vector3(3.46,.074,.173),LIGHT_WOOD)
	_batch_box(Vector3(0,3.29,6.402),Vector3(1.98,.318,.031),TEAL_DEEP)
	# Inward-facing lettering only; the normal chase view at spawn is often
	# behind this portal header and should never render backward letters.
	var way_out := _text("TOWN EXIT",Vector3(0,3.29,6.383),32,.0088,CREAM)
	way_out.rotation.y = PI
	# Painted teal doors match the street face. This inward-only surface
	# never occludes the default chase camera when it starts outside the jamb.
	var door := MeshInstance3D.new()
	door.name = "InwardExitDoor"
	var leaf := QuadMesh.new()
	leaf.size = Vector2(2.985,3.20)
	door.mesh = leaf
	door.material_override = _finish(4)
	add_child(door)
	door.position = Vector3(0,1.60,6.615)
	door.rotation.y = PI


func _seal_glyph(at: Vector3) -> void:
	# Willow branches above a single meander of the brook. Geometry keeps
	# the seal crisp when zoomed in and does not need another texture.
	var shapes: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(-.37,-.25),Vector2(-.16,-.17),Vector2(.03,-.20),Vector2(.21,-.245),Vector2(.40,-.18),Vector2(.37,-.27),Vector2(.18,-.31),Vector2(.01,-.27),Vector2(-.19,-.24)]),
		PackedVector2Array([Vector2(-.035,-.18),Vector2(.037,-.18),Vector2(.021,.33),Vector2(-.014,.34)]),
	]
	for flank in [-1.,1.]:
		for n in 3:
			var y := -.04+.123*n
			var x := .06+.033*(2-n)
			shapes.append(PackedVector2Array([Vector2(0,y),Vector2(flank*x,y+.129),Vector2(flank*(x+.165),y+.162),Vector2(flank*(x+.104),y+.063)]))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for shape in shapes:
		for i in range(1,shape.size()-1):
			for p: Vector2 in [shape[0],shape[i],shape[i+1]]:
				st.add_vertex(Vector3(p.x,p.y,0))
	st.generate_normals()
	var material := StandardMaterial3D.new()
	material.albedo_color = CREAM
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mark := MeshInstance3D.new()
	mark.mesh = st.commit()
	mark.material_override = material
	add_child(mark)
	mark.position = at


func _text(name_: String, at: Vector3, fontsize: int, pixel: float, tint: Color) -> Label3D:
	var text := label_3d(name_,at,fontsize,false)
	text.pixel_size = pixel
	text.double_sided = false
	text.modulate = tint
	text.outline_size = 0
	return text


func _finish(style: int) -> ShaderMaterial:
	var coat := ShaderMaterial.new()
	coat.shader = FINISH
	coat.set_shader_parameter("surface_style",style)
	return coat


func _surface_box(name_: String, at: Vector3, size: Vector3, style: int) -> void:
	var panel := box(name_,at,size,Color.WHITE)
	panel.material_override = _finish(style)


func _disk(at: Vector3, radius: float, depth: float, tint: Color, upright := true) -> void:
	var marker := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.radial_segments = 32 if upright else 12
	disc.rings = 1
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = depth
	disc.material = _flat(tint)
	marker.mesh = disc
	add_child(marker)
	marker.position = at
	if upright: marker.rotation.x = PI*.5


func _flat(colour: Color) -> StandardMaterial3D:
	if not materials.has(colour):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = colour
		mat.roughness = .87
		materials[colour] = mat
	return materials[colour]


func _batch_box(at: Vector3, size: Vector3, tint: Color, yaw := 0.) -> void:
	if not _static.has(tint): _static[tint] = []
	_static[tint].append(Transform3D(Basis(Vector3.UP,yaw)*Basis.from_scale(size),at))


func _local_box(origin: Vector3, yaw: float, offset: Vector3, size: Vector3, tint: Color) -> void:
	_batch_box(origin+offset.rotated(Vector3.UP,yaw),size,tint,yaw)


func _finish_batch() -> void:
	# 176-ish trim pieces, but only one inexpensive draw per color.
	for tint: Color in _static:
		var piece_mesh := BoxMesh.new()
		piece_mesh.size = Vector3.ONE
		piece_mesh.material = _flat(tint)
		var bundle := MultiMesh.new()
		bundle.transform_format = MultiMesh.TRANSFORM_3D
		bundle.mesh = piece_mesh
		bundle.instance_count = _static[tint].size()
		for i in bundle.instance_count: bundle.set_instance_transform(i,_static[tint][i])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = bundle
		add_child(instance)
	_static.clear()
