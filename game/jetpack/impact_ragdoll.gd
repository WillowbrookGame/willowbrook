extends RefCounted
## Visual-only point/constraint ragdoll, independent of the gameplay body.
## A rigid socket cluster carries the torso; limbs retain their own momentum.
## Contacts settle on the Academy's flat landing surface, not on invisible proxies.

const PARTS := ["torso","head","arm-left","arm-right","leg-left","leg-right"]
const PELVIS := 0
const NECK := 1
const SHOULDER_L := 2
const SHOULDER_R := 3
const HIP_L := 4
const HIP_R := 5
const HEAD_TILT_LIMIT := PI / 18.0

var skeleton: Skeleton3D
var worn_pack: Node3D
var _pack_from_torso := Transform3D.IDENTITY
var _pack_before_fall := Transform3D.IDENTITY
var active := false
var points: Array[Vector3] = []
var previous: Array[Vector3] = []
var radii: Array[float] = []
var constraints: Array[Vector3] = []
var bones: Array[int] = []
var rest: Array[Transform3D] = []
var before_impact: Array[Transform3D] = []
var original_axes: Array[Vector3] = []
var torso_frame := Basis.IDENTITY
var floor_y := 0.0
var elapsed := 0.0

func bind(avatar: Node3D) -> void:
	var found := avatar.find_children("*","Skeleton3D",true,false)
	if found.is_empty():
		return
	skeleton = found.front() as Skeleton3D
	bones.clear()
	for part: String in PARTS:
		var id := skeleton.find_bone(part)
		if id < 0:
			bones.clear()
			return
		bones.append(id)

func begin(floor_height: float, forward: Vector3, impact: Vector3, pack: Node3D = null) -> void:
	if not is_instance_valid(skeleton) or bones.size() != PARTS.size():
		return
	active = true
	elapsed = 0.0
	floor_y = floor_height
	points.clear()
	previous.clear()
	constraints.clear()
	radii.clear()
	rest.clear()
	before_impact.clear()
	original_axes.clear()
	for id in bones:
		before_impact.append(skeleton.get_bone_pose(id))
		var pose := skeleton.global_transform * skeleton.get_bone_global_pose(id)
		rest.append(pose)
		points.append(pose.origin)
	worn_pack = pack
	if is_instance_valid(worn_pack):
		# Keep the same fit relative to the animated torso, including scale.
		_pack_before_fall = worn_pack.transform
		_pack_from_torso = rest[PELVIS].affine_inverse() * worn_pack.global_transform
	var model_scale: float = skeleton.global_basis.x.length()
	var directions := [Vector3.ZERO,Vector3.UP,Vector3.RIGHT,Vector3.LEFT,Vector3.DOWN,Vector3.DOWN]
	var lengths := [0.0,.150,.242,.242,.154,.154]
	# Recover each model's rest-world axis without changing its imported bone offsets.
	for i in range(1,bones.size()):
		var axis: Vector3 = (rest[i].basis * directions[i]).normalized()
		if i in [SHOULDER_L,SHOULDER_R] and axis.dot((points[i]-points[PELVIS]).slide(Vector3.UP)) < 0.0:
			axis = -axis
		if i >= HIP_L and axis.y > 0.0: axis = -axis
		original_axes.append(axis)
		points.append(points[i]+axis*(lengths[i]*model_scale))
	torso_frame = _frame()
	for i in range(bones.size()):
		for j in range(i+1,bones.size()):
			_link(i,j)
	for i in range(1,bones.size()):
		_link(i,_tip(i))
	for i in range(points.size()):
		# Leaf points represent the palm / sole / crown, already close to the skin.
		var radius := .115 if i < bones.size() else (.145 if i == _tip(NECK) else .065)
		radii.append(radius)
		var side := forward.cross(Vector3.UP).normalized()
		var skid := impact.slide(Vector3.UP).limit_length(2.8)*.38
		var top: float = clampf((points[i].y-floor_y)/1.25,0.04,1.3)
		var roll := side*(.70*top + (.26 if i%2 else -.14))
		var velocity := forward*(.4+2.4*top) + skid + roll + Vector3.UP*clampf(impact.y*.47,-3.8,-1.45)
		previous.append(points[i] - velocity/60.0)
	_apply_pose()

