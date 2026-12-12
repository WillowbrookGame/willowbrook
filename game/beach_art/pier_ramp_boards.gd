extends RefCounted
## Make decorative board faces that follow the real ramp meshes' local transforms.
static func make(ramps: Array[MeshInstance3D], palette: Material) -> MeshInstance3D:
	var strips := SurfaceTool.new()
	strips.begin(Mesh.PRIMITIVE_TRIANGLES)
	strips.set_material(palette)
	var shades := [Color("a47b5a").srgb_to_linear(), Color("b99470").srgb_to_linear(), Color("ac8765").srgb_to_linear()]
	for index in ramps.size():
		var ramp := ramps[index]
		var box := ramp.mesh as BoxMesh
		var step := box.size.z/7.0
		var y := box.size.y*.5 + .012
		for i in 7:
			var z0 := -box.size.z*.5 + step*i + .008
			var z1 := z0 + step - .016
			var x := box.size.x*.5 - .015
			var v := [Vector3(-x,y,z0),Vector3(x,y,z0),Vector3(x,y,z1),Vector3(-x,y,z1)]
			for k: int in [0,1,2,0,2,3]:
				strips.set_color(shades[(i*5 + index) % shades.size()])
				strips.set_normal(ramp.basis.y.normalized())
				strips.add_vertex(ramp.transform * v[k])
	var art := MeshInstance3D.new()
	art.name = "RampBoards"
	art.mesh = strips.commit()
	art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return art
