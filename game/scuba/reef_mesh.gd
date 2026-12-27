extends RefCounted
## Solid, flat-colored parts batched into one unlit mesh.
var _surface := SurfaceTool.new()

func _init() -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func _tri(a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	var n := (b-a).cross(c-a).normalized()
	var lum := .65+.35*absf(n.dot(Vector3(-.4,.82,.41)))
	_surface.set_color(Color(color.r*lum,color.g*lum,color.b*lum))
	for v: Vector3 in [a,b,c]: _surface.add_vertex(v)

func _box(p: Vector3, size: Vector3, c: Color) -> void:
	for i in 3:
		var d := Vector3.ZERO
		var u := Vector3.ZERO
		var v := Vector3.ZERO
		d[i]=size[i]*.5
		u[(i+1)%3]=size[(i+1)%3]*.5
		v[(i+2)%3]=size[(i+2)%3]*.5
		for f: float in [-1.0,1.0]:
			var m: Vector3 = p+d*f
			_tri(m-u-v,m-u+v,m+u+v,c)
			_tri(m-u-v,m+u+v,m+u-v,c)

func _stem(a: Vector3,b: Vector3,r: float,t: float,color: Color,sides:=8) -> void:
	var axis := a.direction_to(b)
	var u := axis.cross(Vector3.RIGHT if absf(axis.x)<.8 else Vector3.UP).normalized()
	var v := axis.cross(u)
	var prev := u
	for i in range(1,sides+1):
		var dir := u*cos(TAU*i/sides)+v*sin(TAU*i/sides)
		var shade := color.lightened(.09) if i%3==0 else color
		_tri(a+prev*r,a+dir*r,b+prev*t,shade)
		_tri(a+dir*r,b+prev*t,b+dir*t,shade)
		_tri(a,a+dir*r,a+prev*r,color)
		_tri(b,b+dir*t,b+prev*t,color.lightened(.12))
		prev=dir

func _hoop(at: Vector3,r: float,wire: float,c: Color) -> void:
	var prev := at+Vector3.RIGHT*r
	for i in range(1,21):
		var pt := at+Vector3(cos(PI*i/10),sin(PI*i/10),0)*r
		_stem(prev,pt,wire,wire,c,6)
		prev=pt

func _mesh() -> ArrayMesh:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	_surface.set_material(mat)
	return _surface.commit()
