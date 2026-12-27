extends Node3D
## Personal pursuit, like Pebble's escort. A bump only interrupts the current attempt.
const ART:=preload("res://game/scuba/canyon_art.gd")
const CENTERS:=[Vector3(85,-18,-75),Vector3(96,-19,-86)]
var sharks: Array[Node3D]=[]
var heat:=[0.0,0.0]
var plume:=MultiMeshInstance3D.new()
var lure:=0.0
var cool:=0.0
var grace:=0.0
var hidden:=false
var threat:=0.0
var gap:=INF
var noisy:=false
var danger:=false
var push:=Vector3.ZERO
var clock:=0.0
var reef: Node3D

func setup(scene: Node3D) -> void:
	reef=scene
	reef.wildlife.build_bubbles(plume,self)
	for i in 2:
		var shark: Node3D=reef.art._asset(reef.art.FISH+"Shark.glb",_lane(i),4.8+i*.48,2.3*i)
		shark.name="CanyonScout"+str(i)
		sharks.append(shark)
		reef.art.encounters.append({"node":shark,"species":"Shark","range":16.0})

func distract(at: Vector3) -> void:
	if cool>0: return
	lure=5.8
	cool=10.0
	var lateral:=Vector3.LEFT.rotated(Vector3.UP,reef._yaw)
	plume.position=at+lateral*4.8
	plume.position.x=clampf(plume.position.x,76,111)
	plume.position.z=clampf(plume.position.z,-104,-62)
	plume.position.y=clampf(at.y,-26,-13)

func _lane(i: int) -> Vector3:
	var t:=clock*(.278 if i else -.305)+2.4*i
	return CENTERS[i]+Vector3(cos(t)*10.9,sin(t*2)*2.05,sin(t)*8.7)

func _cover(at: Vector3) -> bool:
	for pos: Vector3 in ART.COVER:
		if at.y<=pos.y+1.8 and Vector2(pos.x-at.x,pos.z-at.z).length()<3.2: return true
	return false

func update(dt: float,blocked: bool,_riding: bool) -> bool:
	clock+=dt
	var at: Vector3=reef.diver.position
	var speed: float=reef.diver.velocity.length()
	cool=maxf(0,cool-dt)
	lure=maxf(0,lure-dt)
	grace=maxf(0,grace-dt)
	plume.visible=lure>0
	if plume.visible:
		for i in plume.multimesh.instance_count:
			var phase:=fposmod(clock*.57+i*.618,1)
			var d:=Vector3.RIGHT.rotated(Vector3.UP,i*2.4+phase)*(1.8*phase+.32)
			plume.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*(.13+.19*phase)),d+Vector3.UP*5*phase))
	hidden=_cover(at)
	danger=at.x>76 and at.z< -60 and at.z>=-108 and at.y< -11.75
	noisy=speed>6.1 or (reef.valley.riding and speed>1)
	var exposed:=danger and not hidden and not blocked and grace<=0 and lure<=0
	var bumped:=false
	threat=0
	gap=INF
	push=push.move_toward(Vector3.ZERO,dt*11)
	for i in 2:
		var shark:=sharks[i]
		# Avoid filling the lens with a passing flank, especially during a cut.
		var eye: Vector3=reef.camera.position
		var sight:=Geometry3D.get_closest_point_to_segment(shark.position,eye,eye.lerp(at,.8))
		shark.visible=shark.position.distance_to(sight)>1.84 or (lure<=0 and grace<=0 and shark.position.distance_to(eye)>3.4)
		var offset:=at-shark.position
		var dist:=offset.length()
		gap=minf(gap,dist)
		var seen:=shark.basis.z.normalized().dot(offset.normalized())>-.12
		var reach:=19.5 if noisy else (12.8 if speed>2.9 else 7.6)
		var alert:=exposed and dist<reach and (seen or noisy or dist<5.5)
		var pursuit: bool=heat[i]>=1 and exposed and dist<22
		heat[i]=move_toward(heat[i],1.0 if alert or pursuit else 0.0,dt*(1.8 if noisy else .63) if exposed else dt*3.5)
		var target:=_lane(i)
		var pace:=4.6
		if lure>0:
			target=plume.position+Vector3(cos(clock*2+i*PI)*2,1,sin(clock*2+i*PI)*2)
			pace=8.4
		elif pursuit or alert:
			target=at
			pace=(12.5 if noisy else 7.35) if pursuit else 2.3
		elif grace>0:
			target+=Vector3(0,-4,-5)
			pace=9
		threat=maxf(threat,heat[i])
		if pursuit and dist<2.35:
			grace=4.8
			exposed=false
			bumped=true
			push=(offset.normalized()+Vector3.UP*.7).normalized()*9
			heat[i]=0
		var forward:=shark.position.direction_to(target)
		if forward.length_squared()<.1: continue
		if absf(forward.y)>.995: forward=(forward+Vector3.RIGHT*.15).normalized()
		var frame:=shark.basis.orthonormalized().slerp(Basis.looking_at(forward,Vector3.UP,true),1-exp(-dt*5))
		shark.basis=frame.scaled(Vector3.ONE*(4.8+i*.48))
		shark.position=shark.position.move_toward(target,pace*dt)
	return bumped
