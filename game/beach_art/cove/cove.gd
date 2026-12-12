extends Node3D
## The landscape is decorative. Each sector has a single baked surface.

func _ready() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://game/beach_art/cove/breeze.gdshader")
	var shade := StandardMaterial3D.new()
	shade.vertex_color_use_as_albedo = true
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.cull_mode = BaseMaterial3D.CULL_DISABLED
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for piece: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		piece.material_override = shade if piece.name == "Shade" else paint
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
