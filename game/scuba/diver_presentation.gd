extends RefCounted
## Shared reef diver presentation, used for the player and visual-only remote divers.
const TANK=preload("res://game/town_assets/scuba-starter/twin-scuba-tank-rig.glb")
const FIN_LEFT=preload("res://game/town_assets/scuba-starter/dive-fin-left.glb")
const FIN_RIGHT=preload("res://game/town_assets/scuba-starter/dive-fin-right.glb")
const AVATARS=preload("res://game/avatars/catalog.gd")
const SWIM=preload("res://game/scuba/animation/swim_animation.gd")


## The alternate mesh is reef-only. The original catalog and land animation clips stay intact.
static func instantiate(character: Variant) -> Node3D:
	var id := AVATARS.sanitize(character)
	var path := "res://game/scuba/rigs/%s.glb" % id
	var asset := load(path) as PackedScene if ResourceLoader.exists(path,"PackedScene") else null
	if asset == null:return AVATARS.instantiate(id)
	var model := asset.instantiate() as Node3D
	model.set_meta("avatar_id",id)
	model.add_child(AnimationPlayer.new())
	return model


static func fit(avatar: Node3D) -> AnimationPlayer:
	avatar.scale=Vector3.ONE*2.8
	avatar.position.y=-.5
	var swim:=SWIM.bind(avatar)
	# Kenney faces +Z. The original rig shows its cylinders/valves from +Z;
	# turn that face out toward -Z and put the thin harness side against the back.
	var tank:=TANK.instantiate() as Node3D
	tank.name="DiveTanks"
	var tank_fit:=Transform3D(Basis(Vector3.UP,PI).scaled(Vector3.ONE*.34),Vector3(0,.118,-.201))
	SWIM.attach_wearable(avatar,tank,"torso",tank_fit)
	# Each original fin has a heel pocket at -Z and its long blade in +Z.
	# Keep a leg socket fallback for an original rig, e.g. a missing optional asset.
	var skeleton: Skeleton3D
	for child: Node in avatar.find_children("*","Skeleton3D",true,false):
		skeleton=child as Skeleton3D
		break
	var foot_socket := "ankle-" if skeleton!=null and SWIM.has_flutter(skeleton) else "leg-"
	var left:=FIN_LEFT.instantiate() as Node3D
	left.name="LeftDiveFin"
	SWIM.attach_wearable(avatar,left,foot_socket+"left",Transform3D(Basis.IDENTITY.scaled(Vector3(.81,.85,.76)),Vector3(.107,-.02,.112)))
	var right:=FIN_RIGHT.instantiate() as Node3D
	right.name="RightDiveFin"
	SWIM.attach_wearable(avatar,right,foot_socket+"right",Transform3D(Basis.IDENTITY.scaled(Vector3(.81,.85,.76)),Vector3(-.107,-.02,.112)))
	for mesh: Node in avatar.find_children("*","GeometryInstance3D",true,false):
		(mesh as GeometryInstance3D).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return swim


static func animate(swim: AnimationPlayer, moving: bool) -> void:
	if swim == null: return
	var clip:=SWIM.STROKE if moving else SWIM.AQUATIC_IDLE
	if swim.current_animation != clip: swim.play(clip,.12)
