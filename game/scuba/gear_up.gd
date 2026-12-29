extends RefCounted
## Local deck choreography. The server owns the outfit throughout.
## Pose the existing rig and its actual wearables, with no extra avatar.
var _actor: Node3D
var _rig: Skeleton3D
var _anim: AnimationPlayer
var _tank: Node3D
var _mask: Node3D
var _tank_fit: Transform3D
var _mask_fit: Transform3D
var _start := Time.get_ticks_msec()
var _turn_from := 0.
var _finish := -1.
var framing := 0.

func _bind(actor: Node3D) -> void:
	_actor = actor
	_anim = actor.get_meta("animator")
	var model := actor.get_child(0)
	var rigs := model.find_children("*","Skeleton3D",true,false)
	if rigs.size()!=1: return
	_rig = rigs[0]
	_mask = model.find_child("DiveMask",true,false)
	if _mask: _mask_fit = _mask.transform
	for socket: BoneAttachment3D in _rig.find_children("*","BoneAttachment3D",false,false):
		if socket.bone_name=="torso" and socket.get_child_count():
			_tank = socket.get_child(0)
			_tank_fit = _tank.transform
			break
	_anim.pause()

func finish() -> void:
	if is_instance_valid(_tank):
		_tank.transform = _tank_fit
		_tank.show()
	if is_instance_valid(_mask):
		_mask.transform = _mask_fit
		_mask.show()
	if is_instance_valid(_rig):
		_rig.reset_bone_poses()
		if is_instance_valid(_anim):
			_anim.play("idle")
			_anim.advance(0.)

func _joint(bone: String, rotation: Quaternion) -> void:
	var id := _rig.find_bone(bone)
	if id>=0: _rig.set_bone_pose_rotation(id,rotation)

func _beat(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

func advance(host) -> bool:
	var t := (Time.get_ticks_msec()-_start)*.001
	# Bound the sequence even on slow hardware. The usual retry and
	# readiness controls are still available afterwards.
	if _finish<0. and (host.dive_prep.ready or t>=7.5): _finish = maxf(t,5.15)
	if _finish>=0. and t>=_finish+.55: return true
	var actor: Node3D = host.figures.get(host.state.player)
	if not actor or not actor.has_meta("suit"): return false
	if actor!=_actor:
		_bind(actor)
		_turn_from = host.heading
	if not _rig: return true
	framing = smoothstep(0.,.65,t)
	if _finish>=0.: framing *= 1.-smoothstep(_finish,_finish+.55,t)
	host.heading = lerp_angle(_turn_from,host._view_yaw+PI+.46+.79*_beat(t,.65,1.49,1.91,2.58),smoothstep(0.,.75,t))
	actor.rotation.y = host.heading
	# Zip up, shrug the tanks into place, lift the mask to the eyes,
	# check both boots, then look around and give the straps a final tug.
	var zip := _beat(t,.15,.85,.94,1.32)
	var shrug := _beat(t,.93,1.62,1.85,2.25)
	var fit := _beat(t,2.22,2.98,3.26,3.72)
	var left := _beat(t,3.55,3.96,4.08,4.42)
	var right := _beat(t,4.27,4.68,4.84,5.17)
	var check := _beat(t,5.15,5.63,6.15,6.68)
	var lift := left+right
	var breath := sin(t*4.)*.024
	var lean := .15*zip+.28*shrug-.09*fit+.44*lift+.1*check+breath
	_joint("torso",Quaternion(Vector3.RIGHT,lean)*Quaternion(Vector3.FORWARD,.12*(left-right)))
	_joint("head",Quaternion(Vector3.UP,.23*(left-right)+.22*check)*Quaternion(Vector3.RIGHT,.18*zip-.16*shrug+.27*fit+.08*lift-breath))
	for side in ["left","right"]:
		var sign_x := 1. if side=="left" else -1.
		var boot := left if side=="left" else right
		var pull := zip if side=="right" else check
		# The upper arms point out along opposite X axes in the rest pose.
		var target := Vector3(sign_x*(.21+.38*shrug-.67*pull-.13*fit),-.97+.99*pull+.55*shrug+1.77*fit+.52*boot,.17+.8*pull+.48*shrug+.63*fit+.65*boot+breath)
		_joint("arm-"+side,Quaternion(Vector3.RIGHT*sign_x,target.normalized()))
		_joint("leg-"+side,Quaternion(Vector3.RIGHT,-.94*boot))
	if _tank:
		var seat := smoothstep(1.,1.76,t)
		_tank.visible = seat>0.
		_tank.transform = _tank_fit.translated(Vector3(.18,.14,-.09)*(1.-seat))
	if _mask:
		var seal := smoothstep(2.28,2.99,t)
		_mask.visible = seal>0.
		_mask.transform = _mask_fit.translated(Vector3(0,-.19,.055)*(1.-seal))
	return false
