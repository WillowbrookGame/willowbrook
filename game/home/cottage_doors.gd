extends Node3D
## Finished 180-degree open doors. The leaves and casing fit within the
## existing 1 cm wall reveal: neither a flush item nor a walking route loses space.
const LEAF := preload("res://game/home/cottage_door_leaf.gdshader")
const OAK := Color("a76139")
const AMBER := Color("e8b36d")
const WALNUT := Color("674231")
const GOLD := Color("c89348")
var doors: Array[Dictionary] = []
var _materials: Dictionary = {}
var _batches: Dictionary = {}


func build(layout: Node3D, shells: Array[Node3D]) -> void:
	var main := shells[0].get_node("EntryLintel") as MeshInstance3D
	_door(Vector3(main.position.x,0,main.position.z),0.0,-1)
	for i in shells.size()-1:
		var link := shells[i].get_node("PartitionLintel") as MeshInstance3D
		var at := layout.to_local(link.global_position)
		_door(Vector3(at.x,0,at.z),PI*.5,i)


func _door(at: Vector3, yaw: float, west: int) -> void:
	var portal := Node3D.new()
	portal.name = "EntryDoor" if west<0 else "ConnectingDoor%d" % (west+1)
	add_child(portal)
	portal.position = at
	portal.rotation.y = yaw
	var trim := Node3D.new()
	trim.name = "OpenFrame"
	portal.add_child(trim)
	for side in [-1,1]:
		# Keep the unmodified walk-through; slight reveal offsets avoid z-fighting.
		var jamb: float = 1.5*side
		_box(trim,"Jamb",Vector3(jamb+side*.058,1.65,0),Vector3(.118,3.3,.195),OAK)
		_box(trim,"Lip",Vector3(jamb+side*.13,1.65,0),Vector3(.028,3.3,.198),AMBER)
		_box(trim,"Quoin",Vector3(jamb+side*.077,3.35,0),Vector3(.154,.18,.198),WALNUT)
		_box(trim,"Base",Vector3(jamb+side*.077,.12,0),Vector3(.17,.24,.198),WALNUT)
	_box(trim,"Lintel",Vector3(0,3.382,0),Vector3(3,.164,.196),OAK)
	_box(trim,"Cap",Vector3(0,3.485,0),Vector3(3.34,.041,.198),AMBER)
	_box(trim,"SillPlate",Vector3(0,3.312,0),Vector3(3,.025,.198),WALNUT)
	# Entry leaves are on the house side. Each partition has one parked
	# leaf facing each room, so a visitor sees a finished door both ways.
	_leaf(trim,-1,-1,west<0)
	_leaf(trim,1,-1 if west<0 else 1,west<0)
	var threshold := Node3D.new()
	threshold.name = "Threshold"
	portal.add_child(threshold)
	_box(threshold,"OakSill",Vector3(0,.002,0),Vector3(3,.004,.31),WALNUT)
	for z in [-.117,.117]:
		_box(threshold,"SillEdge",Vector3(0,.005,z),Vector3(3,.004,.023),GOLD)
	_batch(trim)
	_batch(threshold)
	doors.append({"frame":trim,"threshold":threshold,"west":west})


func _leaf(parent: Node3D, side: int, face: int, front: bool) -> void:
	# A thin shutter pinned back against the wall; profiling is painted into
	# the material, not modeled into space players can walk or build in.
	var slab := MeshInstance3D.new()
	slab.name = "ParkedLeafLeft" if side<0 else "ParkedLeafRight"
	var mesh := QuadMesh.new()
	mesh.size = Vector2(1.284,3.065)
	slab.mesh = mesh
	var color := ShaderMaterial.new()
	color.shader = LEAF
	color.set_shader_parameter("entry",front)
	color.set_shader_parameter("handle_left",side*face>0)
	slab.material_override = color
	parent.add_child(slab)
	slab.position = Vector3(side*(1.64+mesh.size.x*.5),mesh.size.y*.5+.13,face*.095)
	slab.rotation.y = 0.0 if face>0 else PI
	# Hinge plates occupy casing width, not the passage.
	for y in [.57,1.62,2.67]:
		_box(parent,"Hinge",Vector3(side*1.625,y,face*.096),Vector3(.072,.19,.006),GOLD)


func _box(parent: Node3D, _title: String, at: Vector3, size: Vector3, tint: Color) -> void:
	if not _batches.has(parent): _batches[parent] = {}
	var pieces: Dictionary = _batches[parent]
	if not pieces.has(tint): pieces[tint] = []
	pieces[tint].append(Transform3D(Basis.from_scale(size),at))


func _batch(parent: Node3D) -> void:
	# One draw call per color instead of one per length of timber.
	var pieces: Dictionary = _batches[parent]
	for tint: Color in pieces:
		if not _materials.has(tint):
			var mat := StandardMaterial3D.new()
			mat.albedo_color = tint
			mat.roughness = .86
			_materials[tint] = mat
		var unit := BoxMesh.new()
		unit.size = Vector3.ONE
		unit.material = _materials[tint]
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = unit
		mesh.instance_count = pieces[tint].size()
		for i in mesh.instance_count:
			mesh.set_instance_transform(i,pieces[tint][i])
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = mesh
		parent.add_child(batch)
	_batches.erase(parent)


func cutaway(room: int, angle: float) -> void:
	for door: Dictionary in doors:
		var west: int = door.west
		door.frame.visible = room<0 or ((room==0 and cos(angle)<-.05) if west<0 else (room==west and sin(angle)<-.05) or (room==west+1 and sin(angle)>.05))
		door.threshold.visible = room<0 or (room==0 if west<0 else room in [west,west+1])
