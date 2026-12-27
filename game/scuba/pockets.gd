extends Node3D
## Pockets swims on her back, faces the watching diver for calls and
## does a rolling dive after each handoff. All motion uses reef time.
const ART:=preload("res://game/scuba/otter_art.gd")
const GAME:=preload("res://game/scuba/otter_game.gd")
var head: MeshInstance3D
var tail: MeshInstance3D
var paws: Array[MeshInstance3D]=[]
var pose_root:=Node3D.new()
var wake: MeshInstance3D

static func part(parent: Node,mesh: Mesh) -> MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.mesh=mesh
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

func build(statue:=false) -> void:
	add_child(pose_root)
	part(pose_root,ART.new().otter("body"))
	head=part(pose_root,ART.new().otter("head"))
	head.position=Vector3(0,.638,.058)
	tail=part(pose_root,ART.new().otter("tail"))
	tail.position=Vector3(0,-.79,-.127)
	for i in 2:
		var arm:=part(pose_root,ART.new().otter("left" if i==0 else "right"))
		arm.position=Vector3((i*2-1)*.412,.04,.165)
		paws.append(arm)
	if statue:
		paws[1].rotation.z=1.19
		head.rotation.z=-.145
	else: wake=part(self,ART.new().wake())

func swim(t: float,face: Vector3,direction: Vector3,signal_side: int,flip: float) -> void:
	var look:=Vector3(face.x,0,face.z)
	if look.length_squared()<.01: look=direction
	var toward:=Basis.looking_at(look.normalized(),Vector3.UP,true)
	var forward:=Basis.looking_at(direction,Vector3.UP,true)
	var swim_weight:=smoothstep(6.,15.,face.length())
	pose_root.basis=toward.slerp(forward,swim_weight)
	pose_root.rotate_object_local(Vector3.RIGHT,.14+.076*cos(t*3.1)+swim_weight*.77+TAU*smoothstep(0.,1.,flip))
	pose_root.rotate_object_local(Vector3.FORWARD,.084*sin(t*2.3))
	tail.rotation.y=.54*sin(t*6.)
	tail.rotation.x=.21*cos(t*4.)
	head.rotation.z=-.14*sin(t*2.2)
	head.rotation.x=-.056*cos(t*4.1)
	for i in 2:
		var signum:=i*2-1
		paws[i].rotation.z=signum*(1.17 if signal_side==i else .09+.19*sin(t*5.+i*PI))
		paws[i].scale=Vector3.ONE*(1.27 if signal_side==i else 1.)
	wake.basis=forward
	wake.position=-direction*.75+Vector3.UP*fposmod(t*.92,.65)
