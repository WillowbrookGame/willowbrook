extends RefCounted
## Visual dressing only. Preserve the authored entrance, practice pieces and route markers.
const ASSET := preload("res://game/skatepark/gate_art/town-skate-gate.glb")
const SUMMER_GATE := preload("res://game/skatepark/art/skate_gate_art.gd")
const MURAL := preload("res://game/skatepark/art/brook.svg")
const ROOT := "TownSkateGateArt"
const ARCH_VISUALS := ["LeftPost", "RightPost", "Header", "SignArt", "ParkName", "LeftWall", "RightWall"]

static func install(scenery: Node3D) -> Node3D:
	var gate := scenery.get_node_or_null("Recreation/SkateEntrance") as Node3D
	var apron := scenery.get_node_or_null("Recreation/MeshInstance3D5") as MeshInstance3D
	var plaza := scenery.get_node_or_null("Recreation/SkateTrailPlaza") as MeshInstance3D
	if gate == null or apron == null or plaza == null:
		return null
	var installed := gate.get_node_or_null(ROOT) as Node3D
	if installed != null:
		return installed
	var arch := gate.get_node_or_null("Arch") as Node3D
	if arch == null or not apron.position.is_equal_approx(gate.position + Vector3(0,.069,-2.5)):
		return null
	var width := apron.mesh as BoxMesh
	if width == null or not width.size.is_equal_approx(Vector3(3,.12,3)):
		return null
	var base := plaza.mesh as BoxMesh
	if base == null or not base.size.is_equal_approx(Vector3(21,.08,16)) or not plaza.position.is_equal_approx(gate.position + Vector3(0,.04,4)):
		return null
	var originals: Array[Node3D] = [plaza]
	for path: String in ARCH_VISUALS:
		var original := arch.get_node_or_null(path) as Node3D
		if original == null:
			return null
		originals.append(original)
	var art := ASSET.instantiate() as Node3D
	art.name = ROOT
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = .91
	for piece: MeshInstance3D in art.find_children("*", "MeshInstance3D", true, false):
		piece.material_override = material
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gate.add_child(art)
	# Town faces the sidewalk (-Z); fit the summer posts to the original ±2.21 m centers.
	# Reuse Town's existing Web materials when the gate first enters the camera view.
	SUMMER_GATE.install(art, Vector3.ZERO, PI, Vector3(2.21 / 3.6, .84, .70), "SKATE PARK",
			OS.has_feature("web"))
	_install_park_glimpse(gate, art)
	apron.hide()
	for original in originals:
		original.hide()
	return art

static func _install_park_glimpse(gate: Node3D, art: Node3D) -> void:
	var mural := MeshInstance3D.new()
	mural.name = "SummerMural"
	mural.position = Vector3(0, 1.15, 9.778)
	mural.rotation.y = PI
	mural.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var panel := QuadMesh.new()
	panel.size = Vector2(4.56, 1.824)
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = MURAL
	paint.roughness = .92
	if not OS.has_feature("web"):
		paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	panel.material = paint
	mural.mesh = panel
	art.add_child(mural)

	# One Town-only solid backing keeps skaters out of the decorative pipe.
	# Keep it out of the 0–8 m practice space and retain the authored entry.
	var backing := StaticBody3D.new()
	backing.name = "PlazaBacking"
	backing.position = Vector3(0, 1.13, 11.02)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(11.68, 2.16, 2.44)
	collision.shape = shape
	backing.add_child(collision)
	gate.add_child(backing)
