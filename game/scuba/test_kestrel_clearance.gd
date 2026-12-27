extends SceneTree
## Check the actual baked triangles, including decorative geometry that has
## no gameplay colliders. A few padded boxes cover the hull and its extremities.
const SHOAL:=preload("res://game/scuba/golden_shoal.gd")
const LOG:=preload("res://game/scuba/reef_events.gd")
const KIT:="res://game/scuba/reef_kit/kestrel-"
const PARTS:={
	"cabin":[Vector3(.8,.35,0),Vector3(19.4,4.1,5.8)],
	"hull":[Vector3(-.15,0,0),Vector3(20.9,7.5,9.4)],
	"bow":[Vector3(11.55,0,0),Vector3(3.,6.2,6.45)],
	"tail":[Vector3(-12.4,.9,0),Vector3(4.85,8.6,6.15)],
	"stern fins":[Vector3(-12,.5,0),Vector3(6.1,.52,13.35)],
	"bow fins":[Vector3(3.1,-1.9,0),Vector3(5.8,.53,11.5)],
	"tower":[Vector3(-1.4,4.42,0),Vector3(6.6,2.83,3.3)],
	"periscope":[Vector3(-.98,6.83,0),Vector3(4.53,2.25,.72)]
}

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world:=Node3D.new()
	root.add_child(world)
	for part: String in ["basin","garden"]:
		var mesh:=load(KIT+part+".res") as Mesh
		var body:=StaticBody3D.new()
		body.name=part
		var shape:=CollisionShape3D.new()
		var triangles:=mesh.create_trimesh_shape()
		triangles.backface_collision=true
		shape.shape=triangles
		body.add_child(shape)
		world.add_child(body)
	await physics_frame
	await physics_frame
	var space:=world.get_world_3d().direct_space_state
	var settings: Dictionary={}
	for part in PARTS:
		var q:=PhysicsShapeQueryParameters3D.new()
		var box:=BoxShape3D.new()
		box.size=PARTS[part][1]+Vector3.ONE*.56
		q.shape=box
		settings[part]=q
	var hit:={}
	var samples:=0
	var slot: Dictionary=LOG.TABLE.data.schedule[0]
	for frame in range(int(slot.duration*60)+1):
		var time:=frame/60.
		if time>slot.arrival and time<slot.departure: continue
		var ship:=LOG.vessel(time)
		samples+=1
		# Bound every phase of the lateral drift, including later visits when
		# the school is in a different place along its drift cycle.
		var local:=ship.affine_inverse()
		for home: Vector4 in SHOAL.HABITATS:
			var offset:=local*Vector3(home.x,home.y,home.z)
			if absf(offset.x)>20 or absf(offset.z)>12: continue
			for part: String in ["hull","bow","tail","stern fins","bow fins"]:
				var d: Vector3=(offset-PARTS[part][0]).abs()-PARTS[part][1]*.5
				if Vector2(maxf(d.x,0),maxf(d.z,0)).length()<1.42+1.37*home.w:
					var key:=str("Jelly ",home," ",part)
					if not hit.has(key): hit[key]=[time,time,offset]
					hit[key][1]=time
		for part in settings:
			var q: PhysicsShapeQueryParameters3D=settings[part]
			q.transform=ship.translated_local(PARTS[part][0])
			var contact:=space.get_rest_info(q)
			if contact.is_empty(): continue
			var key:=str(instance_from_id(contact.collider_id).name," ",part)
			if not hit.has(key): hit[key]=[time,time,contact.point]
			hit[key][1]=time
	for key in hit: push_error(str(key," first and last seconds, contact ",hit[key]))
	if hit.is_empty(): print("PASS Kestrel clearance at ",samples," poses against seabed, arch, towers, gardens and jellyfish")
	world.queue_free()
	await process_frame
	quit(int(not hit.is_empty()))
