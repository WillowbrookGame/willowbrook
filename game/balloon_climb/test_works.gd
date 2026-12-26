extends SceneTree
## Check each region against the actual Blender exports, including narrow decks
## and equipment that must fall away with a moving or breakable surface.
const Course := preload("res://game/balloon_climb/course.gd")
const PARTS := {"gate":"Gate","wind":"Fan","rotor":"Rotor","pendulum":"Weight","belt":"Rollers"}
var failures := 0
var kit: Course.Works

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,id: int,detail: String) -> void:
	if ok: return
	failures += 1
	push_error("Platform %d (%s) %s"%[id, Course.kind(id), detail])

func fitted(item: MeshInstance3D,id: int,part: String) -> void:
	# Godot renames sibling instances. Match Blender parts by their resource.
	var ok := is_instance_valid(item) and item.mesh!=null
	if ok and kit.meshes.has(part): ok = item.mesh==kit.meshes[part]
	elif ok: ok = (part=="Rollers" or item.name==part) and item.mesh is ArrayMesh
	check(ok,id,"missing "+part)

func run() -> void:
	var course := Course.new()
	root.add_child(course)
	course.build(false)
	# At launch prime the resources but keep the playable window unchanged.
	var initial := course.active.size()
	course.prime_leg(2)
	course.prime_leg(3)
	check(course.departures.size()==2 and initial==course.active.size(),0,"unexpected warmup bodies")
	course.sky.warm(1)
	var pending := course.sky.next_sky
	for band in 8:
		course.sky.warm(1)
		check(pending.cursor==band+1 and not pending.texture,0,"expected one strip per frame")
	course.sky.warm(1)
	check(pending.texture and pending.texture.get_size()==Vector2(2048,1024),0,"sky upload")
	var checked := {}
	var moving := 0
	for n in 51:
		var flag: int = Course.FLAGS[n]
		course.focus(flag)
		var group: Node3D = course.chunks[n]
		if n==1: check(course.sky.here==pending.texture,flag,"previously decoded sky was discarded")
		if n>=2: check(course.departures.is_empty(),flag,"departure kit retained too long")
		kit = Course.Works.new(group,Course.stage(flag),course.part_coat)
		check(course.chunks.size()<=3,flag,"more than three chunks")
		check(group.has_node("Keel") and group.has_node("Corner"),flag,"base or flag details missing")
		var deck: MeshInstance3D = group.get_node("Decks")
		check(deck.mesh.surface_get_material(0)==course.tread_coat,flag,"missing deck paint")
		for id: int in group.get_meta("ids"):
			checked[id] = true
			var kind := Course.kind(id)
			if PARTS.has(kind):
				fitted(course.obstacles.objects[id].model,id,PARTS[kind])
			elif kind=="sweep":
				fitted(course.sweepers[id],id,"Sweep")
			elif kind=="rocket":
				check(course.tunnels[id].get_child_count()==3,id,"launch rings")
			elif kind in ["crumble","drifter","pulse","shuttle"]:
				moving += 1
				var body: StaticBody3D
				if kind=="pulse": body = course.pulses[id].body
				elif kind=="shuttle": body = course.shuttles[id]
				else: body = course.fragile[id]
				var shape: CollisionShape3D = body.get_child(0)
				var top: MeshInstance3D = body.get_child(1)
				var keel: MeshInstance3D = top.get_node_or_null("Keel")
				fitted(top,id,"Special")
				fitted(keel,id,"Keel")
				if keel:
					var contact: Vector3 = shape.position+Vector3.UP*shape.shape.size.y*.5
					check(keel.position.is_equal_approx(contact),id,"base displaced from collision")
					check(is_equal_approx(keel.scale.x*4,shape.shape.size.x) and is_equal_approx(keel.scale.z*4,shape.shape.size.z),id,"base does not fit")
				if kind=="drifter": check(body==course.shuttles[id],id,"split drifter")
		await process_frame
	check(checked.size()==Course.STEPS.size(),0,"incomplete course")
	course.queue_free()
	await process_frame
	if failures==0: print("PASS ",checked.size()," decks with ",moving," moving or timed bases across ",Course.NAMES.size()," collections")
	quit(1 if failures else 0)
