extends StaticBody3D
## Exact scenery triangles for personal gliders and jetpacks only. The park
## owns the pending work, so turning back midway retires it with the park.
const REGIONS := ["ValleyFloor","LaunchBluff","WestCliffs","EastCliffs",
	"ScenicRidge","EastBasin/FarRidge","HillVillage"]
var _remaining: Array[MeshInstance3D] = []
var _faces := {}
var _active_layer := 0

func collect(scenery: Node3D) -> void:
	# Register shapes with physics while the rest of the park sleeps.
	# Layer zero keeps them out of Town queries until the pilot arrives.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_mask = 0
	collision_layer = 0
	for path in REGIONS:
		for piece: MeshInstance3D in scenery.get_node(path).find_children("*","MeshInstance3D",true,false):
			if piece.mesh != null: _remaining.append(piece)
	_remaining.reverse()

func pending() -> bool:
	return not _remaining.is_empty()

func set_active_layer(layer: int) -> void:
	_active_layer = layer
	if not pending(): collision_layer = layer

func advance() -> void:
	var piece := _remaining.back() as MeshInstance3D
	var mesh := piece.mesh
	# Extract each distinct resource once. Several cliffs reuse the same
	# rock at different scales. Give extraction its own frame on the trail.
	if not _faces.has(mesh):
		_faces[mesh] = mesh.get_faces()
		return
	_remaining.pop_back()
	var points: PackedVector3Array = _faces[mesh]
	if not points.is_empty():
		var local := global_transform.affine_inverse() * piece.global_transform
		var polygon := ConcavePolygonShape3D.new()
		polygon.set_faces(local * points)
		var shape := CollisionShape3D.new()
		shape.shape = polygon
		add_child(shape)
	if not pending():
		_faces.clear()
		collision_layer = _active_layer
