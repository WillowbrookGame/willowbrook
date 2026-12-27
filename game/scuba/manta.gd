extends MeshInstance3D
## Same articulated guardian on the ride, in the nursery and on remote avatars.
var surface:=ShaderMaterial.new()
var clock:=0.0
var fast:=false

func setup(pup: bool,span: float) -> void:
	var kit: Resource=load("res://game/scuba/reef_kit/city-site-3.res")
	mesh=kit.guardian
	extra_cull_margin=3.2
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.shader=preload("res://game/scuba/guardian.gdshader")
	surface.set_shader_parameter("awake",1.0)
	surface.set_shader_parameter("pup",pup)
	material_override=surface
	scale=Vector3.ONE*(span/16.4)
	clock=2.5 if pup else 0.0

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	clock+=dt*(4.3 if fast else 2.35)
	surface.set_shader_parameter("phase",clock)
