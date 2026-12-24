extends RefCounted
## One indexed, vertex-painted mesh per batch. Bake a cool fill and a warm
## key into the facets so the track needs no shadow maps, textures or lights.
var vertices := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var xf := Transform3D.IDENTITY
const SUN := Vector3(-.48,.82,.31)
const INK := Color("#182345")
const ICE := Color("#90d6fb")
const SNOW := Color("#fffaf0")
const RED := Color("#fa325a")
const GOLD := Color("#ffc637")
const MINT := Color("#13edd3")

func _shade(normal: Vector3, color: Color) -> Color:
	var s := clampf(.43+.45*normal.dot(SUN)+.24*normal.y,0,1)
	return color*Color(.59+.45*s,.68+.34*s,.87+.13*s)

func tri(a: Vector3,b: Vector3,c: Vector3,col: Color) -> void:
	var i := vertices.size()
	for p in [a,b,c]:
		vertices.append(xf*p)
		colors.append(col)
		indices.append(i)
		i += 1

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color, col2 := Color.TRANSPARENT) -> void:
	var i := vertices.size()
	vertices.append(xf*a)
	vertices.append(xf*b)
	vertices.append(xf*c)
	vertices.append(xf*d)
	colors.append(col)
	colors.append(col)
	colors.append(col if col2.a==0 else col2)
	colors.append(col if col2.a==0 else col2)
	indices.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))

func box(p: Vector3, size: Vector3, color: Color, rot := Basis.IDENTITY) -> void:
	var axes := [rot.x,rot.y,rot.z]
	for i in 3:
		var a: Vector3 = axes[i]
		var u: Vector3 = axes[(i+1)%3]*size[(i+1)%3]*.5
		var v: Vector3 = axes[(i+2)%3]*size[(i+2)%3]*.5
		for side: int in [-1,1]:
			var o := p+a*side*size[i]*.5
			quad(o-u-v,o+u-v,o+u+v,o-u+v,_shade(xf.basis*a*side,color))

func bar(a: Vector3,b: Vector3,w: float,color: Color) -> void:
	var axis := (b-a).normalized()
	box((a+b)*.5,Vector3(w,w,a.distance_to(b)), color, Basis.looking_at(axis,Vector3.FORWARD if absf(axis.y)>.98 else Vector3.UP))

func cone(bottom: Vector3, height: float, r: float, top: float, color: Color, sides:=10, rot:=Basis.IDENTITY) -> void:
	var end := bottom+rot.y*height
	for i in sides:
		var a := rot*Vector3(cos(TAU*i/sides),0,sin(TAU*i/sides))
		var b := rot*Vector3(cos(TAU*(i+1)/sides),0,sin(TAU*(i+1)/sides))
		var n := ((a+b)*.5+rot.y*(r-top)/height).normalized()
		var c := _shade(xf.basis*n,color)
		if top>.001:
			quad(bottom+a*r,bottom+b*r,end+b*top,end+a*top,c)
			tri(end,end+a*top,end+b*top,_shade(xf.basis*rot.y,color))
		else:
			tri(bottom+a*r,bottom+b*r,end,c)
		if rot!=Basis.IDENTITY: tri(bottom,bottom+a*r,bottom+b*r,color.darkened(.32))

func ball(p: Vector3,r: Vector3,col: Color,n:=10) -> void:
	var rings := maxi(3,n/2)
	for k in rings:
		var t := PI*k/rings
		var u := PI*(k+1)/rings
		for i in n:
			var a := Vector3(cos(TAU*i/n),0,sin(TAU*i/n))
			var b := Vector3(cos(TAU*(i+1)/n),0,sin(TAU*(i+1)/n))
			var v := a*sin(t)+Vector3.UP*cos(t)
			var w := b*sin(t)+Vector3.UP*cos(t)
			var x := b*sin(u)+Vector3.UP*cos(u)
			var y := a*sin(u)+Vector3.UP*cos(u)
			quad(p+v*r,p+w*r,p+x*r,p+y*r,_shade(xf.basis*(v+w+x+y).normalized(),col))

func hoop(p: Vector3, r: float, w: float, col: Color, segments:=16) -> void:
	for i in segments:
		var a := Vector3.UP.rotated(Vector3.BACK,TAU*i/segments)
		var b := Vector3.UP.rotated(Vector3.BACK,TAU*(i+1)/segments)
		bar(p+a*r,p+b*r,w,col)

func present(p: Vector3, s: float, col: Color, ribbon:=GOLD) -> void:
	box(p,Vector3(.96,.87,.96)*s,col)
	box(p+Vector3.UP*.35*s,Vector3(1,.19,1)*s,col.lightened(.16))
	box(p,Vector3(1.018,.912,.17)*s,ribbon)
	box(p,Vector3(.17,.91,1.02)*s,ribbon)
	for side: int in [-1,1]:
		box(p+Vector3(.16*side,.55,0)*s,Vector3(.36,.13,.18)*s,ribbon,Basis(Vector3.BACK,side*.49))

func mesh() -> ArrayMesh:
	var out := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	out.surface_set_material(0,mat)
	return out

func put(parent: Node3D, title: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = mesh()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part
