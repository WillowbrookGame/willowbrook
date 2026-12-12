extends RefCounted
## Fits the Dive Shop's molded blade to the neutral shoes, then follows ankle pose.
const FIN := preload("res://game/scuba/reef_kit/molded-dive-fin.glb")
const SWIM := preload("res://game/scuba/animation/swim_animation.gd")

static func attach(avatar: Node3D) -> void:
	var skeletons := avatar.find_children("*", "Skeleton3D", true, false)
	if skeletons.size() != 1:
		return
	var sk := skeletons[0] as Skeleton3D
	var socket := "ankle-" if SWIM.has_flutter(sk) else "leg-"
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.roughness = .84
	palette.cull_mode = BaseMaterial3D.CULL_DISABLED
	var robot := not avatar.has_meta("player_look") and String(avatar.get_meta("avatar_id", "")) == "robot"
	for pair in [["Left", "left", 1.0], ["Right", "right", -1.0]]:
		var fin := FIN.instantiate() as Node3D
		fin.name = pair[0] + "DiveFin"
		for piece: MeshInstance3D in fin.find_children("*", "MeshInstance3D", true, false):
			piece.material_override = palette
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The Kenney original and articulated rigs share model-space shoe origins.
		# Robot boots are slightly wider; the wider heel stays seated without overlap.
		var foot_basis := Basis.IDENTITY.scaled(Vector3(1.04 if robot else 1.0, 1.0, 1.0))
		var shoe_center_x: float = (.093 if robot else .083) * pair[2]
		var fit := Transform3D(foot_basis, Vector3(shoe_center_x, 0, 0))
		SWIM.attach_wearable(avatar, fin, socket + pair[1], fit)
