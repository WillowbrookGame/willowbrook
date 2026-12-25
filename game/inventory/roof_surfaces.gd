extends RefCounted
## Use the visible building meshes as the roof collision source, not a flat
## proxy at the peak. Only bake upper, upward-facing triangles of known buildings.
static func add(parent: Node3D, art: Node3D, min_height := 1.4) -> void:
	var inverse := parent.global_transform.affine_inverse()
	var upper: Array[Vector3] = []
	var lowest := INF
	var highest := -INF
	var pieces := art.find_children("*","MeshInstance3D",true,false)
	if art is MeshInstance3D: pieces.push_front(art)
	for mesh: MeshInstance3D in pieces:
		if mesh.mesh == null: continue
		var local := inverse * mesh.global_transform
		var bounds: AABB = local * mesh.get_aabb()
		lowest = minf(lowest,bounds.position.y)
		highest = maxf(highest,bounds.end.y)
		var faces := mesh.mesh.get_faces()
		for i in range(0,faces.size(),3):
			var a := local * faces[i]
			var b := local * faces[i+1]
			var c := local * faces[i+2]
			var normal := (c-a).cross(b-a).normalized()
			if normal.y >= .60:
				upper.append(a)
				upper.append(b)
				upper.append(c)
	if upper.is_empty() or highest-lowest < min_height: return
	var keep := PackedVector3Array()
	var threshold := lowest + (highest-lowest)*.51
	for i in range(0,upper.size(),3):
		var a := upper[i]
		var b := upper[i+1]
		var c := upper[i+2]
		if (a.y+b.y+c.y)/3.0 < threshold: continue
		keep.append(a)
		keep.append(b)
		keep.append(c)
	if keep.is_empty(): return
	var tri := ConcavePolygonShape3D.new()
	tri.set_faces(keep)
	attach(parent,tri)

static func attach(parent: Node3D, shape: ConcavePolygonShape3D) -> void:
	var solid := StaticBody3D.new()
	solid.name = "RoofSurface"
	solid.collision_layer = 1
	solid.collision_mask = 0
	parent.add_child(solid)
	var roof := CollisionShape3D.new()
	roof.shape = shape
	solid.add_child(roof)
