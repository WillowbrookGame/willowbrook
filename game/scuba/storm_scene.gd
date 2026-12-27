extends Node3D
## Decorations exist only while this part of the bay is in view.
const ART:=preload("res://game/scuba/storm_art.gd")
const ROTATION:=preload("res://game/scuba/reef_rotation.gd")
var ship: MeshInstance3D
var boxes: Array[MeshInstance3D]=[]
var spray: Array[MeshInstance3D]=[]
var bubbles: Array[MeshInstance3D]=[]
var bags: Array[MeshInstance3D]=[]
var bodies: Array[StaticBody3D]=[]

func part(parent: Node,mesh: Mesh) -> MeshInstance3D:
	var item:=MeshInstance3D.new()
	item.mesh=mesh
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item

func _ready() -> void:
	ship=part(self,ART.new().vessel())
	var bag:=ART.new().bag()
	var foam:=ART.new().spray()
	var wake:=ART.new().bubbles()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(3.6,1.8,1.92)
	for i in 3:
		var box:=part(self,ART.new().container(i))
		boxes.append(box)
		spray.append(part(self,foam))
		bubbles.append(part(box,wake))
		for s in [-1,1]:
			var balloon:=part(box,bag)
			balloon.position=Vector3(s*1.35,1.02,0)
			bags.append(balloon)
		var body:=StaticBody3D.new()
		var collision:=CollisionShape3D.new()
		collision.shape=shape
		body.add_child(collision)
		body.collision_layer=0
		add_child(body)
		bodies.append(body)

func pose(event: Dictionary) -> void:
	var rules: Dictionary=ROTATION.LOG.TABLE.data.storm
	var lane: Array=rules.lanes[event.lane]
	var t: float=event.time
	var speed: float=(lane[2]-lane[1])/(2*rules.gap)
	ship.position=Vector3(lane[1]+speed*(t-rules.first),.19*sin(t*1.8),lane[0]-5.15)
	ship.rotation=Vector3(.09*sin(t*1.36),0 if speed>0 else PI,.023*sin(t*1.8))
	ship.visible=absf(ship.position.x)<90
	for i in 3:
		var row: Array=event.loads[i]
		var box:=boxes[i]
		var age:=ROTATION.age(i,t)
		var launched: bool=row[2]>0
		var flight: float=t-row[2]*.001 if launched else 0.
		var p:=ROTATION.point(event,i)
		var settled: bool=not launched and p.y<=rules.bed
		box.visible=age>=-1.7 and flight<10
		bodies[i].collision_layer=1 if settled else 0
		if settled: bodies[i].position=p
		spray[i].visible=age>=0 and age<1.55
		if spray[i].visible:
			spray[i].position=Vector3(p.x,0,p.z)
			var r:=1.+age*1.37
			spray[i].scale=Vector3(r,.035+1.47*sin(PI*age/1.55),r)
		if not box.visible: continue
		if age<0:
			var u:=1.+age/1.7
			p.x+=age*speed
			p.y=2.94+1.68*u-4.62*u*u
			p.z-=2.0*(1.-u)
		if launched and flight>9: box.scale=Vector3.ONE*maxf(.01,10-flight)
		else: box.scale=Vector3.ONE
		box.position=p
		var drift:=0. if settled else .082*sin(2*t+i)
		box.rotation=Vector3(.48*sin(PI*age/1.7) if age<0 else .45*drift,0,drift+.19*(row[1]-row[0]))
		bubbles[i].visible=not settled and age>=0 and p.y< -1.4
		bubbles[i].position.y=fposmod(t*2.8,.95)
		for j in 2:
			var lift:=bags[2*i+j]
			lift.visible=row[j]>0
			var size: float=.26+.74*row[j]/float(rules.capacity[i])
			lift.scale=Vector3.ONE*size
			lift.rotation.z=.062*sin(3*t+j)-box.rotation.z
