@tool
extends EditorScenePostImport
## Keep the baked cork, anodized reel, and blank colors in the GLB's one surface.
func _post_import(scene: Node) -> Object:
	var meshes := scene.find_children("*","MeshInstance3D",true,false)
	if scene is MeshInstance3D:
		meshes.push_front(scene)
	for piece: MeshInstance3D in meshes:
		for i in piece.mesh.get_surface_count():
			var material := piece.mesh.surface_get_material(i) as StandardMaterial3D
			if material != null:
				material.vertex_color_use_as_albedo = true
				material.vertex_color_is_srgb = false
	return scene