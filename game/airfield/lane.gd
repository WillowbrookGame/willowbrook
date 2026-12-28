extends Node3D
## A single painted path with grass verges, edge markings and runway arrows.
## The two existing gate centres stay aligned even on the bends.
const LENGTH := 52.
const TRAIL = preload("res://game/firefly/trail.gd")


static func centre(d: float) -> float:
	var t := clampf((d-4.)/43.,0.,1.)
	return 4.25 * sin(PI*t) * sin(TAU*t)


func build() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(-4,55):
		var d := float(i)
		var a := Vector3(centre(d),.029+.055*smoothstep(8.,26.,d),-d)
		var b := Vector3(centre(d+1.),.029+.055*smoothstep(8.,26.,d+1.),-d-1.)
		_strip(surface,a,b,5.9,Color("83bd66"))
		_strip(surface,a+.002*Vector3.UP,b+.002*Vector3.UP,2.48,Color("d19860"))
		_strip(surface,a+.004*Vector3.UP,b+.004*Vector3.UP,2.3,Color("ffda9b"))
		if i%3==0:
			for side in [-1,1]:
				var shift := Vector3(side*2.08,.007,0)
				_strip(surface,a+shift,b+shift,.069,Color("fff7dc"))
		if i in [5,25,45]:
			for side in [-1,1]:
				_strip(surface,a+Vector3(.45*side,.009,0),b+Vector3(0,.009,.44),.13,Color("fff7dc"))
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface.commit()
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo = true
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material_override = ink
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	var marker := TRAIL.sign_at(self,Vector3(0,3.18,-.26),"TOWN",.012)
	marker.rotation.y = PI
	marker.visibility_range_end = 44.
	var welcome := TRAIL.sign_at(self,Vector3(0,3.23,-LENGTH+.26),"AIR MAIL",.011)
	welcome.visibility_range_end = 42.


func _strip(surface: SurfaceTool, a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var dx := Vector3.RIGHT*radius
	surface.set_color(color)
	for v in [a-dx,a+dx,b-dx,b-dx,a+dx,b+dx]: surface.add_vertex(v)


func plant(asset: PackedScene, kind: String) -> void:
	var transforms := []
	for side in [-1,1]:
		for i in range(7,44):
			var x := centre(i)
			var yaw := atan2(centre(i)-centre(i+1.),1.)
			match kind:
				"fence":
					if i%3!=1: continue
					x += side*3.26
					yaw += PI*.5
				"daisies":
					if i%2!=0: continue
					x += side*(2.74+.21*sin(i))
				"cherry":
					if (i+side)%9!=0: continue
					x += side*5.9
				"fir":
					if i%4!=0: continue
					x += side*(9.2+1.7*cos(i))
			var scale_factor := 1. if kind in ["fence","daisies"] else 1.25+.28*sin(i*7+side)
			transforms.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale_factor),Vector3(x,.045,-i)))
	var source := asset.instantiate()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = source.find_children("*","MeshInstance3D",true,false)[0].mesh
	source.free()
	mm.instance_count = transforms.size()
	for i in transforms.size(): mm.set_instance_transform(i,transforms[i])
	var batch := MultiMeshInstance3D.new()
	batch.name = kind
	batch.multimesh = mm
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
