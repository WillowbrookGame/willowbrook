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
	var legacy := not avatar.has_meta("player_look")
	var robot := legacy and String(avatar.get_meta("avatar_id", "")) == "robot"
	for pair in [["Left", "left", 1.0], ["Right", "right", -1.0]]:
		var fin := FIN.instantiate() as Node3D
		fin.name = pair[0] + "DiveFin"
		for piece: MeshInstance3D in fin.find_children("*", "MeshInstance3D", true, false):
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Only the original fallback rigs have the larger Kenney shoes.
		var foot_basis := Basis.IDENTITY
		if legacy:
			foot_basis = Basis.from_scale(Vector3(1.26 if robot else 1.19, 1.0, 1.34))
		var shoe_center_x: float = (.093 if robot else .083) * pair[2]
		var fit := Transform3D(foot_basis, Vector3(shoe_center_x, 0, 0))
		SWIM.attach_wearable(avatar, fin, socket + pair[1], fit)
