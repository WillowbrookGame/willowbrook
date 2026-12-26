extends RefCounted
## One independent stroke per seat. All paddle targets are in hull space, so
## leaning the rider cannot swing the shaft down through the inflatable tube.
const River := preload("res://game/rapids/river.gd")
const Paint := preload("res://game/snowbell/shapes.gd")
const PERIOD := .6 # twelve simulation ticks
const HANDLE := .85
const TIP := -1.68
const LENGTH := 2.82
const LOWER_GRIP := .465

var seat: Node3D
var hull: Node3D
var paddle: MeshInstance3D
var spray: MeshInstance3D
var rig: Skeleton3D
var side: int
var stroke_at := -PERIOD
var queued := false
var arms := []
var bracing := 0.
var last_time := 0.
static var droplets: ArrayMesh

func _init(rider: Node3D,shaft: MeshInstance3D,skeleton: Skeleton3D,bank: int) -> void:
	seat = rider
	hull = rider.get_parent()
	paddle = shaft
	rig = skeleton
	side = bank
	for hand in ["left","right"]:
		var arm := rig.find_bone("arm-"+hand)
		var elbow := rig.find_bone("elbow-"+hand)
		var wrist := rig.find_bone("wrist-"+hand)
		arms.append([arm,elbow,wrist])
	if not droplets:
		var shape := Paint.new()
		for k in 8:
			var a := k*2.4
			var at := Vector3(.23*sin(a),.11+.066*(k%4),.21+.27*cos(a))
			shape.ball(at,Vector3(.081,.11+.037*(k%3),.09),Paint.SNOW if k%3 else Paint.ICE,5)
		droplets = shape.mesh()
	spray = MeshInstance3D.new()
	spray.mesh = droplets
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hull.get_parent().add_child(spray)
	spray.hide()

func pose(t: float,key: int,lean: float,tandem: bool,afloat: bool) -> void:
	var dt := maxf(0.,t-last_time)
	last_time = t
	bracing = move_toward(bracing,1. if key&River.BRACE else 0.,dt*7.)
	if not afloat:queued = false
	if (queued or key&River.PADDLE) and afloat and t-stroke_at>=PERIOD:
		stroke_at = t
		queued = false
	# Reach, plant, draw past the hip, then turn the blade edge-on for
	# recovery. Releasing a tap does not interrupt the pull.
	var u := clampf((t-stroke_at)/PERIOD,0.,1.)
	var reach := smoothstep(0.,.22,u)-2.*smoothstep(.22,.67,u)+smoothstep(.67,1.,u)
	var wet := (smoothstep(.09,.27,u)-smoothstep(.56,.80,u))*(1.-bracing)
	# Two paddlers on the same side can be at opposite ends of a stroke.
	var sweep := (.15 if tandem else .49)*reach
	var pitch := .33+(.264-.054*reach*reach)*wet-.105*bracing+.012*sin(3.*t)
	seat.rotation = Vector3(-.022-.083*reach-.084*bracing,(.25 if tandem else .37)*side*reach,-.055*side-.057*lean)
	var grip := Vector3(side*(.895+.016*reach),1.231+.026*wet-.04*maxf(0.,reach),
			seat.position.z-.326+(.035 if tandem else .061)*reach)
	var axis := Vector3(-side*cos(pitch)*cos(sweep),sin(pitch),cos(pitch)*sin(sweep))
	var across := axis.cross(Vector3.BACK).normalized().rotated(axis,side*.97*(1.-wet))
	var basis := Basis(across,axis*LENGTH/(HANDLE-TIP),across.cross(axis))
	paddle.transform = Transform3D(basis,grip-basis.y*HANDLE)
	var local := rig.global_transform.affine_inverse()*hull.global_transform
	for j in 2:
		var dir := 1 if j==0 else -1
		var target := grip if dir==side else grip-axis*LOWER_GRIP
		_grab(arms[j],local*target,dir)
	spray.hide()
	if afloat and wet>0.:
		var tip := hull.transform*(grip-axis*LENGTH)
		if tip.y<.08:
			var top := hull.transform*grip
			spray.position = tip.lerp(top,(.06-tip.y)/(top.y-tip.y))
			spray.rotation.y = hull.rotation.y
			var splash := wet*smoothstep(.08,-.16,tip.y)
			spray.scale = Vector3(splash,splash*(1.4+.6*sin(6.*PI*u)),splash)
			spray.show()

# Solve the two arm segments in skeleton space, allowing for the distance
# between the wrist joint and the centre of the mitten.
func _grab(chain: Array,target: Vector3,dir: int) -> void:
	var arm: int = chain[0]
	var elbow: int = chain[1]
	var wrist: int = chain[2]
	var delta := target-rig.get_bone_global_pose(arm).origin
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(arm)).basis
	if elbow<0 or wrist<0:
		rig.set_bone_pose_rotation(arm,Quaternion(Vector3.RIGHT*dir,(parent.inverse()*delta).normalized()))
		return
	var upper := rig.get_bone_pose_position(elbow)
	var lower := rig.get_bone_pose_position(wrist)
	var a := upper.length()
	var b := lower.length()+.018
	var length := clampf(delta.length(),.02,a+b-.0001)
	var aim := delta.normalized()
	var bend := Vector3(dir,-.86,-.78).slide(aim).normalized()
	var along := (a*a-b*b+length*length)/(2.*length)
	var joint := aim*along+bend*sqrt(maxf(0.,a*a-along*along))
	var turn := Quaternion(upper.normalized(),(parent.inverse()*joint).normalized())
	rig.set_bone_pose_rotation(arm,turn)
	var forearm := (parent*Basis(turn)).inverse()*(aim*length-joint)
	rig.set_bone_pose_rotation(elbow,Quaternion(lower.normalized(),forearm.normalized()))
