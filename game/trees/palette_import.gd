@tool
extends EditorScenePostImport
## Keep one baked palette draw surface on the Compatibility/Web renderer.

func _post_import(scene: Node) -> Object:
	var meshes := scene.find_children("*","MeshInstance3D",true,false)
	if scene is MeshInstance3D: meshes.push_front(scene)
	for node: MeshInstance3D in meshes:
		for surface in node.mesh.get_surface_count():
			var material := node.mesh.surface_get_material(surface) as StandardMaterial3D
			if material != null:
				material.vertex_color_use_as_albedo = true
	return scene

