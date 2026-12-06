@tool
extends EditorScenePostImport
## Retain the GLB palette on every imported surface, including the default white base material.
func _post_import(scene: Node) -> Object:
	for node: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		if node.mesh == null:
			continue
		for i in node.mesh.get_surface_count():
			var material := node.mesh.surface_get_material(i) as StandardMaterial3D
			var arrays := node.mesh.surface_get_arrays(i)
			if material != null and arrays.size() > Mesh.ARRAY_COLOR and arrays[Mesh.ARRAY_COLOR] != null:
				material.vertex_color_use_as_albedo = true
				material.vertex_color_is_srgb = false
	return scene