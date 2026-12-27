extends RefCounted
## Shared summer entrance. The host owns the walkable approach and collision.
const GATE := preload("board-gate.glb")
const SIGN := preload("lettering.svg")
const PENNANTS := preload("pennants.glb")
const BREEZE := preload("breeze.gdshader")

static func install(parent: Node3D, at: Vector3, yaw: float, fit: Vector3, back_text: String,
		simple_materials := false) -> Node3D:
	var gate := GATE.instantiate() as Node3D
	gate.name = "SummerSkateArch"
	gate.position = at
	gate.rotation.y = yaw
	gate.scale = fit
	parent.add_child(gate)

	var front := MeshInstance3D.new()
	front.name = "ParkMarquee"
	front.position = Vector3(0, 3.5, .479)
	var quad := QuadMesh.new()
	quad.size = Vector2(4.1, .984)
	var material := StandardMaterial3D.new()
	material.albedo_texture = SIGN
	material.roughness = .9
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if not simple_materials:
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	quad.material = material
	front.mesh = quad
	front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gate.add_child(front)

	var back := Label3D.new()
	back.name = "TownDirection" if back_text == "BACK TO TOWN" else "ParkNameRear"
	back.text = back_text
	back.font_size = 112
	back.pixel_size = .0045
	back.outline_size = 5
	back.modulate = Color("#fff3d3")
	back.outline_modulate = back.modulate
	back.double_sided = false
	back.position = Vector3(0, 3.5, -.414)
	back.rotation.y = PI
	gate.add_child(back)

	# The imported pennants already have a double-sided vertex-color material.
	var fabric: ShaderMaterial
	if not simple_materials:
		fabric = ShaderMaterial.new()
		fabric.shader = BREEZE
	for side in [-1, 1]:
		var line := PENNANTS.instantiate() as Node3D
		line.position = Vector3(3.6 * side, 3.78, 0)
		line.rotation.y = -.36 if side == 1 else PI + .36
		if fabric != null:
			for mesh: MeshInstance3D in line.find_children("*", "MeshInstance3D", true, false):
				mesh.material_override = fabric
		gate.add_child(line)
	return gate
