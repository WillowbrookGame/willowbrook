extends Resource
## Baked geometry and low-cost collision proxies for one stretch of the city.
@export var stone: Mesh
@export var glass: Mesh
@export var boxes: Array[Vector3]=[]
@export var drums: Array[Vector3]=[]

func build(parent: Node3D,lit: bool) -> Node3D:
	var block:=MeshInstance3D.new()
	block.mesh=stone
	block.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if glass:
		var windows:=MeshInstance3D.new()
		windows.mesh=glass
		windows.name="Windows"
		windows.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		windows.visible=lit
		block.add_child(windows)
	var body:=StaticBody3D.new()
	block.add_child(body)
	for i in range(0,boxes.size(),2):
		var part:=CollisionShape3D.new()
		var shape:=BoxShape3D.new()
		shape.size=boxes[i+1]
		part.shape=shape
		part.position=boxes[i]
		body.add_child(part)
	for i in range(0,drums.size(),2):
		var part:=CollisionShape3D.new()
		var shape:=CylinderShape3D.new()
		shape.radius=drums[i+1].x
		shape.height=drums[i+1].y
		part.shape=shape
		part.position=drums[i]+Vector3.UP*shape.height*.5
		body.add_child(part)
	parent.add_child(block)
	return block
