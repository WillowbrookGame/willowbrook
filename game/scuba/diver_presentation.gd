extends RefCounted
## Shared reef diver presentation, used for the player and visual-only remote divers.
const TANK=preload("res://game/scuba/rigs/reef-twin-tank.glb")
const REGULATOR=preload("res://game/scuba/rigs/mouth-regulator.glb")
const HOSE=preload("res://game/scuba/dive_hose.gd")
const BREATH=preload("res://game/scuba/regulator_bubbles.gd")
const FIN_FIT=preload("res://game/scuba/dive_fin_fit.gd")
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
	var tank_fit:=Transform3D(Basis(Vector3.UP,PI).scaled(Vector3.ONE*.34),Vector3(0,.054,-.234))
	SWIM.attach_wearable(avatar,tank,"torso",tank_fit)
	FIN_FIT.attach(avatar)
	var mouth:=REGULATOR.instantiate() as Node3D
	mouth.name="MouthRegulator"
	# The shared face plane is at z=.16. Beards and the knight's faceplate
	# project farther than the other heads, so seat the mouthpiece at their surface.
	var id := str(avatar.get_meta("avatar_id",""))
	var mouth_depth := float({"knight":.216,"male-b":.194,"male-g":.194,
		"male-c":.175,"male-e":.166}.get(id,.159))
	SWIM.attach_wearable(avatar,mouth,"head",Transform3D(Basis.IDENTITY,Vector3(0,.413,mouth_depth)))
	if is_instance_valid(tank) and is_instance_valid(mouth):
		var hose := HOSE.new()
		hose.name="FlexibleDiveHose"
		avatar.add_child(hose)
		hose.setup(tank,mouth)
	if is_instance_valid(mouth):
		var bubbles := BREATH.new()
		bubbles.name="RegulatorBubbles"
		avatar.add_child(bubbles)
		bubbles.setup(mouth)
	for mesh: Node in avatar.find_children("*","GeometryInstance3D",true,false):
		(mesh as GeometryInstance3D).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return swim


static func animate(swim: AnimationPlayer, moving: bool) -> void:
	if swim == null: return
	var clip:=SWIM.STROKE if moving else SWIM.AQUATIC_IDLE
	if swim.current_animation != clip: swim.play(clip,.12)
