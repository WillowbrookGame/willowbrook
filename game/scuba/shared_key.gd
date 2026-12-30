extends "res://game/scuba/shared_platform.gd"
## The Key uses the same pier-local walking controller as the Reef.
## All positions, including the ladder, come from the existing voyage survey.
const KeyArt = preload("res://voyage_key.gd")
const Paint = preload("res://game/snowbell/shapes.gd")
var account
var center: Vector3
var detail: Node3D
var check_after := 0
var batch
var mooring: Vector3
var free_berth := false

func mount(stop: Dictionary, net) -> void:
	port=stop
	account=net
	global_position=at(port.dock)
	center=at(port.center)-global_position
	mooring=global_position+at(port.berth)
	batch=Paint.new()
	KeyArt.silhouette(self,self,center,port)
	batch.put(self,"Headland")
	batch=null

# Keep the glass independent for the shared clock. The rest of the
# silhouette and the close scenery each cost one painted mesh.
func cone(parent: Node3D, p: Vector3, r: float, top: float, h: float, color: Color, sides:=8) -> MeshInstance3D:
	if color!=KeyArt.GOLD:
		batch.cone(p,h,r,top,color,sides)
		return null
	var lamp := MeshInstance3D.new()
	var glass := CylinderMesh.new()
	glass.radial_segments=sides
	glass.top_radius=top
	glass.bottom_radius=r
	glass.height=h
	lamp.mesh=glass
	var paint := StandardMaterial3D.new()
	paint.albedo_color=color
	lamp.material_override=paint
	parent.add_child(lamp)
	lamp.position=p+Vector3.UP*h*.5
	return lamp

func box(parent: Node3D, p: Vector3, size: Vector3, color: Color) -> void:
	batch.box(p if parent==detail else parent.transform*p,size,color)

func _slab(parent: Node3D, width: float, length: float) -> void:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size=Vector3(width,.5,length)
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape=shape
	floor_shape.position.y=-.25
	body.add_child(floor_shape)
	parent.add_child(body)

func stream(field, gap: float) -> void:
	if not detail and gap<143.:
		detail=Node3D.new()
		add_child(detail)
		batch=Paint.new()
		posts=KeyArt.detail(self,detail,center,port)
		field.add_ladder(self,detail,port.id,global_position)
		batch.put(detail,"BoardwalkAndPines")
		batch=null
		check_after=Engine.get_physics_frames()+2
	elif detail and gap>185.:
		detail.queue_free()
		detail=null
		posts.clear()
		detail_ready=false
	elif detail and not detail_ready and Engine.get_physics_frames()>=check_after:
		var space := get_world_3d().direct_space_state
		for z in [6.,12.,20.,center.z]:
			for x in [-1.,1.]:
				var p := global_position+Vector3(x,FLOOR,z)
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.4,p-Vector3.UP*.35))
				if hit.is_empty() or not detail.is_ancestor_of(hit.collider) or hit.normal.y<.8 or absf(hit.position.y-p.y)>.16: return
		detail_ready=true

func allowed(p: Vector3) -> bool:
	var offset := Vector2(p.x-center.x,p.z-center.z)
	if offset.length()>=port.radius-3. and not (absf(p.x)<=2. and p.z>=5.5 and p.z<=center.z): return false
	for post: Vector3 in posts:
		if offset.distance_to(Vector2(post.x,post.z))<post.y:return false
	return true