func _tip(part: int) -> int:
	return PARTS.size() + part - 1

func _link(a: int,b: int) -> void:
	constraints.append(Vector3(a,b,points[a].distance_to(points[b])))

func _frame() -> Basis:
	var x := (points[SHOULDER_L]-points[SHOULDER_R]).normalized()
	var up := (points[NECK]-points[PELVIS]).slide(x).normalized()
	return Basis(x,up,x.cross(up).normalized())

func step(delta: float) -> void:
	if not active:
		return
	elapsed += delta
	var slices := maxi(1,ceili(delta * 120.0))
	var dt := delta / float(slices)
	for substep in slices:
		for i in points.size():
			var here := points[i]
			var motion := (here - previous[i]) * pow(.986,dt*120.0)
			# The initial velocity is recorded at 60 Hz; scale the first solver step.
			if elapsed == delta and substep == 0: motion *= dt*60.0
			previous[i] = here
			points[i] += motion - Vector3.UP * (15.0 * dt * dt)
		for pass_index in 7:
			for constraint in constraints:
				var a := int(constraint.x)
				var b := int(constraint.y)
				var span := points[b]-points[a]
				var length := span.length()
				if length < .00001:
					continue
				var fix := span * (.5 * (length-constraint.z)/length)
				points[a] += fix
				points[b] -= fix
			for i in points.size():
				points[i].y = maxf(floor_y+radii[i],points[i].y)
		for i in points.size():
			if points[i].y <= floor_y+radii[i]+.0002:
				previous[i] = points[i].lerp(previous[i],.45)
				previous[i].y = points[i].y
	_apply_pose()

func _apply_pose() -> void:
	var frame := _frame()
	var delta := frame * torso_frame.transposed()
	var to_model := skeleton.global_transform.affine_inverse()
	for i in bones.size():
		var basis: Basis = delta * rest[i].basis
		if i == NECK:
			# The crown proxy can still hit the floor, but the visible head stays
			# in its imported neck socket. Let it nod, not flop like a limb.
			var socket := basis.orthonormalized().transposed()
			var from := (socket * (delta * original_axes[i-1])).normalized()
			var goal := (socket * (points[_tip(i)]-points[i])).normalized()
			var tilt := Quaternion.IDENTITY
			if goal.length_squared() > .5:
				var swing := Quaternion(from,goal)
				var angle := tilt.angle_to(swing)
				if angle > .0001:
					tilt = tilt.slerp(swing,minf(1.0,HEAD_TILT_LIMIT/angle))
			var head := before_impact[i]
			skeleton.set_bone_pose_position(bones[i],head.origin)
			skeleton.set_bone_pose_rotation(bones[i],head.basis.get_rotation_quaternion() * tilt)
			continue
		if i != PELVIS:
			var from := (delta * original_axes[i-1]).normalized()
			var goal := (points[_tip(i)]-points[i]).normalized()
			if goal.length_squared() > .5:
				basis = Basis(Quaternion(from,goal)) * basis
		var pose := Transform3D(basis,points[i])
		skeleton.set_bone_global_pose(bones[i],to_model * pose)
		if i == PELVIS and is_instance_valid(worn_pack):
			worn_pack.global_transform = pose * _pack_from_torso

func reset() -> void:
	if active and is_instance_valid(skeleton):
		for i in bones.size():
			var pose := before_impact[i]
			skeleton.set_bone_pose_position(bones[i],pose.origin)
			skeleton.set_bone_pose_rotation(bones[i],pose.basis.get_rotation_quaternion())
			skeleton.set_bone_pose_scale(bones[i],pose.basis.get_scale())
	if is_instance_valid(worn_pack):
		worn_pack.transform = _pack_before_fall
	worn_pack = null
	active = false
