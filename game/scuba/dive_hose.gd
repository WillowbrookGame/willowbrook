extends MeshInstance3D
## One lightweight tube for local and remote divers. Endpoints follow their
## own bones; the middle guides put the slack outside the cheek and shoulder.
const SIDES := 6
const SUBDIVISIONS := 5
const RADIUS := .0066
const VALVE := Vector3(.095,.137,.064)

var tank: Node3D
var regulator: Node3D
var _last := PackedVector3Array()
var _tube := ImmediateMesh.new()
var _surface := StandardMaterial3D.new()

func setup(tanks: Node3D, mouth: Node3D) -> void:
	tank = tanks
	regulator = mouth
	mesh = _tube
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_surface.albedo_color = Color("#202e32")
	_surface.roughness = .85
	_surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	process_priority = 50
	_process(0.0)

func _process(_delta: float) -> void:
	if not is_instance_valid(tank) or not is_instance_valid(regulator): return
	var guides := PackedVector3Array([
		to_local(tank.to_global(VALVE)),
		to_local(tank.to_global(Vector3(.166,.149,.050))),
		to_local(tank.to_global(Vector3(.207,.180,-.011))),
		to_local(regulator.to_global(Vector3(-.215,-.069,-.186))),
		to_local(regulator.to_global(Vector3(-.202,-.052,-.072))),
		to_local(regulator.to_global(Vector3(-.151,-.012,.027))),
		to_local(regulator.to_global(Vector3(-.071,0,.039))),
	])
	if _last.size() == guides.size():
		var changed := false
		for i in guides.size():
			if _last[i].distance_squared_to(guides[i]) > .00000002:
				changed = true
				break
		if not changed: return
	_last = guides
	var centers := PackedVector3Array()
	for i in range(guides.size()-1):
		var a := guides[i]
		var b := guides[i+1]
		var pre := guides[i-1] if i > 0 else a*2-b
		var post := guides[i+2] if i+2 < guides.size() else b*2-a
		for sub in SUBDIVISIONS:
			centers.append(a.cubic_interpolate(b,pre,post,float(sub)/SUBDIVISIONS))
	centers.append(guides[-1])
	var normals := PackedVector3Array()
	var axis := Vector3.UP
	for i in centers.size():
		var tangent := (centers[mini(i+1,centers.size()-1)]-centers[maxi(i-1,0)]).normalized()
		axis = (axis-tangent*tangent.dot(axis)).normalized()
		if axis.length_squared() < .5: axis = tangent.cross(Vector3.RIGHT).normalized()
		var around := tangent.cross(axis)
		for side in SIDES:
			var angle := TAU*side/SIDES
			normals.append(axis*cos(angle)+around*sin(angle))
	_tube.clear_surfaces()
	_tube.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_surface)
	for ring in range(centers.size()-1):
		for side in SIDES:
			var nxt := (side+1)%SIDES
			for j in [ring*SIDES+side,(ring+1)*SIDES+side,(ring+1)*SIDES+nxt,
					ring*SIDES+side,(ring+1)*SIDES+nxt,ring*SIDES+nxt]:
				_tube.surface_set_normal(normals[j])
				_tube.surface_add_vertex(centers[int(j/SIDES)]+normals[j]*RADIUS)
	_tube.surface_end()
