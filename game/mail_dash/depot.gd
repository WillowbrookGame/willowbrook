extends Node3D

func _ready() -> void:
	# A dedicated export keeps the eight districts out of Town's scene tree.
	var garage:=preload("res://game/mail_dash/postal_stop.glb").instantiate()
	garage.get_node("Depot").mesh.surface_get_material(0).vertex_color_use_as_albedo=true
	add_child(garage)
	var letters:=FontVariation.new()
	letters.base_font=preload("res://game/mail_dash/post.woff2")
	letters.variation_opentype={TextServerManager.get_primary_interface().name_to_tag("wght"):700}
	$Sign.font=letters
