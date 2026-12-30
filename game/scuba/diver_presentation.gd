extends RefCounted
## Shared reef diver presentation, used for the player and visual-only remote divers.
const LOOK=preload("res://game/scuba/dive_look.gd")
const SCOOTER=preload("res://game/scuba/sea_scooter.gd")
const TANK=preload("res://game/scuba/rigs/reef-twin-tank.glb")
const REGULATOR=preload("res://game/scuba/rigs/mouth-regulator.glb")
const HOSE=preload("res://game/scuba/dive_hose.gd")
const BREATH=preload("res://game/scuba/regulator_bubbles.gd")
const FIN_FIT=preload("res://game/scuba/dive_fin_fit.gd")
const AVATARS=preload("res://game/avatars/catalog.gd")
const SWIM=preload("res://game/scuba/animation/swim_animation.gd")


## The alternate mesh is reef-only. The original catalog and land animation clips stay intact.
static func instantiate(character: Variant) -> Node3D:
	var model := AVATARS.instantiate_player(character, AVATARS.Activity.DIVE)
	model.add_child(AnimationPlayer.new())
	return model


static func fit(avatar: Node3D,look: String="00000") -> AnimationPlayer:
	LOOK.suit(avatar,look)
	avatar.scale=Vector3.ONE*2.8
	avatar.position.y=-.5
	var swim:=SWIM.bind(avatar)
	# The shared pack is authored at player scale. Seat the pad in the
	# jacket, with the cylinders facing away from the diver's back.
	var tank:=TANK.instantiate() as Node3D
	tank.name="DiveTanks"
	var tank_fit:=Transform3D(Basis(Vector3.UP,PI),Vector3(0,.138,-.078))
	SWIM.attach_wearable(avatar,tank,"torso",tank_fit)
	FIN_FIT.attach(avatar)
	var mouth:=REGULATOR.instantiate() as Node3D
	mouth.name="MouthRegulator"
	# Fit each face plane, including the walker's smaller chin.
	var mouth_depth := mask_depth(avatar)
	LOOK.accessories(avatar,look,mouth_depth)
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
		bubbles.setup(mouth,int(look[2]))
	for mesh: Node in avatar.find_children("*","GeometryInstance3D",true,false):
		(mesh as GeometryInstance3D).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return swim

static func mask_depth(avatar: Node3D) -> float:
	if avatar.has_meta("player_look"): return .139
	return float({"knight":.216,"male-b":.194,"male-g":.194,
		"male-c":.175,"male-e":.166}.get(avatar.get_meta("avatar_id",""),.159))


static func ride(avatar: Node3D, swim: AnimationPlayer, moving: bool, state: String) -> void:
	var scooter := avatar.get_node_or_null("SeaScooter") as SCOOTER
	var echo:=avatar.get_node_or_null("Echo") as Node3D
	if echo!=null: echo.visible=state=="echo"
	var manta:=avatar.get_node_or_null("Manta") as Node3D
	if manta!=null: manta.visible=state=="manta"
	if state=="manta":
		if manta==null:
			manta=preload("res://game/scuba/manta.gd").new()
			manta.name="Manta"
			avatar.add_child(manta)
			manta.setup(false,8.6/2.8)
			manta.position=Vector3(0,-.064,.09)
		manta.fast=moving
		if scooter!=null:
			scooter.hide()
			scooter.set_process(false)
		if swim!=null and swim.current_animation!=SWIM.RIDE: swim.play(SWIM.RIDE,.17)
		return
	if state=="echo":
		if echo==null:
			echo=preload("res://game/scuba/dolphin.gd").new()
			echo.name="Echo"
			avatar.add_child(echo)
			echo.position=Vector3(0,-.018,.144)
			echo.scale=Vector3.ONE/2.8
		echo.fast=moving
		if scooter!=null:
			scooter.hide()
			scooter.set_process(false)
		if swim!=null and swim.current_animation!=SWIM.RIDE: swim.play(SWIM.RIDE,.17)
		return
	if state.is_empty():
		if scooter!=null and scooter.visible:
			scooter.drive(false,false)
			scooter.set_process(false)
			scooter.hide()
		animate(swim,moving)
		return
	if scooter==null:
		scooter=SCOOTER.new(int(str(avatar.get_meta("dive_look","00000"))[3]))
		avatar.add_child(scooter)
		scooter.scale=Vector3.ONE/2.8
		scooter.position=Vector3(0,.121,.255)
	scooter.show()
	scooter.drive(moving,state=="boost")
	if swim!=null and swim.current_animation!=SWIM.RIDE: swim.play(SWIM.RIDE,.17)

# Dive rigs have no land clips. Build two short, in-place steps on the
# existing skeleton on first use, keeping the fins and tank attached.
static func wade(model: Node3D, player: AnimationPlayer, moving: bool) -> void:
	if not player: return
	if not player.has_animation_library("shore"):
		var skeleton:=model.find_children("*","Skeleton3D",true,false).front() as Skeleton3D
		var path:=str(player.get_node(player.root_node).get_path_to(skeleton))
		var library:=AnimationLibrary.new()
		for clip in ["stand","step"]:
			var anim:=Animation.new()
			anim.length=.86
			anim.loop_mode=Animation.LOOP_LINEAR
			for joint:String in ["torso","head","leg-left","leg-right","arm-left","arm-right","knee-left","knee-right","ankle-left","ankle-right"]:
				var bone:=skeleton.find_bone(joint)
				if bone<0: continue
				var track:=anim.add_track(Animation.TYPE_ROTATION_3D)
				anim.track_set_path(track,NodePath(path+":"+joint))
				var rest:=skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
				var side:=1. if joint.ends_with("left") else -1.
				for i in 9:
					var stride:=side*sin(i*PI/4.) if clip=="step" else 0.
					var bend:=0.
					var drop:=0.
					if joint.begins_with("leg"): bend=-.46*stride
					if joint.begins_with("arm"):
						drop=-side*1.20
						bend=.34*stride
					if joint.begins_with("knee"): bend=.42*maxf(0.,-stride)
					var pose:=Quaternion(Vector3.RIGHT,bend)*Quaternion(Vector3.BACK,drop)*rest
					anim.rotation_track_insert_key(track,anim.length*i/8.,pose)
			library.add_animation(clip,anim)
		player.add_animation_library("shore",library)
	var name:=&"shore/step" if moving else &"shore/stand"
	if player.current_animation!=name: player.play(name,.21)

static func animate(swim: AnimationPlayer, moving: bool) -> void:
	if swim == null: return
	var clip:=SWIM.STROKE if moving else SWIM.AQUATIC_IDLE
	if swim.current_animation != clip: swim.play(clip,.12)
