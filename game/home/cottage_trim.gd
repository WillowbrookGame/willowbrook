extends RefCounted
## Cosmetic finishing only. All structural collisions and editable room
## origins stay on the authored home shells.
const IVORY := Color("fff2d6")
const WOOD := Color("95552f")
const HONEY := Color("e1a258")
const HUES := [Color("428980"),Color("657ab2"),Color("ba646e")]
var brush := SurfaceTool.new()


func _stamp(shape: PrimitiveMesh, at: Vector3, tint: Color, angle := 0.0) -> void:
	var data := shape.get_mesh_arrays()
	var turn := Basis(Vector3.BACK,angle)
	for i: int in data[Mesh.ARRAY_INDEX]:
		brush.set_normal(turn * data[Mesh.ARRAY_NORMAL][i])
		brush.set_color(tint)
		brush.add_vertex(at + turn * data[Mesh.ARRAY_VERTEX][i])


func _bar(x: float,y: float,z: float,w: float,h: float,d: float,tint: Color,angle := 0.0) -> void:
	var cube := BoxMesh.new()
	cube.size = Vector3(w,h,d)
	_stamp(cube,Vector3(x,y,z),tint,angle)


func _pine(x: float, y: float, scale_: float, tint: Color) -> void:
	for i in 2:
		var cone := CylinderMesh.new()
		cone.radial_segments = 7
		cone.rings = 0
		cone.top_radius = 0
		cone.bottom_radius = (.27-.06*i)*scale_
		cone.height = .52*scale_
		_stamp(cone,Vector3(x,y+(.24+.23*i)*scale_,-4.74),tint.lightened(i*.09))


func _window(tint: Color) -> void:
	# A miniature view of the bay through painted sash windows.
	_bar(0,2.36,-4.805,3.55,1.8,.04,Color("80c8e2"))
	var sun := SphereMesh.new()
	sun.radius = .20
	sun.height = .40
	sun.radial_segments = 12
	sun.rings = 5
	_stamp(sun,Vector3(.91,2.88,-4.77),Color("ffda74"))
	for x in [-1.05,-.64,-.28]:
		_bar(x,2.89 if x == -.64 else 2.84,-4.765,.45,.13,.035,IVORY)
	for x in [-1.08,-.23,.7,1.15]:
		_bar(x,1.98,-4.748,.81,.81,.032,Color("67a29d"),PI*.25)
	_bar(0,1.84,-4.70,3.48,.57,.035,Color("4197af"))
	for i in 4:
		_bar(-.85+.48*i,1.97-.07*(i%2),-4.67,.19,.025,.012,Color("9bdddf"))
	_pine(-1.24,1.94,1.22,Color("22615b"))
	_pine(-.89,1.88,.88,Color("388264"))
	_pine(1.32,1.89,.99,Color("316d62"))
	_bar(0,1.66,-4.59,3.45,.39,.06,Color("86ad59"))
	for x in [-1.72,0.0,1.72]:
		_bar(x,2.36,-4.52,.09,1.87,.09,IVORY)
	for y in [1.46,2.38,3.27]:
		_bar(0,y,-4.52,3.60,.085,.09,IVORY)
	_bar(0,1.37,-4.57,4.27,.14,.37,WOOD)
	_bar(0,3.49,-4.55,4.72,.082,.085,WOOD)
	for side in [-1,1]:
		for i in 5:
			var x: float = side*(1.48+.135*i)
			_bar(x,2.50,-4.47-.026*(i%2),.14,1.95-.065*(i%2),.09,tint.lightened(.12*(i%2)))
		_bar(1.75*side,2.22,-4.39,.71,.12,.08,HONEY)
		_bar(2.37*side,3.49,-4.55,.13,.13,.13,HONEY,PI*.25)


func build(room: Node3D,index: int) -> void:
	var hue: Color = HUES[index]
	brush.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A staggered oak floor with narrow shadow seams. The existing floor
	# stays in place under the boards and still owns the floor collider.
	var seams := StandardMaterial3D.new()
	seams.albedo_color = Color("985e40")
	room.get_node("Floor").material_override = seams
	for row in 16:
		var x := -6.0
		for joint in range(5):
			var length := minf(12.0, 2.0+.66*(row%3)) if joint == 0 else minf(3.5,6.0-x)
			if length < .02: break
			var shade := Color("d7a575").lightened(.028*((joint*5+row*7)%5))
			_bar(x+length*.5,-.009,-4.6875+.625*row,length-.014,.022,.614,shade)
			x += length
	var back := StandardMaterial3D.new()
	back.albedo_color = hue.lightened(.68)
	room.get_node("BackWall").material_override = back
	_bar(0,.6,-4.872,11.86,1.19,.068,hue.lightened(.23))
	for j in 23:
		_bar((j-11)*.51,.63,-4.816,.055,1.13,.044,hue.lightened(.37))
	for y in [.1,1.20,3.90]:
		_bar(0,y,-4.82,11.85,.13,.13,IVORY)
	for side in [-1,1]:
		var x: float = 3.92*side
		_bar(x,2.57,-4.84,1.53,1.57,.091,WOOD)
		_bar(x,2.57,-4.77,1.38,1.42,.07,IVORY)
		_bar(x,2.54,-4.71,1.17,1.20,.06,hue)
		for j in 5:
			var a := TAU*j/5
			_bar(x+sin(a)*.262,2.56+cos(a)*.262,-4.658,.18,.34,.05,IVORY,-a)
		_bar(x,2.56,-4.60,.25,.25,.09,HONEY,PI*.25)
	_window(hue)
	var mesh := MeshInstance3D.new()
	mesh.name = "CottageTrim"
	mesh.mesh = brush.commit()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = .94
	mesh.material_override = paint
	room.add_child(mesh)
	brush.clear()
