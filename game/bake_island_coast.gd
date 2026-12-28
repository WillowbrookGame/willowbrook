extends SceneTree
## Offline only. Clockwise from the slide, in original beach XZ coordinates.
## Keep the fishing approaches near z=1, and leave a straight quay at the ferry.
const Shore = preload("res://game/ferry_shore.gd")
const OUTLINE = [
	Vector2(-56,8), Vector2(-54,2), Vector2(-47,.1), Vector2(-43,1),
	Vector2(-38,3.6), Vector2(-33,3.1), Vector2(-27,.3), Vector2(-22,.2),
	Vector2(-16,2), Vector2(-12,2.1), Vector2(-7,.4), Vector2(-3,.4),
	Vector2(3,.4), Vector2(7,.8), Vector2(12,2.3), Vector2(17,1.1),
	Vector2(20,.3), Vector2(25,2.9), Vector2(29,.7), Vector2(34,.3),
	Vector2(39,1.9), Vector2(43,1.3), Vector2(48,1.8), Vector2(51,5),
	Vector2(50,10), Vector2(52,15), Vector2(58,20), Vector2(56,25),
	Vector2(51,28), Vector2(49,35), Vector2(44,41), Vector2(37,42),
	Vector2(33,37), Vector2(31,32), Vector2(25,30), Vector2(19,34),
	Vector2(15,33), Vector2(11,36), Vector2(10.6,42.4), Vector2(8,42.4),
	Vector2(1,42.4), Vector2(-5,42.4), Vector2(-9,37), Vector2(-14,42),
	Vector2(-22,43), Vector2(-27,40), Vector2(-31,34), Vector2(-36,32),
	Vector2(-43,36), Vector2(-48,34), Vector2(-50,30), Vector2(-56,28),
	Vector2(-57,23), Vector2(-52,16), Vector2(-53,13)
]


func _initialize() -> void:
	bake.call_deferred()


func rounded(points: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in points.size():
		var a := points[i]
		var b := points[(i+1)%points.size()]
		result.append(a.lerp(b,.22))
		result.append(a.lerp(b,.78))
	return result


func vertex(st: SurfaceTool, point: Vector2, distance: float) -> void:
	st.set_uv(Vector2(distance,point.x))
	st.set_normal(Vector3.UP)
	st.add_vertex(Vector3(point.x,minf(0.,distance*.38),point.y))


func band(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, d: Vector2, near: float, far: float) -> void:
	vertex(st,a,near)
	vertex(st,b,near)
	vertex(st,c,far)
	vertex(st,a,near)
	vertex(st,c,far)
	vertex(st,d,far)


func rail(faces: PackedVector3Array, a: Vector2, b: Vector2) -> void:
	var low := Vector3(a.x,-.3,a.y)
	var high := Vector3(b.x,-.3,b.y)
	var up := Vector3.UP*(1.7 if a.y<4 else 4.)
	faces.append_array(PackedVector3Array([low,high,high+up,low,high+up,low+up]))


func bake() -> void:
	var points := PackedVector2Array(OUTLINE)
	var edge := rounded(rounded(points))
	var inner := PackedVector2Array()
	var toe := PackedVector2Array()
	var wall := PackedVector2Array()
	for i in points.size():
		var before := (points[i]-points[i-1]).normalized()
		var after := (points[(i+1)%points.size()]-points[i]).normalized()
		var tangent := (before+after).normalized()
		var inward := Vector2(-tangent.y,tangent.x)
		inner.append(points[i]+inward*2.6)
		toe.append(points[i]-inward*1.1)
	inner = rounded(rounded(inner))
	toe = rounded(rounded(toe))
	for i in edge.size():
		var limit := edge[i].lerp(inner[i],.06)
		if limit.y<4.: limit.y = maxf(limit.y,1.)
		wall.append(limit)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indices := Geometry2D.triangulate_polygon(inner)
	if indices.is_empty():
		push_error("Invalid interior")
		quit(1)
		return
	for index in indices: vertex(st,inner[index],2.6)
	var sides := PackedVector3Array()
	for i in edge.size():
		var j := (i+1)%edge.size()
		if (edge[j]-edge[i]).cross(inner[j]-edge[i])<=0. or (inner[j]-edge[i]).cross(inner[i]-edge[i])<=0.:
			push_error("Folded shoreline at "+str(edge[i]))
			quit(1)
			return
		band(st,edge[i],edge[j],inner[j],inner[i],0.,2.6)
		band(st,toe[i],toe[j],edge[j],edge[i],-.96,0.)
		var a := wall[i]
		var b := wall[j]
		# Split the guard at the existing pier approaches.
		if a.y<4. and b.y<4.:
			for span in [Vector2(-60,-2.2),Vector2(2.2,29.8),Vector2(34.2,60)]:
				var left := maxf(a.x,span.x)
				var right := minf(b.x,span.y)
				if right>left:
					rail(sides,a.lerp(b,inverse_lerp(a.x,b.x,left)),a.lerp(b,inverse_lerp(a.x,b.x,right)))
		elif a.y>39. and b.y>39.:
			if a.x>7.45 and b.x<7.45:
				rail(sides,a,a.lerp(b,inverse_lerp(a.x,b.x,7.45)))
			elif a.x>2.83 and b.x<2.83:
				rail(sides,a.lerp(b,inverse_lerp(a.x,b.x,2.83)),b)
			elif a.x<=2.83 or b.x>=7.45: rail(sides,a,b)
		else: rail(sides,a,b)
	var island := Node3D.new()
	island.name = "IslandSand"
	root.add_child(island)
	var source := load("res://game/beach_base.tscn").instantiate() as Node3D
	var sand := source.get_node("Sand").duplicate() as MeshInstance3D
	island.add_child(sand)
	source.free()
	var mat := sand.material_override.duplicate() as ShaderMaterial
	mat.set_shader_parameter("use_coast_distance",true)
	sand.material_override = mat
	sand.mesh = st.commit()
	var body := sand.get_node("SandBody") as StaticBody3D
	Shore.install(sand,body.get_node("BoxCollision"),Shore.ISLAND_BERTH)
	for collider in body.get_children(): collider.free()
	body.position = Vector3.ZERO
	var floor_hit := CollisionShape3D.new()
	floor_hit.shape = sand.mesh.create_trimesh_shape()
	body.add_child(floor_hit)
	var rails := StaticBody3D.new()
	rails.name = "ShoreGuard"
	rails.collision_layer = 2
	rails.collision_mask = 0
	island.add_child(rails)
	var guard := CollisionShape3D.new()
	var barrier := ConcavePolygonShape3D.new()
	barrier.set_faces(sides)
	barrier.backface_collision = true
	guard.shape = barrier
	rails.add_child(guard)
	for child in island.find_children("*","",true,false): child.owner = island
	var scene := PackedScene.new()
	var error := scene.pack(island)
	if error==OK: error = ResourceSaver.save(scene,"res://game/ferry_art/IslandSand.scn",ResourceSaver.FLAG_COMPRESS)
	print("Coast bake ",error," triangles ",sand.mesh.get_faces().size()/3," edges ",sides.size()/6)
	quit(error)
