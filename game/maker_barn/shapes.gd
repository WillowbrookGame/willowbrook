extends RefCounted
## Small batches of flat-shaded, vertex-colored geometry for the workshop.
var surface := SurfaceTool.new()

func _init() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	surface.set_color(color)
	surface.set_normal((b-a).cross(c-a).normalized())
	surface.add_vertex(a)
	surface.add_vertex(c)
	surface.add_vertex(b)
	# Circular caps and pennants close at the first vertex.
	if d != a:
		surface.add_vertex(a)
		surface.add_vertex(d)
		surface.add_vertex(c)

func box(at: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY) -> void:
	var x := basis.x * size.x * .5
	var y := basis.y * size.y * .5
	var z := basis.z * size.z * .5
	for i: int in [1,-1]:
		var a := at + i*x
		var b := at + i*y
		var c := at + i*z
		face(a-i*y-z,a+i*y-z,a+i*y+z,a-i*y+z,color)
		face(b-x-i*z,b-x+i*z,b+x+i*z,b+x-i*z,color)
		face(c-i*x-y,c+i*x-y,c+i*x+y,c-i*x+y,color)

func beam(a: Vector3, b: Vector3, width: float, depth: float, color: Color) -> void:
	var along := (b-a).normalized()
	var across := along.cross(Vector3.BACK if absf(along.z) < .99 else Vector3.UP).normalized()
	box((a+b)*.5,Vector3(width,a.distance_to(b),depth),color,Basis(across,along,across.cross(along)))

func post(at: Vector3, radius: float, height: float, color: Color, top := -1.0, sides := 16, axis := Vector3.UP) -> void:
	var a := at - axis*height*.5
	var b := at + axis*height*.5
	var side := axis.cross(Vector3.UP if absf(axis.y) < .99 else Vector3.BACK).normalized()
	if top < 0: top = radius
	for i in sides:
		var u := side.rotated(axis,TAU*i/sides)
		var v := side.rotated(axis,TAU*(i+1)/sides)
		face(a+radius*u,a+radius*v,b+top*v,b+top*u,color)
		face(a,a+radius*v,a+radius*u,a,color)
		face(b,b+top*u,b+top*v,b,color)

func plate(at: Vector3, size: Vector3, bevel: float, color: Color) -> void:
	var dx := size.x*.5
	var dz := size.z*.5
	var h := Vector3.UP * size.y*.5
	var corners := [Vector3(dx-bevel,0,dz),Vector3(dx,0,dz-bevel),Vector3(dx,0,-dz+bevel),Vector3(dx-bevel,0,-dz),Vector3(-dx+bevel,0,-dz),Vector3(-dx,0,-dz+bevel),Vector3(-dx,0,dz-bevel),Vector3(-dx+bevel,0,dz)]
	for i in 8:
		var a: Vector3 = at+corners[i]
		var b: Vector3 = at+corners[(i+1)%8]
		face(at+h,a+h,b+h,at+h,color)
		face(at-h,b-h,a-h,at-h,color)
		face(a-h,b-h,b+h,a+h,color)

func finish(parent: Node3D, title: String) -> MeshInstance3D:
	surface.index()
	var instance := MeshInstance3D.new()
	instance.name = title
	instance.mesh = surface.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .76
	instance.material_override = mat
	parent.add_child(instance)
	return instance

static func lettering(parent: Node3D, caption: String, at: Vector3, size: float, top := false, ink := Color("fff6d8")) -> Label3D:
	var label := Label3D.new()
	label.text = caption
	label.position = at
	label.pixel_size = size / 96.0
	label.font_size = 96
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = .75
	label.font = font
	label.modulate = ink
	label.outline_size = 0
	label.double_sided = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if top: label.rotation.x = -PI*.5
	parent.add_child(label)
	return label

static func solid(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var block := StaticBody3D.new()
	var hull := CollisionShape3D.new()
	hull.shape = BoxShape3D.new()
	hull.shape.size = size
	block.position = at
	block.add_child(hull)
	parent.add_child(block)
