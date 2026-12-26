extends RefCounted
## Cache all the bevels, sand grains and fissures in a single canvas mesh.
## A stationary board costs one draw plus the layer numbers.
var mesh: ArrayMesh
var layers := []
var origin := Vector2.INF
var pitch := 0.
var vertices := PackedVector2Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()

func _polygon(points: PackedVector2Array,col: Color) -> void:
	var v := vertices.size()
	vertices.append_array(points)
	for i in points.size():
		colors.append(col)
		if i>=2:
			indices.append(v)
			indices.append(v+i-1)
			indices.append(v+i)

func _stone(rect: Rect2,col: Color,cut: float) -> void:
	var a := rect.position
	var b := rect.end
	_polygon([a+Vector2(cut,0),Vector2(b.x-cut,a.y),Vector2(b.x,a.y+cut),
		b-Vector2(0,cut),b-Vector2(cut,0),Vector2(a.x+cut,b.y),
		Vector2(a.x,b.y-cut),a+Vector2(0,cut)],col)

func _stroke(a: Vector2,b: Vector2,thickness: float,col: Color) -> void:
	var n := (a-b).orthogonal().normalized()*thickness*.5
	_polygon([a+n,b+n,b-n,a-n],col)

func _tile(i: int,n: int,rect: Rect2) -> void:
	var col := Color("f8c463") if n==1 else Color("a75b3c").lerp(Color("48394d"),.21*(n-2))
	_stone(rect,Color("623326"),4.)
	_stone(rect.grow(-1.65),col.darkened(.29),6.)
	var top := rect.grow(-2.)
	top.size.y -= 5.
	_stone(top,col.lightened(.29),6.)
	top.position.y += 2.
	top.size.y -= 2.
	_stone(top,col,6.)
	for j in 7:
		var spot := rect.position+Vector2(.16+.68*absf(sin(i*92+j*4.)),.15+.62*absf(cos(i*11+j*3.3)))*pitch
		var d := pitch*(.015+.017*(j%2))
		_polygon([spot-Vector2(d,0),spot-Vector2(.4*d,d),spot+Vector2(1.29*d,.2*d),spot+Vector2(.12*d,.95*d)],col.lightened(.22))
	if n>1:
		var end := top.position+Vector2(9.,0)
		for j in 4:
			var next := end+Vector2(.06 if j%2 else .1,.09 if j%2 else .04)*pitch
			_stroke(end,next,pitch*.038,col.darkened(.27))
			end = next
	else:
		for j in 3:
			var c := top.get_center()+Vector2(0,j*6-6)
			_stroke(c-Vector2(10,0),c+Vector2(10,0),3.,Color("ac6824"))

func draw_to(canvas: Control,r,start: Vector2,unit: float) -> void:
	if layers!=r.soil or origin!=start or pitch!=unit:
		origin = start
		pitch = unit
		layers = r.soil.duplicate()
		vertices.clear()
		colors.clear()
		indices.clear()
		mesh = null
		for i in r.goal:
			if layers[i]:
				var pos := start+Vector2(i%r.side,int(i/r.side))*unit
				_tile(i,layers[i],Rect2(pos,Vector2.ONE*unit))
		if not vertices.is_empty():
			mesh = ArrayMesh.new()
			var data := []
			data.resize(Mesh.ARRAY_MAX)
			data[Mesh.ARRAY_VERTEX] = vertices
			data[Mesh.ARRAY_COLOR] = colors
			data[Mesh.ARRAY_INDEX] = indices
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	if mesh:canvas.draw_mesh(mesh,null)
