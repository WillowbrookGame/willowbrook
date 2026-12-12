@tool
extends EditorScenePostImport
## Keep the textured flanks and the vertex-tinted fins on a single surface.


func _post_import(scene: Node) -> Object:
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var paint := part.mesh.surface_get_material(0) as StandardMaterial3D
		paint.vertex_color_use_as_albedo = true
	var player := scene.get_node("AnimationPlayer") as AnimationPlayer
	for clip in [&"Swim", &"Catch"]:
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	return scene
