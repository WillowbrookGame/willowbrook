extends MeshInstance3D
## Both the local manual animation player and a peer's idle player emit
## mixer_applied after sampling their clips. Keep the hands on the grips there.
var _rig: Skeleton3D
var _animator: AnimationPlayer
var _finish: Vector3
var _length: float


func mount(model: Node3D, animator: AnimationPlayer, trolley: Mesh, finish: Vector3, length: float) -> void:
	name = "Trolley"
	mesh = trolley
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.get_parent().add_child(self)
	_finish = finish
	_length = length
	_rig = model.get_node_or_null("TrailWalker/Skeleton3D")
	if _rig:
		_animator = animator
		_animator.mixer_applied.connect(_hang)
		_hang()


func _rotate(bone: String, turn: Quaternion) -> void:
	var i := _rig.find_bone(bone)
	_rig.set_bone_pose_rotation(i,turn * _rig.get_bone_rest(i).basis.get_rotation_quaternion())


func _hang() -> void:
	# TrailWalker faces +Z. The two bent arm segments meet the padded ends
	# at x = +/- .524, y = 1.045, z = -.073 in the rider's coordinate system.
	_rig.get_parent().rotation.y = 0.
	_rig.reset_bone_poses()
	var progress := clampf(1. - global_position.distance_to(_finish)/_length,0.,1.)
	var lift := smoothstep(0.,.09,progress)*smoothstep(0.,.09,1.-progress)
	_rotate("head",Quaternion(Vector3.RIGHT,.11*lift))
	for side in ["left","right"]:
		var s := 1. if side=="left" else -1.
		_rotate("arm-"+side,Quaternion(Vector3.UP,-s*.40)*Quaternion(Vector3.BACK,s*.51))
		_rotate("elbow-"+side,Quaternion(Vector3.BACK,s*.64))
		var kick := s*sin(progress*TAU*1.6+.4)
		var tuck := Quaternion(Vector3.RIGHT,-lift*(.85+.36*kick))
		_rotate("leg-"+side,Quaternion(Vector3.BACK,s*.32*lift)*tuck)
		_rotate("knee-"+side,Quaternion(Vector3.RIGHT,lift*(.71-.17*kick)))
		_rotate("ankle-"+side,Quaternion(Vector3.RIGHT,-.19*lift))


func release() -> void:
	if is_instance_valid(_animator):
		_animator.mixer_applied.disconnect(_hang)
		_animator.advance(0.)
	queue_free()
