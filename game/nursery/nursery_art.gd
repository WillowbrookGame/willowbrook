extends RefCounted
## Blender GLBs are visual only. Keep walkable space and gameplay anchors in Godot.
const SHELL := preload("res://game/nursery/art/little-nursery.glb")
const BENCH := preload("res://game/nursery/art/potting-bench.glb")
const POT := preload("res://game/nursery/art/terracotta-pot.glb")
const FLOWER := preload("res://game/nursery/art/red-flower.glb")
const MAT := preload("res://game/nursery/art/potting-mat.glb")
const TRAY := preload("res://game/nursery/art/order-tray.glb")
const SOIL := preload("res://game/nursery/art/soil-bin.glb")
const SCOOP := preload("res://game/nursery/art/potting-scoop.glb")
const SEEDS := preload("res://game/nursery/art/seed-packet.glb")
const CAN := preload("res://game/nursery/art/watering-can.glb")
const REPLACED := [
	"LittleNursery","MeshInstance3D2","MeshInstance3D3","MeshInstance3D4","MeshInstance3D5",
	"MeshInstance3D6","MeshInstance3D7","MeshInstance3D8","MeshInstance3D9","MeshInstance3D10",
	"MeshInstance3D11","MeshInstance3D12","MeshInstance3D13","MeshInstance3D14","MeshInstance3D15",
	"MeshInstance3D16","MeshInstance3D17","Sign_LittleNursery","Sign_Seeds&Flowers",
	"NurseryPot_27_1","NurseryPot_27_2","NurseryPot_27_3","NurseryPot_19_1","NurseryPot_19_2","NurseryPot_19_3",
	"PotSmall26","FlowerYellowA27","PotSmall28","FlowerYellowA29","PotSmall30","FlowerYellowA31",
]

static func add(parent: Node3D, model: PackedScene) -> Node3D:
	var result := model.instantiate() as Node3D
	parent.add_child(result)
	return result

static func replace_exterior(root: Node3D, old: Node3D) -> void:
	# Only this preview swaps the nursery; never touch the Community Garden siblings.
	for id in REPLACED:
		var prop := old.get_node_or_null(NodePath(id)) as Node3D
		if prop == null: continue
		prop.hide()
		prop.process_mode = Node.PROCESS_MODE_DISABLED
		prop.queue_free()
	# Relocate the two original landscape props that overlap the new footprint.
	var tree := old.get_node_or_null("../Trees/Tree_29") as Node3D
	if tree != null:
		tree.position.x = -28.9
		tree.position.z = 54.05
	var stone := old.get_node_or_null("../Pond/StoneSmallA10") as Node3D
	if stone != null:
		stone.position.x = -17.45
	var shell := add(root,SHELL)
	shell.name = "LittleNurseryBlender"
	var physical := StaticBody3D.new()
	physical.name = "NurseryFixtures"
	shell.add_child(physical)
	for side in [-1.0,1.0]:
		_solid(physical,Vector3(side*3.87,1.35,5.24),Vector3(.20,2.65,3.57))
		for row in [2.72,5.30]:
			_solid(physical,Vector3(side*2.70,.40,row),Vector3(1.05,.82,1.76))
		_solid(physical,Vector3(side*3.85,.12,-.72),Vector3(.67,.43,.67))
		_solid(physical,Vector3(side*3.57,.12,.59),Vector3(.67,.43,.67))
	_solid(physical,Vector3(0,1.36,7),Vector3(7.75,2.65,.18))
	var sign := Label3D.new()
	sign.name = "NurseryName"
	sign.text = "LITTLE NURSERY"
	sign.position = Vector3(0,2.885,3.247)
	sign.rotation.y = PI
	sign.font_size = 52
	sign.pixel_size = .0048
	sign.outline_size = 3
	sign.modulate = Color("#fff0c7")
	shell.add_child(sign)

static func _solid(parent: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.position = at
	parent.add_child(collider)
