extends Node3D

func _ready() -> void:
	var models := preload("res://game/mail_dash/post.glb").instantiate()
	var van := models.get_node("Depot")
	van.mesh.surface_get_material(0).vertex_color_use_as_albedo=true
	van.owner=null
	models.remove_child(van)
	add_child(van)
	models.free()
