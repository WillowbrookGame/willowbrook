extends RefCounted
## Cut the narrow ferry berth from its actual shore mesh and floor collider.
## Input is world XZ; only ferry shoreline is affected, not movement bounds.
const TOWN_BERTH := Rect2(-2.16,58.88,4.45,.92)
const ISLAND_BERTH := Rect2(2.83,39.76,4.62,2.62)
const QUAY_COLOR := Color("#6e817e")


static func install(ground: MeshInstance3D, floor_shape: CollisionShape3D, berth: Rect2) -> void:
	var corner := ground.to_local(Vector3(berth.position.x,0,berth.position.y))
	var opposite := ground.to_local(Vector3(berth.end.x,0,berth.end.y))
	ground.mesh = _notched_mesh(ground.mesh,corner.x,opposite.x,corner.z)
	_notch_collision(floor_shape,berth)
	var fixture := Node3D.new()
	fixture.name = "FerryQuay"
	ground.get_parent().add_child(fixture)
	# End and outer face of the new inlet. The pier supplies the inner face.
	var thickness := .16
	_quay_wall(fixture,Vector3(berth.get_center().x,-.24,berth.position.y-thickness*.5),Vector3(berth.size.x,.54,thickness))
	_quay_wall(fixture,Vector3(berth.end.x+thickness*.5,-.24,berth.get_center().y),Vector3(thickness,.54,berth.size.y))


static func _notched_mesh(source: Mesh, left: float, right: float, bank: float) -> ArrayMesh:
	var result := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var triangle_count := int((vertices.size() if indices.is_empty() else indices.size()) / 3.0)
		var out := SurfaceTool.new()
		out.begin(Mesh.PRIMITIVE_TRIANGLES)
		for tri in triangle_count:
			var poly: Array = []
			for j in 3:
				var i := tri*3+j if indices.is_empty() else indices[tri*3+j]
				poly.append([vertices[i],normals[i],uvs[i]])
			_triangulate(out,_trim(poly,0,left,true))
			_triangulate(out,_trim(poly,0,right,false))
			var middle := _trim(_trim(poly,0,left,false),0,right,true)
			_triangulate(out,_trim(middle,2,bank,true))
		out.generate_tangents()
		out.set_material(source.surface_get_material(surface))
		out.commit(result)
	return result


static func _trim(poly: Array, axis: int, limit: float, less_than: bool) -> Array:
	var next: Array = []
	if poly.is_empty():
		return next
	var prev: Array = poly.back()
	for curr: Array in poly:
		var a: float = prev[0][axis]
		var b: float = curr[0][axis]
		var a_in := a <= limit if less_than else a >= limit
		var b_in := b <= limit if less_than else b >= limit
		if a_in != b_in:
			var t := inverse_lerp(a,b,limit)
			next.append([prev[0].lerp(curr[0],t),prev[1].lerp(curr[1],t).normalized(),prev[2].lerp(curr[2],t)])
		if b_in:
			next.append(curr)
		prev = curr
	return next


static func _triangulate(out: SurfaceTool, polygon: Array) -> void:
	for i in range(1,polygon.size()-1):
		for at in [0,i,i+1]:
			var v: Array = polygon[at]
			out.set_normal(v[1])
			out.set_uv(v[2])
			out.add_vertex(v[0])


static func _notch_collision(source: CollisionShape3D, berth: Rect2) -> void:
	var old: BoxShape3D = source.shape as BoxShape3D
	var box := AABB(source.global_position-old.size*.5,old.size)
	var bank := berth.position.y
	var end := box.end.z
	var parent := source.get_parent()
	source.disabled = true
	for rect: Rect2 in [
		Rect2(box.position.x,box.position.z,box.size.x,bank-box.position.z),
		Rect2(box.position.x,bank,berth.position.x-box.position.x,end-bank),
		Rect2(berth.end.x,bank,box.end.x-berth.end.x,end-bank)
	]:
		var split := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(rect.size.x,box.size.y,rect.size.y)
		split.shape = shape
		parent.add_child(split)
		split.global_position = Vector3(rect.get_center().x,box.get_center().y,rect.get_center().y)


static func _quay_wall(fixture: Node3D, at: Vector3, size: Vector3) -> void:
	var mesh := MeshInstance3D.new()
	var stone := BoxMesh.new()
	stone.size = size
	mesh.mesh = stone
	var material := StandardMaterial3D.new()
	material.albedo_color = QUAY_COLOR
	material.roughness = .96
	mesh.material_override = material
	fixture.add_child(mesh)
	mesh.global_position = at
	var wall := StaticBody3D.new()
	wall.collision_mask = 0
	# Keep feet on the existing approach. As with the other shore rails,
	# this shape extends above the visible retaining face.
	mesh.add_child(wall)
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x,1.85,size.z)
	hit.shape = box
	wall.add_child(hit)
	hit.position.y = .84
