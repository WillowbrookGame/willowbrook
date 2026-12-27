extends Node3D
## Streamable artwork. No timers or account state live on this node.
const LOG:=preload("res://game/scuba/reef_events.gd")
const ART:=preload("res://game/scuba/kestrel_art.gd")
const REGION:=preload("res://game/scuba/lantern_sound.gd")
const KIT:="res://game/scuba/reef_kit/kestrel-"
var skin:=Node3D.new()
var bridge:=Node3D.new()
var body:=AnimatableBody3D.new()
var prop: MeshInstance3D
var drone: MeshInstance3D
var panels: Array[MeshInstance3D]=[]
var lights: Array[MeshInstance3D]=[]
var signals: Array[Mesh]=[]
var watch: Label3D
var _late:=false

static func add_mesh(parent: Node3D,mesh: Mesh,p:=Vector3.ZERO) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.position=p
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

static func solid(parent: CollisionObject3D,shape: Shape3D,p: Vector3) -> CollisionShape3D:
	var collider:=CollisionShape3D.new()
	collider.shape=shape
	collider.position=p
	parent.add_child(collider)
	return collider

static func column(parent: StaticBody3D,p: Vector3,r: float,h: float) -> void:
	var shape:=CylinderShape3D.new()
	shape.radius=r
	shape.height=h
	solid(parent,shape,p+Vector3.UP*h*.5)

static func land(parent: Node3D,mesh: Mesh) -> Node3D:
	var basin:=add_mesh(parent,mesh)
	var rock:=StaticBody3D.new()
	basin.add_child(rock)
	for spec in REGION.REEFS:
		for i in 3:
			column(rock,Vector3(spec[0],REGION.bed(spec[1])+i*spec[2]/3.,spec[1]),spec[3]*(.82-i*.225),spec[2]/3.)
	for top: Vector3 in REGION.MOORINGS:
		column(rock,Vector3(top.x,REGION.bed(top.z),top.z),1.06,top.y+1.2-REGION.bed(top.z))
	var gate:=REGION.GATE
	for z: float in [gate.z-10,gate.z+10]:
		column(rock,Vector3(gate.x,REGION.bed(z),z),2.,-8-REGION.bed(z))
	for i in 20:
		var a:=TAU*i/20
		var block:=BoxShape3D.new()
		block.size=Vector3(2.98,1.19,3.2)
		solid(rock,block,gate+Vector3.UP.rotated(Vector3.RIGHT,a)*9.95).rotation.x=a
	return basin

func build(asset: Mesh) -> void:
	add_child(skin)
	add_child(bridge)
	bridge.hide()
	add_mesh(skin,asset)
	prop=add_mesh(skin,load(KIT+"screw.res"),Vector3.LEFT*14.2)
	body.sync_to_physics=false
	add_child(body)
	var core:=CapsuleShape3D.new()
	core.radius=4.09
	core.height=25.75
	solid(body,core,Vector3(.25,0,0)).rotation.z=PI/2
	var tower:=BoxShape3D.new()
	tower.size=Vector3(6.38,2.46,3)
	solid(body,tower,Vector3(-1.4,4.55,0))
	var beam:=CylinderMesh.new()
	beam.top_radius=.45
	beam.bottom_radius=4.2
	beam.height=19
	beam.cap_top=false
	beam.cap_bottom=false
	var shine:=ShaderMaterial.new()
	shine.shader=preload("res://game/scuba/sub_light.gdshader")
	beam.material=shine
	for side: int in [-1,1]:
		var light:=add_mesh(skin,beam,Vector3(20.06,-2.48,side*3.5))
		lights.append(light)
		var title:=Label3D.new()
		title.text="K E S T R E L     •     07"
		title.font_size=64
		title.pixel_size=.012
		title.outline_size=10
		title.modulate=ART.INK
		title.outline_modulate=ART.CREAM
		title.position=Vector3(2.74,2.19,side*3.42)
		title.rotation=Vector3(-side*.64,PI if side<0 else 0,0)
		skin.add_child(title)
	for i in 4:
		for state in [false,true]:
			signals.append(ART.new().instrument(i,state))
		panels.append(add_mesh(skin,signals[i*2],LOG.station(i)+Vector3.BACK*.48))

func _cabin() -> void:
	add_mesh(bridge,load(KIT+"cabin.res"))
	drone=add_mesh(bridge,load(KIT+"pilot.res"),Vector3(6.9,.15,-1.78))
	watch=Label3D.new()
	bridge.add_child(watch)
	watch.position=Vector3(9.94,1.85,0)
	watch.rotation.y=-PI/2
	watch.font_size=48
	watch.pixel_size=.0042
	watch.modulate=ART.INK
	watch.outline_size=0
	_late=true

func pose(ship: Transform3D,t: float,mask: int,crew: int,aboard: bool,heading: String) -> void:
	transform=ship
	if aboard and not _late: _cabin()
	skin.visible=not aboard
	body.collision_layer=0 if aboard else 1
	bridge.visible=aboard
	if aboard:
		watch.text=heading
		drone.position.y=.1+.14*sin(t*2.8)
		drone.rotation.y=.15+.25*cos(t*1.75)
	prop.rotation.x=-t*2.6
	for j in 2:
		lights[j].rotation=Vector3(0,(.14+.09*sin(t))*(1-j*2),1.46+.056*sin(t*.85))
	for i in 4:
		var done: bool=(mask&(1<<i))!=0 if i<3 else (crew==7 and (mask&7)!=0)
		panels[i].mesh=signals[i*2+int(done)]
		if i!=1: panels[i].rotation.z=t*(.64+i*.1) if not done else 0.
		panels[i].scale=Vector3.ONE*(1.0 if done else 1.+.056*sin(5*t))
