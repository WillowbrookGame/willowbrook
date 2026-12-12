extends Node3D
## One little municipal hall, tucked into the space between Salon and the Yard.
## Trim is batched by color; only the shell has collision.
const ROUTE := preload("res://game/network/browser/city_hall_route.json")
const PLASTER := Color("efdebc")
const EDGE := Color("fff4db")
const TEAL := Color("315f5e")
const GREEN := Color("4b8273")
const STONE := Color("bdb5a5")
const OAK := Color("a86846")
const GOLD := Color("e6b458")
const GLASS := Color("77b4b5")
const DEEP := Color("29494c")
var _faces: Dictionary = {}


static func install(town: Node3D) -> void:
	var hall := new()
	hall.name = "CityHall"
	town.add_child(hall)
	hall.position = Vector3(ROUTE.data.door[0],0,ROUTE.data.door[1])
	hall._build()


func _build() -> void:
	_box(Vector3(0,1.94,-3.65),Vector3(6.45,3.88,7.37),PLASTER)
	_box(Vector3(0,.23,-3.64),Vector3(6.54,.46,7.46),STONE)
	_box(Vector3(0,3.72,-3.67),Vector3(6.58,.21,7.58),EDGE)
	_roof()
	for side in [-1.,1.]:
		_box(Vector3(side*3.06,1.94,.06),Vector3(.23,3.88,.19),EDGE)
		_box(Vector3(side*2.22,1.65,.09),Vector3(1.40,1.48,.13),EDGE)
		_box(Vector3(side*2.22,1.65,.17),Vector3(1.22,1.27,.088),GLASS)
		_box(Vector3(side*2.22,1.65,.227),Vector3(.05,1.29,.025),EDGE)
		_box(Vector3(side*2.22,1.65,.227),Vector3(1.22,.057,.023),EDGE)
		_box(Vector3(side*2.22,.89,.16),Vector3(1.55,.11,.32),STONE)
		_box(Vector3(side*1.06,1.53,.115),Vector3(.145,3.04,.28),EDGE)
		_box(Vector3(side*.41,1.71,.226),Vector3(.62,.99,.10),GLASS)
		_box(Vector3(side*.41,1.71,.282),Vector3(.63,.05,.04),EDGE)
		_box(Vector3(side*.10,1.14,.233),Vector3(.076,.284,.082),GOLD)
		_box(Vector3(side*1.33,2.29,.18),Vector3(.11,.41,.14),DEEP)
		_box(Vector3(side*1.33,2.29,.27),Vector3(.09,.23,.073),GOLD)
		for z in [-2.38,-5.62]:
			_box(Vector3(side*3.235,1.72,z),Vector3(.12,1.49,1.43),EDGE)
			_box(Vector3(side*3.305,1.72,z),Vector3(.06,1.27,1.21),GLASS)
			_box(Vector3(side*3.344,1.72,z),Vector3(.04,.056,1.25),EDGE)
	_box(Vector3(0,1.32,.105),Vector3(1.97,2.62,.20),TEAL)
	_box(Vector3(0,2.99,.16),Vector3(2.35,.24,.40),EDGE)
	_box(Vector3(0,3.31,.19),Vector3(2.93,.43,.16),DEEP)
	_box(Vector3(0,3.07,.22),Vector3(2.95,.037,.126),GOLD)
	_box(Vector3(0,3.55,.22),Vector3(2.95,.037,.126),GOLD)
	_box(Vector3(0,.079,.86),Vector3(3.45,.09,2.40),STONE)
	for x in [-1.35,-.45,.45,1.35]:
		_box(Vector3(x,.128,1.24),Vector3(.86,.02,1.14),EDGE)
	_box(Vector3(0,.145,.72),Vector3(1.85,.028,.66),GREEN)
	_flush()
	_sign("CITY HALL",Vector3(0,3.31,.282),Color("fff4ce"),62,.006)
	_sign("Willowbrook",Vector3(0,2.774,.272),GOLD,36,.005)
	_solid(Vector3(0,1.99,-3.66),Vector3(6.45,3.99,7.36))
	_solid(Vector3(0,2.65,-3.65),Vector3(6.78,4.43,7.70))


func _roof() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = TEAL
	mat.roughness = .91
	var a := Vector3(-3.4,3.81,.33)
	var b := Vector3(3.4,3.81,.33)
	var c := Vector3(3.4,3.81,-7.61)
	var d := Vector3(-3.4,3.81,-7.61)
	var e := Vector3(0,5.26,.33)
	var f := Vector3(0,5.26,-7.61)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Godot uses clockwise triangles; keep the gables and slopes opaque.
	for point in [a,b,e,c,d,f,a,e,f,a,f,d,e,b,c,e,c,f]:
		surface.add_vertex(point)
	surface.generate_normals()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var panel := MeshInstance3D.new()
	panel.mesh = surface.commit()
	panel.material_override = mat
	add_child(panel)
	_box(Vector3(0,5.25,-3.64),Vector3(.20,.14,8.05),DEEP)
	_box(Vector3(0,4.02,.355),Vector3(.87,.27,.062),GREEN)
	_sign("WB",Vector3(0,4.03,.405),EDGE,33,.006)


func _box(at: Vector3, size: Vector3, tint: Color) -> void:
	if not _faces.has(tint): _faces[tint] = []
	_faces[tint].append(Transform3D(Basis.from_scale(size),at))


func _flush() -> void:
	for tint: Color in _faces:
		var unit := BoxMesh.new()
		unit.size = Vector3.ONE
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		material.roughness = .87
		unit.material = material
		var surface := MultiMesh.new()
		surface.transform_format = MultiMesh.TRANSFORM_3D
		surface.mesh = unit
		surface.instance_count = _faces[tint].size()
		for i in surface.instance_count: surface.set_instance_transform(i,_faces[tint][i])
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = surface
		add_child(batch)
	_faces.clear()


func _solid(at: Vector3,size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	body.position = at
	var holder := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	holder.shape = shape
	body.add_child(holder)


func _sign(text: String, at: Vector3, tint: Color, font: int, pixels: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = font
	label.modulate = tint
	label.pixel_size = pixels
	label.outline_size = 0
	add_child(label)
	label.position = at
