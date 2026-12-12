extends StaticBody3D
## A little canvas market stall. Bake the colored wood and fabric into
## a single mesh so a distant shop only needs one surface and its signs.
const BOOK := preload("res://game/network/browser/fashion.json")
const WOOD := Color("915131")
const GOLD := Color("ffb743")
const PAPER := Color("fff2cf")
const SPRUCE := Color("17685b")
const ROSE := Color("ed6155")
var builder := SurfaceTool.new()


func _block(at: Vector3, size_: Vector3, tint: Color, tilt := 0.0) -> void:
	var box := BoxMesh.new()
	box.size = size_
	var a := box.get_mesh_arrays()
	var basis_ := Basis(Vector3.RIGHT,tilt)
	for i: int in a[Mesh.ARRAY_INDEX]:
		builder.set_color(tint)
		builder.set_normal(basis_ * a[Mesh.ARRAY_NORMAL][i])
		builder.add_vertex(at + basis_ * a[Mesh.ARRAY_VERTEX][i])


func _sign(caption: String, y: float, z: float, scale_: float) -> void:
	var label := Label3D.new()
	label.text = caption
	label.font_size = 72
	label.pixel_size = scale_
	label.outline_size = 5
	label.outline_modulate = Color("15473f")
	label.modulate = PAPER
	label.position = Vector3(0,y,z)
	label.visibility_range_end = 34
	add_child(label)


func _ready() -> void:
	position = Vector3(BOOK.data.stall[0],0,BOOK.data.stall[1])
	rotation.y = .74
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.65,2.68,1.62)
	collision.shape = shape
	collision.position.y = 1.34
	add_child(collision)
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	_block(Vector3(0,.47,0),Vector3(3.6,.92,1.6),SPRUCE)
	_block(Vector3(0,.96,0),Vector3(3.8,.13,1.75),WOOD)
	_block(Vector3(0,.12,0),Vector3(3.68,.1,1.7),GOLD)
	for side in [-1,1]:
		_block(Vector3(1.71*side,1.72,0),Vector3(.16,3.4,.16),WOOD)
		_block(Vector3(1.71*side,2.33,0),Vector3(.22,.12,.22),GOLD)
	_block(Vector3(0,2.35,0),Vector3(3.5,.07,.07),WOOD)
	for i in 9:
		var color_ := ROSE if i%2 == 0 else PAPER
		var x := (i-4)*.46
		_block(Vector3(x,3.06,0),Vector3(.46,.12,2.54),color_,.29)
		_block(Vector3(x,2.6,1.19),Vector3(.46,.31,.12),color_)
	_block(Vector3(0,3.22,1.1),Vector3(3.52,.78,.18),GOLD)
	_block(Vector3(0,3.22,1.19),Vector3(3.4,.66,.1),SPRUCE)
	_sign("CLOVER & CO.",3.22,1.26,.0056)
	_sign("Clothes   •   Try on",.51,.83,.0045)
	for i in 3:
		var x := (i-1)*1.03
		var cloth: Color = [Color("f0a32f"),Color("568bd8"),Color("e55e8a")][i]
		_block(Vector3(x,2.25,0),Vector3(.06,.23,.07),GOLD)
		_block(Vector3(x,1.78,0),Vector3(.61,.78,.16),cloth)
		_block(Vector3(x,2.01,0),Vector3(.94,.29,.13),cloth)
		_block(Vector3(x,2.12,.09),Vector3(.24,.12,.04),PAPER)
		_block(Vector3(x,1.51,.09),Vector3(.62,.075,.04),PAPER)
		for j in 3:
			_block(Vector3(x,1.08+j*.085,.49),Vector3(.72,.079,.48),[PAPER,SPRUCE,cloth][j])
	var cloth_mesh := MeshInstance3D.new()
	cloth_mesh.mesh = builder.commit()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	cloth_mesh.material_override = paint
	add_child(cloth_mesh)
	builder.clear()


func near(player: CharacterBody3D) -> bool:
	return player.is_on_floor() and player.global_position.distance_to(global_position) <= float(BOOK.data.radius)-.12
