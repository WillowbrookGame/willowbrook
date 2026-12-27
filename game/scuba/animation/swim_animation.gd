extends RefCounted
## Rotation-only retarget of the two original Quaternius non-RM swim clips.
const CATALOG=preload("res://game/avatars/catalog.gd")
const DATA=preload("res://game/scuba/animation/quaternius_swim.json")
const GROUP:=&"scuba"
const AQUATIC_IDLE:=&"scuba/Swim_Idle_Loop"
const STROKE:=&"scuba/Swim_Fwd_Loop"
const RIDE:=&"scuba/Scooter"
const BONE_NAMES:=["torso","head","arm-left","arm-right","leg-left","leg-right"]

static func bind(model: Node3D) -> AnimationPlayer:
	var player:=CATALOG.animator(model)
	var skeletons:=model.find_children("*","Skeleton3D",true,false)
	if not is_instance_valid(player) or skeletons.size()!=1:return null
	var skeleton:=skeletons[0] as Skeleton3D
	var animation_root:=player.get_node_or_null(player.root_node)
	if animation_root==null:return null
	for bone: String in BONE_NAMES:
		if skeleton.find_bone(bone)<0:return null
	var flutter:=has_flutter(skeleton)
	var source: Dictionary=DATA.data.get("animations",{})
	var library:=AnimationLibrary.new()
	for clip: String in ["Swim_Idle_Loop","Swim_Fwd_Loop"]:
		var baked:Dictionary=source.get(clip,{})
		var times:Array=baked.get("time",[])
		if times.size()<2:return null
		var animation:=Animation.new()
		animation.length=float(times.back())
		animation.loop_mode=Animation.LOOP_LINEAR
		for bone: String in BONE_NAMES:
			if flutter and clip=="Swim_Fwd_Loop" and bone.begins_with("leg-"):continue
			var keys:Array=baked.get("tracks",{}).get(bone,[])
			if keys.size()!=times.size():return null
			var track:=animation.add_track(Animation.TYPE_ROTATION_3D)
			animation.track_set_path(track,NodePath(str(animation_root.get_path_to(skeleton))+":"+bone))
			for i in times.size():
				var q:Array=keys[i]
				animation.rotation_track_insert_key(track,float(times[i]),Quaternion(q[0],q[1],q[2],q[3]).normalized())
		if flutter:_add_flutter(animation,skeleton,str(animation_root.get_path_to(skeleton)),clip=="Swim_Fwd_Loop")
		library.add_animation(clip,animation)
	# Keep the arms on the grips and the fins trailing in the prop wash.
	var ride := Animation.new()
	ride.length=1.6
	ride.loop_mode=Animation.LOOP_LINEAR
	var tilt := Quaternion(Vector3.RIGHT,1.28)
	var grip := Vector3(.225,-.19,.46).normalized()
	var posture := {"torso":tilt,"head":Quaternion(Vector3.RIGHT,-1.0)}
	for side in ["left","right"]:
		var signum := 1.0 if side=="left" else -1.0
		posture["arm-"+side]=tilt.inverse()*Quaternion(Vector3.RIGHT*signum,grip*Vector3(signum,1,1))
		var leg := ride.add_track(Animation.TYPE_ROTATION_3D)
		ride.track_set_path(leg,NodePath(str(animation_root.get_path_to(skeleton))+":leg-"+side))
		for j in 9:
			ride.rotation_track_insert_key(leg,ride.length*j/8,Quaternion(Vector3.RIGHT,1.38+.082*signum*sin(j*PI/4)))
		if flutter:
			for joint in ["knee-","ankle-"]:
				var id := skeleton.find_bone(joint+side)
				var rest := skeleton.get_bone_rest(id).basis.get_rotation_quaternion()
				var hinge := (skeleton.get_bone_global_rest(id).basis.inverse()*Vector3.RIGHT).normalized()
				posture[joint+side]=rest*Quaternion(hinge,.15 if joint=="knee-" else 1.12)
	for bone in posture:
		var track := ride.add_track(Animation.TYPE_ROTATION_3D)
		ride.track_set_path(track,NodePath(str(animation_root.get_path_to(skeleton))+":"+bone))
		ride.rotation_track_insert_key(track,0,posture[bone])
	library.add_animation("Scooter",ride)
	player.add_animation_library(GROUP,library)
	player.play(AQUATIC_IDLE)
	return player

static func has_flutter(skeleton: Skeleton3D) -> bool:
	for side in ["left","right"]:
		for joint in ["leg","knee","ankle"]:
			if skeleton.find_bone(joint+"-"+side)<0:return false
	return true


static func _add_flutter(animation: Animation, skeleton: Skeleton3D, path: String, kick: bool) -> void:
	for side in ["left","right"]:
		var phase := 0.0 if side=="left" else PI
		for joint in ["leg","knee","ankle"]:
			# Keep the original hip motion while hovering; reset both knees.
			if not kick and joint=="leg":continue
			var limb: StringName = StringName(joint+"-"+side)
			var bone := skeleton.find_bone(limb)
			var rest := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
			var hinge := (skeleton.get_bone_global_rest(bone).basis.inverse()*Vector3.RIGHT).normalized()
			var track := animation.add_track(Animation.TYPE_ROTATION_3D)
			animation.track_set_path(track,NodePath(path+":"+str(limb)))
			for j in range(33):
				var t := float(j)/32.0
				var beat := t*TAU+phase
				var motion := 0.0
				match joint:
					"leg": motion=73.0+21.0*sin(beat)
					"knee": motion=13.0-10.0*sin(beat-.55) if kick else 0.0
					"ankle": motion=64.0+12.0*sin(beat-.85) if kick else 46.0+6.0*sin(beat)
				animation.rotation_track_insert_key(track,t*animation.length,rest*Quaternion(hinge,deg_to_rad(motion)))


static func attach_wearable(model: Node3D, wearable: Node3D, bone_name: String, fit: Transform3D) -> void:
	var skeletons:=model.find_children("*","Skeleton3D",true,false)
	if skeletons.size()!=1:
		wearable.free()
		return
	var sk:=skeletons[0] as Skeleton3D
	var bone:=sk.find_bone(bone_name)
	if bone<0:
		wearable.free()
		return
	var rest:=model.global_transform.affine_inverse()*sk.global_transform*sk.get_bone_global_rest(bone)
	var socket:=BoneAttachment3D.new()
	socket.bone_name=bone_name
	sk.add_child(socket)
	wearable.transform=rest.affine_inverse()*fit
	socket.add_child(wearable)
